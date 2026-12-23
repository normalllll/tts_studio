//! Importing trained voices: finding them in a folder the user chose,
//! recognizing what they are and copying them into the asset library. The
//! training project is only read.

mod archive;
pub mod export;
mod recognize;
mod scan;

pub use scan::scan;

use crate::{
    api::problem::{Problem, ProblemCode},
    assets::{self, Asset},
    bases,
};
use anyhow::{ensure, Context, Result};
use archive::Workspace;
use recognize::Found;
use serde_json::json;
use std::path::{Path, PathBuf};
use tokio_util::sync::CancellationToken;

/// Where a training result is: a folder, a file, or a place in an archive.
#[derive(Debug, Clone)]
pub struct Source {
    pub path: PathBuf,
    /// Folder or file inside the archive `path`.
    pub inner: Option<String>,
}

/// Recognizes a result again. An archive is unpacked into the workspace,
/// which has to outlive the use of the files.
fn open(source: &Source, cancel: &CancellationToken) -> Result<(Found, Option<Workspace>)> {
    let missing = || {
        Problem::new(
            ProblemCode::NotTrainingResult,
            source.path.display().to_string(),
        )
    };
    let Some(inner) = &source.inner else {
        std::fs::metadata(&source.path)
            .with_context(|| format!("cannot open {}", source.path.display()))?;
        let found = if source.path.is_dir() {
            recognize::folder(&source.path).into_iter().next()
        } else {
            recognize::file(&source.path)
        };
        return Ok((found.ok_or_else(missing)?, None));
    };
    let space = Workspace::new()?;
    let (folder, file) = match inner.strip_suffix(".safetensors") {
        Some(_) => inner.rsplit_once('/').unwrap_or(("", inner)),
        None => (inner.as_str(), ""),
    };
    archive::unpack(&source.path, folder, space.path(), cancel)?;
    let found = if file.is_empty() {
        recognize::folder(space.path()).into_iter().next()
    } else {
        recognize::file(&space.path().join(file))
    };
    Ok((found.ok_or_else(missing)?, Some(space)))
}

/// Explains why a result cannot belong to `base`.
pub fn check_base(source: &Source, base: &str) -> Result<()> {
    let (found, _space) = open(source, &CancellationToken::new())?;
    let base = bases::find(base).with_context(|| format!("unknown base model {base}"))?;
    Ok(found.check_base(base)?)
}

/// Copies a result into the library at `root`.
pub fn import(
    root: &Path,
    source: &Source,
    name: &str,
    base: &str,
    lora_scale: Option<f64>,
) -> Result<Asset> {
    let (mut found, _space) = open(source, &CancellationToken::new())?;
    if let Some(problem) = found.problem.take() {
        return Err(problem.into());
    }
    let base = bases::find(base).with_context(|| format!("unknown base model {base}"))?;
    found.check_base(base)?;
    if let (Some(value), Some((_, limit))) = (lora_scale, found.scale()) {
        ensure!(
            (0.0..=limit).contains(&value),
            Problem::new(ProblemCode::InvalidScale, limit.to_string())
        );
        found
            .manifest
            .defaults
            .insert("lora_scale".into(), json!(value));
    }
    found.manifest.name = name.trim().to_owned();
    found.manifest.model = Some(base.id.to_owned());
    assets::publish(root, &found.manifest, &found.files)
}

#[cfg(test)]
mod tests;
