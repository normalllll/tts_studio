//! Installing base models: the download list, running installations and what
//! is on disk. A model is installed when its file is in `models/` and its
//! header describes a complete model of the right family; nothing else is
//! recorded.

mod codec;
mod convert;
pub mod download;

pub use crate::api::models::{DownloadSource, EngineModel, ModelEntry, ModelPhase};
use crate::{
    api::problem::{Problem, ProblemCode},
    bases::{self, Reading},
    engine::{self, spec::ParamKind},
    files::{self, file_name, Gguf},
    logs, quality, settings,
};
use anyhow::{bail, ensure, Context, Result};
use download::{Job, Partial, Patience, Progress};
use serde::Deserialize;
use serde_json::Value;
use std::{
    collections::{BTreeMap, HashMap},
    fs,
    path::{Path, PathBuf},
    sync::{atomic::Ordering, Mutex, OnceLock},
    time::{Duration, Instant, SystemTime},
};
use tokio::sync::{broadcast, watch, Semaphore};
use tokio_util::sync::CancellationToken;

const LOG: &str = "models";
/// Kept free beyond what an installation needs.
const SPARE: u64 = 256 * 1024 * 1024;

#[derive(Debug, Deserialize)]
pub struct Catalog {
    sources: Vec<Source>,
    /// The codec weights every Irodori model is converted with.
    codec: RemoteFile,
    models: Vec<Model>,
    /// What checking dubbing recordings needs to recognize and align speech:
    /// two finished files that are only of use together. It is no base model
    /// and not in the list of them.
    speech: Model,
}

#[derive(Debug, Deserialize)]
struct Source {
    id: String,
    name: Value,
    /// Address of a file, with `{repo}`, `{revision}` and `{path}`.
    url: String,
}

#[derive(Debug, Clone, Deserialize)]
struct RemoteFile {
    repo: String,
    path: String,
    size: u64,
    sha256: String,
    /// The commit at each source, by source id.
    revisions: BTreeMap<String, String>,
    /// Set for each file of a model that consists of several.
    #[serde(default)]
    part: Option<Part>,
}

/// A finished file of a model that consists of several.
#[derive(Debug, Clone, Deserialize)]
struct Part {
    /// Its name in `models/`.
    file: String,
    family: String,
}

#[derive(Debug, Deserialize)]
struct Model {
    id: String,
    name: String,
    description: Value,
    #[serde(default)]
    engine: String,
    /// The audio.cpp family of the finished file.
    #[serde(default)]
    family: String,
    #[serde(default)]
    base_model: String,
    #[serde(default)]
    languages: Vec<String>,
    /// Name of the finished file in `models/`.
    #[serde(default)]
    file: String,
    files: Vec<RemoteFile>,
    /// Whether `files` are original weights, converted together with the
    /// codec. Otherwise the only file is the finished model.
    #[serde(default)]
    codec: bool,
    installed_size: u64,
}

pub fn catalog() -> &'static Catalog {
    static CATALOG: OnceLock<Catalog> = OnceLock::new();
    CATALOG
        .get_or_init(|| serde_json::from_str(include_str!("catalog.json")).expect("download list"))
}

impl Catalog {
    fn model(&self, id: &str) -> Result<&Model> {
        self.models
            .iter()
            .chain([&self.speech])
            .find(|model| model.id == id)
            .with_context(|| format!("unknown model {id}"))
    }

    fn job(&self, file: &RemoteFile) -> Job {
        Job {
            name: file_name(Path::new(&file.path)),
            size: file.size,
            sha256: file.sha256.clone(),
            urls: self
                .sources
                .iter()
                .filter_map(|source| {
                    let revision = file.revisions.get(&source.id)?;
                    let url = source
                        .url
                        .replace("{repo}", &file.repo)
                        .replace("{revision}", revision)
                        .replace("{path}", &file.path);
                    Some((source.id.clone(), url))
                })
                .collect(),
        }
    }
}

/// Where models and unfinished installations are kept.
struct Folders {
    models: PathBuf,
    converter: PathBuf,
}

impl Folders {
    fn current() -> Self {
        let studio = settings::studio_dir();
        Self {
            models: studio.join("models"),
            converter: studio
                .join("tool")
                .join("convert")
                .join(format!("audiocpp_gguf{}", std::env::consts::EXE_SUFFIX)),
        }
    }
    fn target(&self, model: &Model) -> PathBuf {
        self.models.join(&model.file)
    }
    fn downloads(&self) -> PathBuf {
        self.models.join(".download")
    }
    /// Checked original weights of a model that is converted.
    fn originals(&self, model: &Model) -> PathBuf {
        self.downloads().join(&model.id)
    }
    fn codec_weights(&self, catalog: &Catalog) -> PathBuf {
        self.downloads()
            .join(format!("codec-{}.pth", &catalog.codec.sha256[..12]))
    }
    /// The converted codec, kept for other models.
    fn codec(&self, catalog: &Catalog) -> PathBuf {
        self.downloads()
            .join(format!("codec-{}.safetensors", &catalog.codec.sha256[..12]))
    }
    fn partial(&self, file: &RemoteFile) -> Partial {
        Partial::new(&self.downloads(), &file.sha256)
    }

    /// The downloads of a model with the place each goes to.
    fn plan<'a>(&self, catalog: &'a Catalog, model: &'a Model) -> Vec<(&'a RemoteFile, PathBuf)> {
        if !model.codec {
            let place = |file: &RemoteFile| match &file.part {
                Some(part) => self.models.join(&part.file),
                None => self.target(model),
            };
            return model.files.iter().map(|file| (file, place(file))).collect();
        }
        let originals = self.originals(model);
        let mut plan: Vec<_> = model
            .files
            .iter()
            .map(|file| (file, originals.join(&file.path)))
            .collect();
        if !self.codec(catalog).is_file() {
            plan.push((&catalog.codec, self.codec_weights(catalog)));
        }
        plan
    }
}

/// Bytes of `file` that are on disk, given where it goes when complete.
/// Files only get that name after their checksum was verified.
fn present(folders: &Folders, file: &RemoteFile, place: &Path) -> u64 {
    match fs::metadata(place) {
        Ok(metadata) if metadata.len() == file.size => file.size,
        _ => folders.partial(file).downloaded(file.size, &file.sha256),
    }
}

// Installations in progress.

struct Running {
    cancel: CancellationToken,
    phase: ModelPhase,
    done: u64,
    total: u64,
    bytes_per_second: u64,
    source: Option<String>,
    /// Resolves when the installation has stopped.
    finished: watch::Receiver<bool>,
}

#[derive(Default)]
struct State {
    running: HashMap<String, Running>,
    problems: HashMap<String, Problem>,
    /// Models that could not be loaded although their files look complete.
    distrusted: HashMap<String, Problem>,
}

fn state() -> &'static Mutex<State> {
    static STATE: OnceLock<Mutex<State>> = OnceLock::new();
    STATE.get_or_init(Default::default)
}

fn events() -> &'static broadcast::Sender<ModelEntry> {
    static EVENTS: OnceLock<broadcast::Sender<ModelEntry>> = OnceLock::new();
    EVENTS.get_or_init(|| broadcast::channel(256).0)
}

pub fn subscribe() -> broadcast::Receiver<ModelEntry> {
    events().subscribe()
}

/// One installation runs at a time: they share the connection, the disk and
/// the codec.
fn turn() -> &'static Semaphore {
    static TURN: Semaphore = Semaphore::const_new(1);
    &TURN
}

fn preferred() -> &'static watch::Sender<String> {
    static PREFERRED: OnceLock<watch::Sender<String>> = OnceLock::new();
    PREFERRED.get_or_init(|| watch::channel(settings::current().model_source).0)
}

/// Passes a changed download source on to running downloads.
pub fn source_changed() {
    let source = settings::current().model_source;
    preferred().send_if_modified(|current| {
        let changed = *current != source;
        *current = source;
        changed
    });
}

pub fn sources() -> Vec<DownloadSource> {
    catalog()
        .sources
        .iter()
        .map(|source| DownloadSource {
            id: source.id.clone(),
            name_json: source.name.to_string(),
        })
        .collect()
}

impl Model {
    /// Whether it consists of several finished files.
    fn in_parts(&self) -> bool {
        self.files.iter().any(|file| file.part.is_some())
    }
}

/// Whether a finished file of a model in parts is the one that was published,
/// as far as its size and header tell.
fn check_part(file: &RemoteFile, place: &Path) -> std::result::Result<(), Problem> {
    let header = header(place).map_err(Problem::from_error)?;
    let family = file.part.as_ref().map(|part| part.family.as_str());
    if fs::metadata(place).map_or(0, |metadata| metadata.len()) != file.size
        || header.family.as_deref() != family
    {
        return Err(Problem::new(ProblemCode::IncompleteModel, file_name(place)));
    }
    Ok(())
}

fn entry(folders: &Folders, catalog: &Catalog, model: &Model) -> ModelEntry {
    let plan = folders.plan(catalog, model);
    let download_bytes: u64 = plan.iter().map(|(file, _)| file.size).sum();
    let target = folders.target(model);
    let mut entry = ModelEntry {
        id: model.id.clone(),
        name: model.name.clone(),
        description_json: model.description.to_string(),
        engine_id: model.engine.clone(),
        base_model: model.base_model.clone(),
        languages: model.languages.clone(),
        download_bytes,
        installed_bytes: model.installed_size,
        disk_bytes: if model.codec {
            download_bytes + catalog.codec.size + model.installed_size
        } else if model.in_parts() {
            download_bytes + SPARE
        } else {
            download_bytes
        },
        converts: model.codec,
        path: if model.in_parts() {
            folders.models.display().to_string()
        } else {
            target.display().to_string()
        },
        phase: ModelPhase::NotInstalled,
        done: 0,
        total: download_bytes,
        bytes_per_second: 0,
        source: None,
        problem: None,
    };
    let state = state().lock().unwrap();
    if let Some(running) = state.running.get(&model.id) {
        entry.phase = running.phase;
        entry.done = running.done;
        entry.total = running.total;
        entry.bytes_per_second = running.bytes_per_second;
        entry.source.clone_from(&running.source);
        return entry;
    }
    entry.problem = state.problems.get(&model.id).cloned();
    let distrusted = state.distrusted.get(&model.id).cloned();
    drop(state);
    if model.in_parts() {
        let damage = distrusted.or_else(|| {
            let mut existing = plan.iter().filter(|(_, place)| place.exists());
            existing.find_map(|(file, place)| check_part(file, place).err())
        });
        entry.done = plan
            .iter()
            .map(|(file, place)| present(folders, file, place))
            .sum();
        if let Some(damage) = damage {
            entry.phase = ModelPhase::Damaged;
            entry.problem.get_or_insert(damage);
        } else if plan.iter().all(|(_, place)| place.exists()) {
            entry.phase = ModelPhase::Installed;
            entry.problem = None;
        } else if entry.done > 0 {
            entry.phase = ModelPhase::Paused;
        }
        return entry;
    }
    if target.exists() {
        match header(&target) {
            Ok(file) if file.family.as_deref() == Some(&model.family) => {
                entry.phase = ModelPhase::Installed;
                entry.problem = None;
            }
            Ok(_) => {
                entry.phase = ModelPhase::Damaged;
                entry.problem = Some(Problem::new(ProblemCode::WrongEngine, &model.file));
            }
            Err(error) => {
                entry.phase = ModelPhase::Damaged;
                entry.problem = Some(Problem::from_error(error));
            }
        }
        return entry;
    }
    // The shared codec alone does not make a model partly downloaded.
    entry.done = plan
        .iter()
        .map(|(file, place)| present(folders, file, place))
        .sum();
    let own = model
        .files
        .iter()
        .zip(&plan)
        .any(|(file, (_, place))| present(folders, file, place) > 0);
    if own {
        entry.phase = ModelPhase::Paused;
    }
    entry
}

pub fn list() -> Vec<ModelEntry> {
    let (folders, catalog) = (Folders::current(), catalog());
    catalog
        .models
        .iter()
        .map(|model| entry(&folders, catalog, model))
        .collect()
}

fn publish(id: &str) {
    let catalog = catalog();
    if let Ok(model) = catalog.model(id) {
        let _ = events().send(entry(&Folders::current(), catalog, model));
    }
}

pub fn install(id: &str) -> Result<()> {
    let model = catalog().model(id)?;
    let folders = Folders::current();
    let (sender, finished) = watch::channel(false);
    let cancel = CancellationToken::new();
    // What an earlier installation left counts from the start.
    let plan = folders.plan(catalog(), model);
    let total = plan.iter().map(|(file, _)| file.size).sum();
    let done = plan
        .iter()
        .map(|(file, place)| present(&folders, file, place))
        .sum();
    drop(plan);
    {
        let mut state = state().lock().unwrap();
        if state.running.contains_key(id) {
            return Ok(());
        }
        let target = folders.target(model);
        ensure!(
            model.in_parts() || !target.exists(),
            Problem::new(ProblemCode::ModelFileExists, target.display().to_string())
        );
        state.problems.remove(id);
        state.running.insert(
            id.to_owned(),
            Running {
                cancel: cancel.clone(),
                phase: ModelPhase::Queued,
                done,
                total,
                bytes_per_second: 0,
                source: None,
                finished,
            },
        );
    }
    publish(id);
    crate::runtime().spawn(async move {
        let result = async {
            let _turn = tokio::select! {
                turn = turn().acquire() => turn?,
                () = cancel.cancelled() => bail!(Problem::new(ProblemCode::Cancelled, "")),
            };
            perform(&folders, catalog(), model, &cancel).await
        }
        .await;
        {
            let mut state = state().lock().unwrap();
            state.running.remove(&model.id);
            match result {
                Ok(()) => logs::info(LOG, format!("installed {}", model.name)),
                Err(error) => {
                    let problem = Problem::from_error(error);
                    if problem.code != ProblemCode::Cancelled {
                        logs::error(LOG, format!("{}: {problem}", model.name));
                        state.problems.insert(model.id.clone(), problem);
                    }
                }
            }
        }
        publish(&model.id);
        let _ = sender.send(true);
    });
    Ok(())
}

/// Stops an installation; `discard` also deletes the files it downloaded.
pub async fn stop(id: &str, discard: bool) -> Result<()> {
    let catalog = catalog();
    let model = catalog.model(id)?;
    let finished = {
        let state = state().lock().unwrap();
        state.running.get(id).map(|running| {
            running.cancel.cancel();
            running.finished.clone()
        })
    };
    if let Some(mut finished) = finished {
        let _ = finished.wait_for(|done| *done).await;
    }
    if discard {
        let folders = Folders::current();
        for file in &model.files {
            folders.partial(file).remove();
        }
        if model.in_parts() {
            // One of them alone is of no use.
            for (_, place) in folders.plan(catalog, model) {
                if place.exists() {
                    fs::remove_file(&place)
                        .with_context(|| format!("cannot delete {}", place.display()))?;
                }
            }
            let _ = fs::remove_dir(folders.downloads());
        }
        if model.codec {
            folders.partial(&catalog.codec).remove();
            let originals = folders.originals(model);
            if originals.exists() {
                fs::remove_dir_all(&originals)
                    .with_context(|| format!("cannot delete {}", originals.display()))?;
            }
        }
        let mut state = state().lock().unwrap();
        state.problems.remove(id);
        state.distrusted.remove(id);
        drop(state);
        publish(id);
    }
    Ok(())
}

/// Stops every installation before Studio exits; the next start continues.
pub async fn stop_all() {
    let ids: Vec<String> = state().lock().unwrap().running.keys().cloned().collect();
    for id in ids {
        let _ = stop(&id, false).await;
    }
}

fn set(id: &str, phase: ModelPhase, done: u64, total: u64) {
    if let Some(running) = state().lock().unwrap().running.get_mut(id) {
        running.phase = phase;
        running.done = done;
        running.total = total;
        running.bytes_per_second = 0;
    }
    publish(id);
}

/// Reports `sample` four times a second until `work` is done.
async fn observed<T>(
    id: &str,
    work: impl std::future::Future<Output = Result<T>>,
    mut sample: impl FnMut(&mut Running),
) -> Result<T> {
    let mut ticks = tokio::time::interval(Duration::from_millis(250));
    tokio::pin!(work);
    loop {
        tokio::select! {
            result = &mut work => return result,
            _ = ticks.tick() => {
                if let Some(running) = state().lock().unwrap().running.get_mut(id) {
                    sample(running);
                }
                publish(id);
            }
        }
    }
}

/// Bytes per second, averaged over a few seconds and changed once a second,
/// so that it can be read and the time left does not jump.
#[derive(Default)]
struct Speed {
    samples: Vec<(Instant, u64)>,
    changed: Option<Instant>,
    /// Zero until there is enough to go by.
    value: f64,
}

impl Speed {
    fn sample(&mut self, now: Instant, bytes: u64) -> u64 {
        self.samples.push((now, bytes));
        self.samples
            .retain(|(time, _)| now.duration_since(*time) <= Duration::from_secs(5));
        let (start, first) = self.samples[0];
        let last = self.changed.unwrap_or(start);
        if now.duration_since(last) >= Duration::from_secs(1) {
            let elapsed = now.duration_since(start).as_secs_f64();
            let current = bytes.saturating_sub(first) as f64 / elapsed;
            self.value = if self.changed.is_none() {
                current
            } else {
                (self.value + current) / 2.0
            };
            self.changed = Some(now);
        }
        self.value as u64
    }
}

/// Bytes of files that are not on disk at all: a partial file already takes
/// its full size.
fn unwritten(folders: &Folders, plan: &[(&RemoteFile, PathBuf)]) -> u64 {
    plan.iter()
        .filter(|(file, place)| {
            present(folders, file, place) == 0 && !folders.partial(file).exists()
        })
        .map(|(file, _)| file.size)
        .sum()
}

/// Fails when the volume cannot hold what is still to be written.
fn check_space(needed: u64, available: Option<u64>) -> Result<()> {
    match available {
        Some(available) if needed + SPARE > available => {
            bail!(Problem::disk_full(needed + SPARE, available))
        }
        _ => Ok(()),
    }
}

/// Deletes the finished parts that differ from the published files, so that
/// they are downloaded again.
async fn discard_damaged(
    id: &str,
    plan: &[(&RemoteFile, PathBuf)],
    cancel: &CancellationToken,
) -> Result<()> {
    for (file, place) in plan.iter().filter(|(_, place)| place.exists()) {
        let intact = check_part(file, place).is_ok() && {
            let verified = std::sync::Arc::new(std::sync::atomic::AtomicU64::new(0));
            let (path, token, progress) = (place.clone(), cancel.clone(), verified.clone());
            let work = tokio::task::spawn_blocking(move || {
                download::sha256(&path, &token, |bytes| {
                    progress.store(bytes, Ordering::Relaxed);
                })
            });
            let work = async { work.await? };
            let hash = observed(id, work, |running| {
                running.phase = ModelPhase::Verifying;
                (running.done, running.total) = (verified.load(Ordering::Relaxed), file.size);
            });
            hash.await? == file.sha256
        };
        if !intact {
            fs::remove_file(place).with_context(|| format!("cannot delete {}", place.display()))?;
        }
    }
    state().lock().unwrap().distrusted.remove(id);
    Ok(())
}

async fn perform(
    folders: &Folders,
    catalog: &Catalog,
    model: &Model,
    cancel: &CancellationToken,
) -> Result<()> {
    let id = model.id.as_str();
    let plan = folders.plan(catalog, model);
    let total: u64 = plan.iter().map(|(file, _)| file.size).sum();
    if model.codec {
        ensure!(
            folders.converter.is_file(),
            Problem::new(
                ProblemCode::ConverterMissing,
                folders.converter.display().to_string()
            )
        );
    }
    if model.in_parts() {
        discard_damaged(id, &plan, cancel).await?;
    }
    fs::create_dir_all(folders.downloads())
        .with_context(|| format!("cannot write {}", folders.models.display()))?;
    let mut needed = unwritten(folders, &plan);
    if model.codec {
        needed += model.installed_size;
        if !folders.codec(catalog).is_file() {
            needed += catalog.codec.size;
        }
    }
    check_space(needed, files::free_space(&folders.models))?;

    let mut before = 0;
    let mut speed = Speed::default();
    for (file, place) in &plan {
        if present(folders, file, place) < file.size || !place.is_file() {
            if place.is_file() && model.codec {
                // A cut-off copy in Studio's own download folder.
                fs::remove_file(place)?;
            }
            let progress = Progress::default();
            progress
                .downloaded
                .store(present(folders, file, place), Ordering::Relaxed);
            let work = download::download(
                catalog.job(file),
                folders.partial(file),
                place,
                preferred().subscribe(),
                progress.clone(),
                Patience::default(),
                cancel,
            );
            observed(id, work, |running| {
                let verified = progress.verified.load(Ordering::Relaxed);
                if verified > 0 {
                    running.phase = ModelPhase::Verifying;
                    (running.done, running.total) = (verified, file.size);
                    running.bytes_per_second = 0;
                } else {
                    running.phase = ModelPhase::Downloading;
                    let done = before + progress.downloaded.load(Ordering::Relaxed);
                    (running.done, running.total) = (done, total);
                    running.bytes_per_second = speed.sample(Instant::now(), done);
                }
                running.source = Some(progress.source.lock().unwrap().clone())
                    .filter(|source| !source.is_empty());
            })
            .await?;
        }
        before += file.size;
    }

    let target = folders.target(model);
    if model.codec {
        convert::convert(folders, catalog, model, cancel).await?;
    }
    set(id, ModelPhase::Checking, 0, 0);
    if model.in_parts() {
        for (file, place) in &plan {
            if let Err(problem) = check_part(file, place) {
                let _ = fs::remove_file(place);
                bail!(problem);
            }
        }
        let _ = fs::remove_dir(folders.downloads());
        return Ok(());
    }
    let checked = header(&target).and_then(|file| {
        ensure!(
            file.family.as_deref() == Some(&model.family),
            Problem::new(ProblemCode::WrongEngine, &model.file)
        );
        Ok(())
    });
    if let Err(error) = checked {
        // Written by this installation, so nothing of the user's is lost.
        let _ = fs::remove_file(&target);
        return Err(error);
    }
    if model.codec {
        let _ = fs::remove_dir_all(folders.originals(model));
    }
    // Only succeeds when nothing is left for another model.
    let _ = fs::remove_dir(folders.downloads());
    Ok(())
}

// The models that recognize and align speech.

pub fn speech_model() -> ModelEntry {
    let catalog = catalog();
    entry(&Folders::current(), catalog, &catalog.speech)
}

/// How much more free space installing the speech models needs than there is.
pub fn speech_model_shortfall() -> u64 {
    let (folders, catalog) = (Folders::current(), catalog());
    let needed = unwritten(&folders, &folders.plan(catalog, &catalog.speech));
    let free = files::free_space(&folders.models);
    free.map_or(0, |free| (needed + SPARE).saturating_sub(free))
}

/// The files to recognize and to align speech with. Fails unless both are
/// complete.
pub fn speech_models() -> Result<(PathBuf, PathBuf)> {
    let entry = speech_model();
    if entry.phase != ModelPhase::Installed {
        let missing = || Problem::new(ProblemCode::ModelNotInstalled, entry.name.clone());
        bail!(match entry.phase {
            ModelPhase::Damaged => entry.problem.clone().unwrap_or_else(missing),
            _ => missing(),
        });
    }
    let catalog = catalog();
    let plan = Folders::current().plan(catalog, &catalog.speech);
    let [(_, recognizer), (_, aligner)] = plan.as_slice() else {
        bail!("the speech model has two files");
    };
    Ok((recognizer.clone(), aligner.clone()))
}

/// Notes that the speech models could not be loaded. Installing them again
/// finds the damaged file by its checksum and replaces it.
pub fn distrust_speech_models(problem: &Problem) {
    let id = &catalog().speech.id;
    let mut state = state().lock().unwrap();
    state.distrusted.insert(id.clone(), problem.clone());
    drop(state);
    publish(id);
}

pub async fn delete_speech_model() -> Result<()> {
    let _turn = quality::claim()?;
    stop(&catalog().speech.id, true).await
}

// Model files.

/// The header of a model file, read again only when the file changed.
fn header(path: &Path) -> Result<Gguf> {
    type Cache = HashMap<PathBuf, (u64, SystemTime, Gguf)>;
    static CACHE: OnceLock<Mutex<Cache>> = OnceLock::new();
    let cache = CACHE.get_or_init(Default::default);
    let metadata = fs::metadata(path).with_context(|| format!("cannot open {}", path.display()))?;
    ensure!(
        metadata.is_file(),
        Problem::new(ProblemCode::NotAModel, file_name(path))
    );
    let stamp = (metadata.len(), metadata.modified()?);
    if let Some((size, modified, file)) = cache.lock().unwrap().get(path) {
        if (*size, *modified) == stamp {
            return Ok(file.clone());
        }
    }
    let file = Gguf::open(path)?;
    cache
        .lock()
        .unwrap()
        .insert(path.to_owned(), (stamp.0, stamp.1, file.clone()));
    Ok(file)
}

/// The base model of a model file for `engine`.
fn identify(engine: &str, path: &Path) -> Result<String> {
    let file = header(path)?;
    let Some(family) = file.family.as_deref() else {
        bail!(Problem::new(ProblemCode::ForeignModel, file_name(path)));
    };
    let models = &catalog().models;
    if !models
        .iter()
        .any(|model| model.engine == engine && model.family == family)
    {
        let owner = models.iter().find(|model| model.family == family);
        bail!(Problem::new(
            ProblemCode::WrongEngine,
            owner.map_or(family, |model| &model.name)
        ));
    }
    let reading = match family {
        "qwen3_tts" => {
            let kind = file.config["tts_model_type"].as_str().unwrap_or("base");
            ensure!(
                kind == "base",
                Problem::new(ProblemCode::UnusableVariant, format!("Qwen3-TTS {kind}"))
            );
            bases::qwen3(&file.config)
        }
        "index_tts2" => Reading::Base(bases::INDEXTTS),
        _ => bases::irodori(&file.config),
    };
    match reading {
        Reading::Base(base) => Ok(base.id.to_owned()),
        Reading::Unsupported(name) => {
            bail!(Problem::new(ProblemCode::UnusableVariant, name))
        }
        Reading::Unknown => bail!(Problem::new(ProblemCode::UnusableVariant, file_name(path))),
    }
}

/// The file setting that holds an engine's model, and its default.
fn model_setting(engine: &engine::manifest::InstalledEngine) -> Option<(String, String)> {
    let setting = engine.manifest.settings.iter().find(|setting| {
        matches!(&setting.kind, ParamKind::File { extensions, .. }
            if extensions.iter().any(|extension| extension == "gguf"))
    })?;
    let default = setting.default.as_str().unwrap_or_default().to_owned();
    Some((setting.key.clone(), default))
}

/// The model file an engine is set to load.
fn model_path(engine: &engine::manifest::InstalledEngine) -> Option<(String, PathBuf)> {
    let (setting, default) = model_setting(engine)?;
    let value = settings::current()
        .engines
        .get(&engine.manifest.id)
        .and_then(|config| config.settings.get(&setting))
        .and_then(Value::as_str)
        .unwrap_or(&default)
        .trim()
        .to_owned();
    (!value.is_empty()).then(|| (setting, settings::resolve(&value)))
}

fn installed_engine(id: &str) -> Option<engine::manifest::InstalledEngine> {
    engine::installed()
        .into_iter()
        .find(|engine| engine.manifest.id == id)
}

/// The model file of an engine when it does not exist.
pub fn missing_model(engine: &str) -> Option<PathBuf> {
    let path = model_path(&installed_engine(engine)?)?.1;
    (!path.exists()).then_some(path)
}

/// What is wrong with the model file of an engine on the download list.
pub fn model_problem(engine: &str) -> Option<Problem> {
    if !catalog().models.iter().any(|model| model.engine == engine) {
        return None;
    }
    let path = model_path(&installed_engine(engine)?)?.1;
    identify(engine, &path).err().map(Problem::from_error)
}

/// The file of an installed base model: a downloaded one, or the one its
/// engine is set to load.
pub fn installed_base(id: &str) -> Option<PathBuf> {
    let downloaded = list()
        .into_iter()
        .find(|entry| entry.base_model == id && entry.phase == ModelPhase::Installed)
        .map(|entry| entry.path);
    downloaded
        .or_else(|| {
            engine_models()
                .into_iter()
                .find(|model| model.base_model.as_deref() == Some(id))
                .map(|model| model.path)
        })
        .map(PathBuf::from)
}

pub fn engine_models() -> Vec<EngineModel> {
    let configured = settings::current().engines;
    engine::installed()
        .iter()
        .filter(|engine| {
            catalog()
                .models
                .iter()
                .any(|model| model.engine == engine.manifest.id)
        })
        .filter_map(|engine| {
            let id = &engine.manifest.id;
            let (setting, default) = model_setting(engine)?;
            let value = configured
                .get(id)
                .and_then(|config| config.settings.get(&setting))
                .and_then(Value::as_str)
                .unwrap_or(&default)
                .to_owned();
            let path = settings::resolve(&value);
            let result = identify(id, &path);
            Some(EngineModel {
                engine_id: id.clone(),
                setting,
                path: path.display().to_string(),
                base_model: result.as_ref().ok().cloned(),
                problem: result.err().map(Problem::from_error),
            })
        })
        .collect()
}

pub fn check_file(engine: &str, path: &Path) -> Result<EngineModel> {
    let base_model = identify(engine, path)?;
    let setting = engine::installed()
        .iter()
        .find(|installed| installed.manifest.id == engine)
        .and_then(model_setting)
        .with_context(|| format!("engine {engine} has no model setting"))?
        .0;
    Ok(EngineModel {
        engine_id: engine.to_owned(),
        setting,
        path: path.display().to_string(),
        base_model: Some(base_model),
        problem: None,
    })
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::files::testing::{gguf, Temp};
    use serde_json::json;

    #[test]
    fn the_speed_changes_once_a_second_and_smoothly() {
        let start = Instant::now();
        let mut speed = Speed::default();
        let at = |tick: u64| start + Duration::from_millis(250 * tick);
        // 10 bytes a tick, then three times as fast.
        let values: Vec<u64> = (0..40)
            .map(|tick| speed.sample(at(tick), tick * 10 + tick.saturating_sub(20) * 20))
            .collect();
        assert_eq!(values[..4], [0; 4]);
        assert_eq!(values[4..21], [40; 17]);
        for second in values[4..].chunks(4) {
            assert!(second.iter().all(|value| value == &second[0]), "{second:?}");
        }
        assert!(
            values.is_sorted() && (80..=120).contains(&values[39]),
            "{values:?}"
        );
    }

    #[test]
    fn the_download_list_is_complete() {
        let catalog = catalog();
        let engines: Vec<_> =
            engine::manifest::discover(&[Path::new(env!("CARGO_MANIFEST_DIR")).join("../engines")])
                .0;
        for model in &catalog.models {
            let engine = engines
                .iter()
                .find(|engine| engine.manifest.id == model.engine)
                .expect("the engine exists");
            assert!(model_setting(engine).is_some(), "{}", model.engine);
            assert!(bases::find(&model.base_model).is_some(), "{}", model.id);
            assert!(model.description["zh"].is_string() && model.description["en"].is_string());
            assert!(model.codec || model.files.len() == 1);
            for file in model.files.iter().chain([&catalog.codec]) {
                let job = catalog.job(file);
                assert_eq!(job.urls.len(), catalog.sources.len(), "{}", file.path);
                assert_eq!(job.sha256.len(), 64);
                for (_, url) in &job.urls {
                    assert!(url.starts_with("https://") && !url.contains('{'), "{url}");
                }
            }
        }
        for file in &catalog.speech.files {
            let part = file.part.as_ref().expect("a finished file");
            assert!(!catalog.models.iter().any(|model| model.file == part.file));
            assert_eq!(catalog.job(file).urls.len(), catalog.sources.len());
        }
        assert_eq!(catalog.speech.files.len(), 2);
        let size = |model: &Model| model.files.iter().map(|file| file.size).sum::<u64>();
        assert_eq!(catalog.speech.installed_size, size(&catalog.speech));
        assert_eq!(catalog.codec.sha256, codec::index().sha256);
        assert_eq!(catalog.codec.size, codec::index().size);
        // The default file of each engine is on the list.
        for engine in &engines {
            let default = model_setting(engine).unwrap().1;
            assert!(catalog
                .models
                .iter()
                .any(|model| default == format!("models/{}", model.file)));
        }
    }

    #[test]
    fn what_is_on_disk_decides_the_state() {
        let temp = Temp::new();
        let folders = Folders {
            models: temp.path("models"),
            converter: temp.path("converter"),
        };
        let catalog = catalog();
        let model = catalog.model("irodori-v5-small").unwrap();
        let phase = || entry(&folders, catalog, model).phase;
        assert_eq!(phase(), ModelPhase::NotInstalled);
        let full = entry(&folders, catalog, model);
        assert!(full.disk_bytes > full.download_bytes + model.installed_size);

        // The codec another model left behind is not downloaded again.
        temp.write(
            &format!(
                "models/.download/codec-{}.safetensors",
                &catalog.codec.sha256[..12]
            ),
            "",
        );
        assert_eq!(phase(), ModelPhase::NotInstalled);
        assert_eq!(
            entry(&folders, catalog, model).download_bytes,
            full.download_bytes - catalog.codec.size
        );

        let tokenizer = model.files.iter().find(|file| file.size < 1000).unwrap();
        temp.write(
            &format!("models/.download/{}/{}", model.id, tokenizer.path),
            vec![0; tokenizer.size as usize],
        );
        let paused = entry(&folders, catalog, model);
        assert_eq!(paused.phase, ModelPhase::Paused);
        assert_eq!(paused.done, tokenizer.size);

        let file = gguf("irodori_tts_v5", &json!({}));
        let path = temp.write(&format!("models/{}", model.file), &file);
        assert_eq!(phase(), ModelPhase::Installed);
        fs::write(&path, &file[..file.len() - 8]).unwrap();
        assert_eq!(phase(), ModelPhase::Damaged);
        fs::write(
            &path,
            gguf("qwen3_tts", &json!({"other": "a longer configuration"})),
        )
        .unwrap();
        assert_eq!(phase(), ModelPhase::Damaged);
    }

    /// Two files that belong together, each at a source of its own.
    #[tokio::test]
    async fn a_model_in_parts_is_installed_as_a_whole() {
        use download::tests::server;
        let temp = Temp::new();
        let folders = Folders {
            models: temp.path("models"),
            converter: temp.path("converter"),
        };
        let bytes = |family| gguf(family, &json!({"family": family}));
        let (hears, times) = (bytes("hears"), bytes("times"));
        // The second source is down at first.
        let (first, hearing) = server(hears.clone(), u64::MAX).await;
        let (second, timing) = server(times.clone(), 0).await;
        let file = |url: &str, name: &str, bytes: &[u8]| {
            json!({
                "repo": url, "path": name, "size": bytes.len(),
                "sha256": download::tests::hash(bytes), "revisions": {"local": "1"},
                "part": {"file": format!("{name}.gguf"), "family": name},
            })
        };
        let model = json!({
            "id": "two-parts", "name": "Two parts", "description": {},
            "installed_size": hears.len() + times.len(),
            "files": [file(&first, "hears", &hears), file(&second, "times", &times)],
        });
        let catalog: Catalog = serde_json::from_value(json!({
            "sources": [{"id": "local", "name": {}, "url": "{repo}"}],
            "codec": file("", "codec", b""),
            "models": [],
            "speech": model,
        }))
        .unwrap();
        let model = &catalog.speech;
        let state = || {
            let entry = entry(&folders, &catalog, model);
            (entry.phase, entry.done)
        };
        let cancel = CancellationToken::new();
        let install = || perform(&folders, &catalog, model, &cancel);
        let (one, both) = (hears.len() as u64, (hears.len() + times.len()) as u64);
        assert_eq!(state(), (ModelPhase::NotInstalled, 0));

        let stopped = CancellationToken::new();
        let interrupted = async {
            tokio::select! {
                result = perform(&folders, &catalog, model, &stopped) => result,
                () = async {
                    while timing.requests.load(Ordering::SeqCst) == 0 {
                        tokio::time::sleep(Duration::from_millis(5)).await;
                    }
                    stopped.cancel();
                    std::future::pending().await
                } => unreachable!(),
            }
        };
        let problem = Problem::from_error(interrupted.await.unwrap_err());
        assert_eq!(problem.code, ProblemCode::Cancelled);
        assert_eq!(state(), (ModelPhase::Paused, one));

        // Going on downloads only what is missing.
        let requests = hearing.requests.load(Ordering::SeqCst);
        timing.budget.store(u64::MAX, Ordering::SeqCst);
        install().await.unwrap();
        assert_eq!(state(), (ModelPhase::Installed, both));
        assert_eq!(hearing.requests.load(Ordering::SeqCst), requests);
        assert!(!folders.downloads().exists());

        // A cut-off file is noticed, a changed one when installing again;
        // only that one is replaced.
        let place = folders.models.join("hears.gguf");
        let served = timing.requests.load(Ordering::SeqCst);
        let mut changed = hears.clone();
        *changed.last_mut().unwrap() ^= 1;
        for damage in [&hears[..hears.len() - 1], &changed] {
            fs::write(&place, damage).unwrap();
            if damage.len() < hears.len() {
                assert_eq!(state().0, ModelPhase::Damaged);
            }
            install().await.unwrap();
            assert_eq!(state(), (ModelPhase::Installed, both));
            assert!(fs::read(&place).unwrap() == hears);
        }
        assert_eq!(timing.requests.load(Ordering::SeqCst), served);
        fs::remove_file(&place).unwrap();
        assert_eq!(state().0, ModelPhase::Paused);
    }

    #[test]
    fn identifies_chosen_files_and_explains_wrong_ones() {
        let temp = Temp::new();
        let check = |name: &str, engine: &str, bytes: Vec<u8>| {
            identify(engine, &temp.write(name, bytes))
                .map_err(|error| Problem::from_error(error).code)
        };
        let v5 = json!({"model_dim": 1280, "num_layers": 12, "prefix_dim": 768});
        assert_eq!(
            check("a.gguf", "irodori-v5", gguf("irodori_tts_v5", &v5)).as_deref(),
            Ok("irodori-v5-small")
        );
        assert_eq!(
            check("b.gguf", "irodori", gguf("irodori_tts_v5", &v5)),
            Err(ProblemCode::WrongEngine)
        );
        let design = json!({"tts_model_size": "1b7", "tts_model_type": "voice_design"});
        assert_eq!(
            check("c.gguf", "qwen3tts", gguf("qwen3_tts", &design)),
            Err(ProblemCode::UnusableVariant)
        );
        assert_eq!(
            check("d.gguf", "qwen3tts", b"GGML".to_vec()),
            Err(ProblemCode::NotAModel)
        );
    }

    #[test]
    fn refuses_to_start_without_enough_space() {
        assert!(check_space(100, Some(SPARE + 100)).is_ok());
        assert!(check_space(100, None).is_ok());
        let problem = Problem::from_error(check_space(101, Some(SPARE + 100)).unwrap_err());
        assert_eq!(problem.code, ProblemCode::DiskFull);
        assert_eq!(problem.available, Some(SPARE + 100));
    }

    /// Installs the models named in `TTS_STUDIO_INSTALL` into the Studio
    /// folder `TTS_STUDIO_DIR` from the real sources, several gigabytes each.
    #[tokio::test]
    #[ignore = "downloads whole models"]
    async fn installs_from_the_real_sources() {
        for id in std::env::var("TTS_STUDIO_INSTALL").unwrap().split(',') {
            let mut events = subscribe();
            install(id).unwrap();
            let mut last = None;
            loop {
                let Ok(entry) = events.recv().await else {
                    continue;
                };
                let state = (entry.phase, entry.source.clone());
                if entry.id == id && last.as_ref() != Some(&state) {
                    println!("{id}: {state:?} {} / {}", entry.done, entry.total);
                    last = Some(state);
                }
                match entry.phase {
                    ModelPhase::Installed => break,
                    ModelPhase::NotInstalled | ModelPhase::Paused | ModelPhase::Damaged => {
                        panic!("{:?}", entry.problem)
                    }
                    _ => {}
                }
            }
        }
    }
}
