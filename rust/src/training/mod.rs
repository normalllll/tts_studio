//! Importing training results: finding them in a folder the user chose,
//! recognizing what they are and copying them into the asset library. The
//! training project is only read.

mod archive;
mod pytorch;
mod recognize;
mod scan;
pub mod speaker;

pub use scan::scan;

use crate::{
    api::problem::{Problem, ProblemCode},
    assets::{self, Asset, Content},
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

/// Converts weights in a PyTorch file and lets `found` use the result, which
/// lies in the returned folder.
fn convert(found: &mut Found, cancel: &CancellationToken) -> Result<Option<Workspace>> {
    if !recognize::is_pytorch(&found.weights) {
        return Ok(None);
    }
    let space = Workspace::new()?;
    let output = space.path().join(recognize::ADAPTER);
    pytorch::convert_lora(&found.weights, &output, cancel)
        .map_err(|error| error.explain(&found.weights))?;
    scan::note_converted(&found.weights, &mut found.manifest.source);
    for (content, _) in &mut found.files {
        if matches!(content, Content::Copy(path) if *path == found.weights) {
            *content = Content::Copy(output.clone());
        }
    }
    found.weights = output;
    Ok(Some(space))
}

/// Copies a result into the library at `root`. A cancel leaves nothing there.
pub fn import(
    root: &Path,
    source: &Source,
    name: &str,
    base: &str,
    lora_scale: Option<f64>,
    cancel: &CancellationToken,
) -> Result<Asset> {
    let (mut found, _space) = open(source, cancel)?;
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
    let _converted = convert(&mut found, cancel)?;
    ensure!(
        !cancel.is_cancelled(),
        Problem::new(ProblemCode::Cancelled, "")
    );
    assets::publish(root, &found.manifest, &found.files)
}

#[cfg(test)]
mod tests;
