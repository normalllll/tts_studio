use crate::{assets, logs, run};
use anyhow::Result;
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
}

#[derive(Debug, Clone)]
pub struct AssetLibrary {
    pub root: String,
    pub assets: Vec<AssetEntry>,
    /// Folders that could not be read as assets.
    pub problems: Vec<String>,
}

/// What a chosen import source holds, and the base models to pick from.
#[derive(Debug, Clone)]
pub struct AssetSource {
    pub name: String,
    pub model: Option<String>,
    pub models: Vec<String>,
}

#[derive(Debug, Clone)]
pub struct AssetImport {
    pub kind: String,
    pub source: String,
    pub name: String,
    /// Transcript of a reference clip.
    pub text: String,
    pub language: String,
    pub model: String,
}

impl From<assets::Asset> for AssetEntry {
    fn from(asset: assets::Asset) -> Self {
        Self {
            preview_path: asset.preview_path().map(|path| path.display().to_string()),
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

/// Reads an import source without changing the library; fails when it is not
/// a usable source for `kind`.
pub async fn inspect_asset_source(kind: String, source: String) -> Result<AssetSource> {
    run(async move {
        tokio::task::spawn_blocking(move || {
            let kind = assets::AssetKind::parse(&kind)?;
            let info = assets::inspect(kind, &PathBuf::from(source))?;
            Ok(AssetSource {
                name: info.name,
                model: info.model,
                models: kind.models().iter().map(|m| (*m).to_owned()).collect(),
            })
        })
        .await?
    })
    .await
}

pub async fn import_asset(request: AssetImport) -> Result<AssetEntry> {
    run(async move {
        tokio::task::spawn_blocking(move || {
            let kind = assets::AssetKind::parse(&request.kind)?;
            let root: PathBuf = assets::root().components().collect();
            let asset = assets::import(
                &root,
                kind,
                &assets::Import {
                    source: request.source.into(),
                    name: request.name,
                    text: request.text,
                    language: request.language,
                    model: request.model,
                },
            )?;
            logs::info(
                "studio",
                format!("asset library: imported \"{}\"", asset.manifest.name),
            );
            Ok(asset.into())
        })
        .await?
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
