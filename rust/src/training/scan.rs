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

type Fingerprint = (u64, [u8; 32]);

fn fingerprint(path: &Path) -> Option<Fingerprint> {
    let size = fs::metadata(path).ok()?.len();
    Some((size, files::file_fingerprint(path).ok()?))
}

/// The weights of the assets already in the library.
fn library(root: &Path) -> HashSet<Fingerprint> {
    assets::list(root)
        .0
        .iter()
        .filter_map(|asset| {
            let key = asset.manifest.kind.files()[0].0;
            fingerprint(&asset.directory.join(asset.manifest.files.get(key)?))
        })
        .collect()
}

struct Scan<'a> {
    cancel: &'a CancellationToken,
    library: HashSet<Fingerprint>,
    records: Records,
    items: Vec<(TrainingItem, Option<Fingerprint>)>,
    archives: Vec<PathBuf>,
    pythons: Vec<String>,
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
        pythons: Vec::new(),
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
            _ => recognize::file(root).into_iter().collect(),
        };
        ensure!(
            !found.is_empty(),
            Problem::new(ProblemCode::NotTrainingResult, name)
        );
        for found in found {
            scan.add(found, None);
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
    scan.pythons.sort();
    scan.pythons.dedup();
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
        pythons: scan.pythons,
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
            }
        }
        folders.sort();
        for folder in folders {
            let python = ["python.exe", "Scripts/python.exe", "bin/python3"]
                .iter()
                .map(|name| folder.join(name))
                .find(|path| path.is_file());
            if let Some(python) = python {
                let python: PathBuf = python.components().collect();
                self.pythons.push(python.display().to_string());
            }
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

    fn add(&mut self, found: Found, packed: Option<(&Path, &str)>) {
        let shown = match packed {
            Some((archive, "")) => archive.with_extension(""),
            Some((archive, folder)) => archive.with_extension("").join(folder),
            None => found.path.clone(),
        };
        let own = fingerprint(&found.weights);
        let naming = recognize::naming(&found, &shown, &mut self.records);
        let imported = own.is_some_and(|own| self.library.contains(&own));
        let source = Source {
            path: packed.map_or(found.path.clone(), |(archive, _)| archive.to_owned()),
            inner: packed.map(|(_, folder)| match found.path.is_file() {
                true => format!("{folder}/{}", file_name(&found.path)),
                false => folder.to_owned(),
            }),
        };
        let state = if imported {
            TrainingState::Imported
        } else if found.need.is_some() {
            TrainingState::NeedsExport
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
                export_need: found.need,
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
