//! Training results packed in a zip, as Irodori-TTS Desktop and Studio users
//! share them. Only files a result consists of are unpacked, under their own
//! plain names.

use super::recognize;
use crate::{
    api::problem::{Problem, ProblemCode},
    files::file_name,
};
use anyhow::{ensure, Context, Result};
use std::{
    collections::BTreeSet,
    fs::{self, File},
    io,
    path::{Path, PathBuf},
};
use tokio_util::sync::CancellationToken;
use zip::ZipArchive;

/// Larger than any LoRA; stops archives made to fill the disk.
const LIMIT: u64 = 8 << 30;

/// A folder for temporary files, deleted with its contents when dropped.
#[derive(Debug)]
pub struct Workspace(PathBuf);

impl Workspace {
    pub fn new() -> Result<Self> {
        let path = std::env::temp_dir().join(format!("tts-studio-{:016x}", rand::random::<u64>()));
        fs::create_dir_all(&path).with_context(|| format!("cannot write {}", path.display()))?;
        Ok(Self(path))
    }
    pub fn path(&self) -> &Path {
        &self.0
    }
}

impl Drop for Workspace {
    fn drop(&mut self) {
        let _ = fs::remove_dir_all(&self.0);
    }
}

pub fn is_zip(path: &Path) -> bool {
    path.extension()
        .is_some_and(|extension| extension.eq_ignore_ascii_case("zip"))
}

fn split(entry: &str) -> (&str, &str) {
    entry.rsplit_once('/').unwrap_or(("", entry))
}

fn weights(name: &str) -> bool {
    name.ends_with(".safetensors") && name != "speaker_embedding.safetensors"
        || recognize::PYTORCH_ADAPTERS.contains(&name)
}

fn open(path: &Path) -> Result<ZipArchive<File>> {
    let file = File::open(path).with_context(|| format!("cannot open {}", path.display()))?;
    ZipArchive::new(file)
        .map_err(|_| Problem::new(ProblemCode::DamagedFile, file_name(path)).into())
}

/// The folders of an archive that hold trained weights.
pub fn folders(path: &Path) -> Result<Vec<String>> {
    let archive = open(path)?;
    let folders: BTreeSet<_> = archive
        .file_names()
        .map(split)
        .filter(|(folder, name)| weights(name) && !folder.split('/').any(|part| part == "__MACOSX"))
        .map(|(folder, _)| folder.to_owned())
        .collect();
    Ok(folders.into_iter().collect())
}

/// Unpacks the files directly in `folder` of the archive into `target`.
pub fn unpack(path: &Path, folder: &str, target: &Path, cancel: &CancellationToken) -> Result<()> {
    let mut archive = open(path)?;
    let damaged = || Problem::new(ProblemCode::DamagedFile, file_name(path));
    let mut total = 0;
    for index in 0..archive.len() {
        ensure!(
            !cancel.is_cancelled(),
            Problem::new(ProblemCode::Cancelled, "")
        );
        let mut entry = archive.by_index(index).map_err(|_| damaged())?;
        let name = entry.name().to_owned();
        let (inside, name) = split(&name);
        let wanted = weights(name)
            || name.ends_with(".safetensors")
            || Path::new(name).extension().is_some_and(|end| end == "json");
        if entry.is_dir() || inside != folder || !wanted || name.contains(['\\', ':']) {
            continue;
        }
        total += entry.size();
        ensure!(total <= LIMIT, damaged());
        let mut output = File::create(target.join(name))?;
        // Reading to the end also verifies the checksum.
        let size = entry.size();
        let copied = io::copy(&mut io::Read::take(&mut entry, size + 1), &mut output);
        match copied {
            Ok(count) if count == size => {}
            Ok(_) => return Err(damaged().into()),
            Err(error) if error.raw_os_error().is_some() => return Err(error.into()),
            Err(_) => return Err(damaged().into()),
        }
    }
    Ok(())
}
