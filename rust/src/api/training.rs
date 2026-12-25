use crate::{
    api::{assets::AssetEntry, models::blocking, problem::Problem},
    assets, bases, logs,
    training::{self, speaker, Source},
};
use std::{path::PathBuf, sync::Mutex};
use tokio_util::sync::CancellationToken;

/// The point of the training a result was saved at.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum TrainingStage {
    /// Kept as a finished result by the training program, or exported.
    Saved,
    Final,
    Best,
    Step,
    Epoch,
    Other,
}

/// How the base model of a result is known.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum BaseEvidence {
    None,
    /// The configuration the training wrote beside the weights.
    Config,
    /// The record of the program that saved the result.
    Record,
    /// Names and shapes of the tensors.
    Tensors,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum TrainingState {
    Ready,
    /// The library has the same weights.
    Imported,
    /// The files do not tell the base model; the user has to.
    NeedsBase,
    /// Lacks only its speaker embedding, which `compute_speaker` computes.
    NeedsSpeaker,
    /// `problem` says why.
    Unusable,
}

#[derive(Debug, Clone)]
pub struct TrainingItem {
    /// Folder, file or archive.
    pub path: String,
    /// Place inside the archive `path`.
    pub inner: Option<String>,
    /// Asset kind id.
    pub kind: String,
    /// Results of one training run share this.
    pub group: String,
    pub group_name: String,
    /// Suggested name, without the stage.
    pub name: String,
    pub stage: TrainingStage,
    /// Step or epoch.
    pub number: Option<u64>,
    pub base_model: Option<String>,
    pub evidence: BaseEvidence,
    pub state: TrainingState,
    pub problem: Option<Problem>,
    /// The one to pick from its group when the user has no preference.
    pub recommended: bool,
    /// Default strength and its limit; absent for kinds without one.
    pub lora_scale: Option<f64>,
    pub max_lora_scale: Option<f64>,
}

#[derive(Debug, Clone)]
pub struct TrainingScan {
    pub root: String,
    pub items: Vec<TrainingItem>,
    /// Folders Windows did not let Studio read.
    pub unreadable: Vec<String>,
}

/// A base model a training result can belong to.
#[derive(Debug, Clone)]
pub struct BaseModel {
    pub id: String,
    pub name: String,
}

#[derive(Debug, Clone)]
pub struct TrainingImport {
    pub path: String,
    pub inner: Option<String>,
    pub name: String,
    pub base_model: String,
    /// Default strength; absent keeps the recorded one.
    pub lora_scale: Option<f64>,
}

fn source(path: String, inner: Option<String>) -> Source {
    Source {
        path: path.into(),
        inner,
    }
}

fn library() -> PathBuf {
    assets::root().components().collect()
}

/// Cancels the scan, import or computation in progress; the dialog runs one at a time.
static CURRENT: Mutex<Option<CancellationToken>> = Mutex::new(None);

fn begin() -> CancellationToken {
    let token = CancellationToken::new();
    if let Some(previous) = CURRENT.lock().unwrap().replace(token.clone()) {
        previous.cancel();
    }
    token
}

#[flutter_rust_bridge::frb(sync)]
pub fn base_models() -> Vec<BaseModel> {
    bases::ALL
        .into_iter()
        .map(|base| BaseModel {
            id: base.id.into(),
            name: base.name.into(),
        })
        .collect()
}

/// Lists the training results in a folder, an archive or a file. Nothing is
/// imported or changed.
pub async fn scan_training(path: String) -> Result<TrainingScan, Problem> {
    let cancel = begin();
    blocking(move || training::scan(&PathBuf::from(path), &library(), &cancel)).await
}

#[flutter_rust_bridge::frb(sync)]
pub fn cancel_training() {
    if let Some(token) = CURRENT.lock().unwrap().take() {
        token.cancel();
    }
}

/// Fails with the reason when a result cannot belong to `base_model`.
pub async fn check_training_base(
    path: String,
    inner: Option<String>,
    base_model: String,
) -> Result<(), Problem> {
    blocking(move || training::check_base(&source(path, inner), &base_model)).await
}

/// Imports a result. `cancel_training` stops it and leaves nothing behind.
pub async fn import_training(request: TrainingImport) -> Result<AssetEntry, Problem> {
    let cancel = begin();
    blocking(move || {
        let asset = training::import(
            &library(),
            &source(request.path, request.inner),
            &request.name,
            &request.base_model,
            request.lora_scale,
            &cancel,
        )?;
        logs::info(
            "studio",
            format!("asset library: imported \"{}\"", asset.manifest.name),
        );
        Ok(asset.into())
    })
    .await
}

/// The clip a LoRA was trained with, when its training project tells.
pub async fn training_audio(path: String, inner: Option<String>) -> Option<String> {
    blocking(move || Ok(speaker::reference_audio(&source(path, inner))))
        .await
        .ok()?
        .map(|path| path.display().to_string())
}

/// Computes the speaker embedding a result lacks from `audio`, the clip it was
/// trained with. The base model has to be installed. The returned item lies in
/// a temporary folder that lasts until `close_training`.
pub async fn compute_speaker(
    path: String,
    inner: Option<String>,
    audio: String,
) -> Result<TrainingItem, Problem> {
    let cancel = begin();
    crate::run(async move {
        speaker::run(
            &source(path, inner),
            &PathBuf::from(audio),
            &library(),
            &cancel,
        )
        .await
    })
    .await
    .map_err(Problem::from_error)
}

/// Stops what is running and deletes temporary results.
pub async fn close_training() {
    cancel_training();
    let _ = blocking(|| {
        speaker::clear();
        Ok(())
    })
    .await;
}
