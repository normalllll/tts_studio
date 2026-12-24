//! Searches a folder the user chose for training results.

use super::{archive, recognize, Source};
use crate::{
    api::{
        problem::{Problem, ProblemCode},
        training::{TrainingItem, TrainingScan, TrainingStage, TrainingState},
    },
    assets,
    files::{self, file_name},
};
use anyhow::{bail, ensure, Context, Result};
use recognize::{Found, Records};
use std::{
    collections::{HashMap, HashSet},
    fs, io,
    path::{Path, PathBuf},
};
use tokio_util::sync::CancellationToken;

/// Folders that hold programs, caches or version control data.
const SKIPPED: [&str; 6] = [
    "node_modules",
    "__pycache__",
    "site-packages",
    "venv",
    "$recycle.bin",
    "system volume information",
];

/// Loose PyTorch files to look at in a folder without results.
const LOOSE: usize = 20;

type Fingerprint = (u64, [u8; 32]);

fn fingerprint(path: &Path) -> Option<Fingerprint> {
    let size = fs::metadata(path).ok()?.len();
    Some((size, files::file_fingerprint(path).ok()?))
}

/// Where an asset records the fingerprint of the file it was converted from.
const CONVERTED_FROM: &str = "converted_from";

fn written((size, hash): Fingerprint) -> String {
    let hash: String = hash.iter().map(|byte| format!("{byte:02x}")).collect();
    format!("{size}:{hash}")
}

/// Notes the PyTorch file `weights` in a new asset, so that a later scan knows
/// it again.
pub fn note_converted(weights: &Path, source: &mut serde_json::Map<String, serde_json::Value>) {
    if let Some(fingerprint) = fingerprint(weights) {
        source.insert(CONVERTED_FROM.into(), written(fingerprint).into());
    }
}

/// The weights of the assets already in the library.
fn library(root: &Path) -> HashSet<String> {
    assets::list(root)
        .0
        .iter()
        .flat_map(|asset| {
            let key = asset.manifest.kind.files()[0].0;
            let name = asset.manifest.files.get(key);
            let own = name.and_then(|name| fingerprint(&asset.directory.join(name)));
            let origin = asset.manifest.source.get(CONVERTED_FROM);
            [
                own.map(written),
                origin.and_then(|text| Some(text.as_str()?.to_owned())),
            ]
        })
        .flatten()
        .collect()
}

struct Scan<'a> {
    cancel: &'a CancellationToken,
    library: HashSet<String>,
    records: Records,
    items: Vec<(TrainingItem, Option<Fingerprint>)>,
    archives: Vec<PathBuf>,
    /// PyTorch files with names that say nothing about them.
    loose: Vec<PathBuf>,
    unreadable: Vec<String>,
}

/// Everything found in `root`: a folder, an archive or a single file.
pub fn scan(root: &Path, library_root: &Path, cancel: &CancellationToken) -> Result<TrainingScan> {
    let mut scan = Scan {
        cancel,
        library: library(library_root),
        records: Records::default(),
        items: Vec::new(),
        archives: Vec::new(),
        loose: Vec::new(),
        unreadable: Vec::new(),
    };
    let refused = || format!("cannot open {}", root.display());
    if root.is_dir() {
        fs::read_dir(root).with_context(refused)?;
        scan.folder(root)?;
    } else if archive::is_zip(root) {
        scan.archives.push(root.to_owned());
    } else {
        fs::metadata(root).with_context(refused)?;
        // The settings beside the weights belong to the result.
        let name = file_name(root);
        let whole_folder = name == recognize::ADAPTER
            || name == "adapter_config.json"
            || recognize::PYTORCH_ADAPTERS.contains(&name.as_str());
        let found = match root.parent() {
            Some(folder) if whole_folder => recognize::folder(folder),
            _ if recognize::is_pytorch(root) => vec![recognize::loose_pytorch(root)],
            _ => recognize::file(root).into_iter().collect(),
        };
        ensure!(
            !found.is_empty(),
            Problem::new(ProblemCode::NotTrainingResult, name)
        );
        for found in found {
            scan.add_chosen(found);
        }
    }
    let single = !root.is_dir();
    for path in std::mem::take(&mut scan.archives) {
        if let Err(error) = scan.archive(&path) {
            let problem = Problem::from_error(error);
            if single || problem.code == ProblemCode::Cancelled {
                bail!(problem);
            }
            // Projects hold archives of all kinds; only unreadable ones that
            // the user chose are worth a message.
        }
    }
    if scan.items.is_empty() {
        // Projects hold PyTorch files of all kinds. With nothing else to show,
        // those that belong to a training explain why.
        for path in std::mem::take(&mut scan.loose) {
            scan.check()?;
            let found = recognize::loose_pytorch(&path);
            let known = found.structure != recognize::Structure::Unread
                || found.problem.as_ref().is_some_and(|problem| {
                    matches!(
                        problem.code,
                        ProblemCode::TrainingStateFile | ProblemCode::UnsafePytorchFile
                    )
                });
            if known {
                scan.add_chosen(found);
            }
        }
    }
    if scan.items.is_empty() {
        if root.is_dir() && recognize::is_base_model(root) {
            bail!(Problem::new(ProblemCode::BaseModelFolder, ""));
        }
        if single {
            bail!(Problem::new(
                ProblemCode::NotTrainingResult,
                file_name(root)
            ));
        }
    }
    let mut items = scan.items;
    recommend(&mut items);
    let mut items: Vec<_> = items.into_iter().map(|(item, _)| item).collect();
    // A saved voice joins the run it came from under the name of the run.
    let runs: HashMap<_, _> = items
        .iter()
        .filter(|item| item.stage != TrainingStage::Saved)
        .map(|item| (item.group.clone(), item.group_name.clone()))
        .collect();
    for item in &mut items {
        if let Some(name) = runs.get(&item.group) {
            item.group_name.clone_from(name);
        }
    }
    items.sort_by(|a, b| {
        (&a.group_name, &a.group, order(b), &a.path).cmp(&(
            &b.group_name,
            &b.group,
            order(a),
            &b.path,
        ))
    });
    Ok(TrainingScan {
        root: root.display().to_string(),
        items,
        unreadable: scan.unreadable,
    })
}

/// What a user most likely wants comes first: the version saved for use, the
/// end of the training, then the latest checkpoint.
fn order(item: &TrainingItem) -> (u8, u64) {
    let rank = match item.stage {
        TrainingStage::Saved => 2,
        TrainingStage::Final => 1,
        _ => 0,
    };
    (rank, item.number.unwrap_or(0))
}

fn recommend(items: &mut [(TrainingItem, Option<Fingerprint>)]) {
    let mut best: HashMap<String, usize> = HashMap::new();
    for (index, (item, _)) in items.iter().enumerate() {
        if item.state == TrainingState::Unusable {
            continue;
        }
        let current = best.entry(item.group.clone()).or_insert(index);
        if order(item) > order(&items[*current].0) {
            *current = index;
        }
    }
    let mut chosen: Vec<_> = best.into_values().collect();
    chosen.sort_unstable();
    // The same weights under two names are imported once.
    let mut seen = HashSet::new();
    for index in chosen {
        let fingerprint = items[index].1;
        if fingerprint.is_none_or(|fingerprint| seen.insert(fingerprint)) {
            items[index].0.recommended = true;
        }
    }
}

impl Scan<'_> {
    fn check(&self) -> Result<()> {
        ensure!(
            !self.cancel.is_cancelled(),
            Problem::new(ProblemCode::Cancelled, "")
        );
        Ok(())
    }

    fn folder(&mut self, folder: &Path) -> Result<()> {
        self.check()?;
        for found in recognize::folder(folder) {
            self.add(found, None);
        }
        let entries = match fs::read_dir(folder) {
            Ok(entries) => entries,
            Err(error) => {
                if error.kind() == io::ErrorKind::PermissionDenied {
                    self.unreadable.push(folder.display().to_string());
                }
                return Ok(());
            }
        };
        let mut folders = Vec::new();
        for entry in entries.flatten() {
            // Links may lead out of the chosen folder, or in circles.
            let Ok(kind) = entry.file_type() else {
                continue;
            };
            if kind.is_dir() {
                folders.push(entry.path());
            } else if kind.is_file() && archive::is_zip(&entry.path()) {
                self.archives.push(entry.path());
            } else if kind.is_file()
                && recognize::is_pytorch(&entry.path())
                && self.loose.len() < LOOSE
            {
                self.loose.push(entry.path());
            }
        }
        folders.sort();
        for folder in folders {
            let name = file_name(&folder).to_lowercase();
            // A bundled interpreter; `python.exe` may also lie at the top of
            // a package that has its results in subfolders.
            let environment = folder.join("pyvenv.cfg").is_file()
                || folder.join("Lib").join("site-packages").is_dir() && generic_python(&name);
            if !environment && !name.starts_with('.') && !SKIPPED.contains(&name.as_str()) {
                self.folder(&folder)?;
            }
        }
        Ok(())
    }

    fn archive(&mut self, path: &Path) -> Result<()> {
        for folder in archive::folders(path)? {
            self.check()?;
            let space = archive::Workspace::new()?;
            archive::unpack(path, &folder, space.path(), self.cancel)?;
            for found in recognize::folder(space.path()) {
                // A packed copy of a folder that is listed anyway.
                let own = fingerprint(&found.weights);
                if own.is_some() && self.items.iter().any(|(_, other)| *other == own) {
                    continue;
                }
                self.add(found, Some((path, &folder)));
            }
        }
        Ok(())
    }

    /// Adds a result that stands on its own. The name of a file tells more
    /// about why it cannot be used than the folder around it.
    fn add_chosen(&mut self, found: Found) {
        let file = found.path.is_file().then(|| file_name(&found.path));
        self.add(found, None);
        if let (Some(name), Some((item, _))) = (file, self.items.last_mut()) {
            if item.state == TrainingState::Unusable {
                item.group.clone_from(&item.path);
                item.group_name.clone_from(&name);
                item.name = name;
            }
        }
    }

    fn add(&mut self, found: Found, packed: Option<(&Path, &str)>) {
        let shown = match packed {
            Some((archive, "")) => archive.with_extension(""),
            Some((archive, folder)) => archive.with_extension("").join(folder),
            None => found.path.clone(),
        };
        let own = fingerprint(&found.weights);
        let naming = recognize::naming(&found, &shown, &mut self.records);
        let imported = own.is_some_and(|own| self.library.contains(&written(own)));
        let source = Source {
            path: packed.map_or(found.path.clone(), |(archive, _)| archive.to_owned()),
            inner: packed.map(|(_, folder)| match found.path.is_file() {
                true => format!("{folder}/{}", file_name(&found.path)),
                false => folder.to_owned(),
            }),
        };
        let state = if imported {
            TrainingState::Imported
        } else if found.needs_speaker {
            TrainingState::NeedsSpeaker
        } else if found.problem.is_some() {
            TrainingState::Unusable
        } else if found.base.is_none() {
            TrainingState::NeedsBase
        } else {
            TrainingState::Ready
        };
        let (scale, limit) = found.scale().unzip();
        self.items.push((
            TrainingItem {
                path: source.path.display().to_string(),
                inner: source.inner,
                kind: found.manifest.kind.id().to_owned(),
                group: naming.group,
                group_name: naming.group_name,
                name: naming.name,
                stage: found.stage,
                number: found.number,
                base_model: found.base.map(|base| base.id.to_owned()),
                evidence: found.evidence,
                state,
                problem: found.problem,
                recommended: false,
                lora_scale: scale,
                max_lora_scale: limit,
            },
            own,
        ));
    }
}

fn generic_python(name: &str) -> bool {
    name.starts_with("python") || ["runtime", "env"].contains(&name)
}
