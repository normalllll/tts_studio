use crate::{
    api::{models::blocking, problem::Problem},
    assets, logs, recording, run, settings,
};
use anyhow::{Context, Result};
use std::path::PathBuf;

/// One asset of the library (see `assets::Manifest`).
#[derive(Debug, Clone)]
pub struct AssetEntry {
    pub id: String,
    /// Absolute asset folder, the value an `asset` parameter takes.
    pub directory: String,
    pub kind: String,
    pub name: String,
    /// Engine family; absent for assets every engine accepts.
    pub family: Option<String>,
    pub model: Option<String>,
    pub text: Option<String>,
    pub language: Option<String>,
    /// Audio the UI can play for this asset.
    pub preview_path: Option<String>,
    /// The scale a LoRA was imported with.
    pub lora_scale: Option<f64>,
}

#[derive(Debug, Clone)]
pub struct AssetLibrary {
    pub root: String,
    pub assets: Vec<AssetEntry>,
    /// Folders that could not be read as assets.
    pub problems: Vec<String>,
}

impl From<assets::Asset> for AssetEntry {
    fn from(asset: assets::Asset) -> Self {
        Self {
            preview_path: asset.preview_path().map(|path| path.display().to_string()),
            lora_scale: asset
                .manifest
                .defaults
                .get("lora_scale")
                .and_then(serde_json::Value::as_f64),
            directory: asset.directory.display().to_string(),
            kind: asset.manifest.kind.id().to_owned(),
            id: asset.id,
            name: asset.manifest.name,
            family: asset.manifest.family,
            model: asset.manifest.model,
            text: asset.manifest.text,
            language: asset.manifest.language,
        }
    }
}

pub async fn list_assets() -> Result<AssetLibrary> {
    run(async {
        Ok(tokio::task::spawn_blocking(|| {
            // One separator style, so a saved parameter value compares equal
            // to the listed asset folder.
            let root: PathBuf = assets::root().components().collect();
            let (found, problems) = assets::list(&root);
            for problem in &problems {
                logs::warn("studio", format!("asset library: {problem}"));
            }
            AssetLibrary {
                root: root.display().to_string(),
                assets: found.into_iter().map(AssetEntry::from).collect(),
                problems,
            }
        })
        .await?)
    })
    .await
}

/// Extensions of the audio files a recording can be imported from.
#[flutter_rust_bridge::frb(sync)]
pub fn recording_extensions() -> Vec<String> {
    recording::EXTENSIONS.map(str::to_owned).to_vec()
}

/// Seconds of sound in an audio file. Fails when it cannot be used.
pub async fn recording_duration(path: String) -> Result<f64, Problem> {
    blocking(move || recording::duration(&PathBuf::from(path))).await
}

/// The path of a WAV file with the same sound, for parameters that take one:
/// `path` itself, or a copy under the user folder.
pub async fn recording_as_wav(path: String) -> Result<String, Problem> {
    blocking(move || {
        let source = PathBuf::from(&path);
        if assets::is_wav(&source) && recording::is_plain_wav(&source) {
            return Ok(path);
        }
        let print = crate::files::file_fingerprint(&source)
            .with_context(|| format!("cannot open {}", source.display()))?;
        let id: String = print[..8].iter().map(|b| format!("{b:02x}")).collect();
        let folder = settings::resolve("user/recordings");
        std::fs::create_dir_all(&folder)
            .with_context(|| format!("cannot write {}", folder.display()))?;
        let target = folder.join(format!("{id}.wav"));
        if !target.is_file() {
            let part = folder.join(format!("{id}.part"));
            recording::write_wav(&source, recording::Range::default(), &part)?;
            std::fs::rename(&part, &target)?;
        }
        Ok(target.display().to_string())
    })
    .await
}

/// Adds a recording with its transcript, whole or from `start` to `end`
/// seconds. An empty name takes the file's.
pub async fn import_reference(
    source: String,
    name: String,
    text: String,
    language: String,
    start: Option<f64>,
    end: Option<f64>,
) -> Result<AssetEntry, Problem> {
    blocking(move || {
        let root: PathBuf = assets::root().components().collect();
        let range = recording::Range {
            start: start.unwrap_or_default(),
            end,
        };
        let source = PathBuf::from(source);
        let asset = assets::import_reference(&root, &source, range, &name, &text, &language)?;
        logs::info(
            "studio",
            format!("asset library: imported \"{}\"", asset.manifest.name),
        );
        Ok(asset.into())
    })
    .await
}

/// Deletes the asset's folder permanently; the UI confirms first.
pub async fn delete_asset(id: String) -> Result<()> {
    run(async move {
        tokio::task::spawn_blocking(move || assets::delete(&assets::root(), &id)).await?
    })
    .await
}
