use crate::{
    api::{assets::AssetEntry, models::blocking, problem::Problem},
    assets, bases, logs,
    training::{self, export, Source},
};
use std::{path::PathBuf, sync::Mutex};
use tokio_util::sync::CancellationToken;

/// The point of the training a result was saved at.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum TrainingStage {
    /// Kept as a voice by the training program, or exported.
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
    /// The record of the program that saved the voice.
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
    /// Needs the training project's Python, see `export_need`.
    NeedsExport,
    /// `problem` says why.
    Unusable,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum ExportNeed {
    /// The LoRA weights are in a PyTorch file.
    Adapter,
    /// A Qwen3 LoRA lacks its speaker embedding.
    SpeakerEmbedding,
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
    pub export_need: Option<ExportNeed>,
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
    /// Interpreters found in the folder.
    pub pythons: Vec<String>,
    /// Folders Windows did not let Studio read.
    pub unreadable: Vec<String>,
}

/// A base model a voice can belong to.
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

/// What the export of a speaker embedding needs. Empty fields are for the
/// user to fill in.
#[derive(Debug, Clone)]
pub struct ExportMaterials {
    /// Folder with the original weights of the base model.
    pub base_folder: Option<String>,
    /// The clip the voice was trained with.
    pub audio: Option<String>,
}

#[derive(Debug, Clone)]
pub struct TrainingExport {
    pub path: String,
    pub inner: Option<String>,
    pub python: String,
    pub materials: ExportMaterials,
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

/// Cancels the scan or export in progress; the dialog runs one at a time.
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

pub async fn import_training(request: TrainingImport) -> Result<AssetEntry, Problem> {
    blocking(move || {
        let asset = training::import(
            &library(),
            &source(request.path, request.inner),
            &request.name,
            &request.base_model,
            request.lora_scale,
        )?;
        logs::info(
            "studio",
            format!("asset library: imported \"{}\"", asset.manifest.name),
        );
        Ok(asset.into())
    })
    .await
}

/// Checks that an interpreter can do an export; returns its versions.
pub async fn check_python(python: String, need: ExportNeed) -> Result<String, Problem> {
    crate::run(async move {
        export::check(&PathBuf::from(python), need, &CancellationToken::new()).await
    })
    .await
    .map_err(Problem::from_error)
}

pub async fn export_materials(
    path: String,
    inner: Option<String>,
) -> Result<ExportMaterials, Problem> {
    blocking(move || {
        let found = export::materials(&source(path, inner))?;
        let text = |path: Option<PathBuf>| path.map(|path| path.display().to_string());
        Ok(ExportMaterials {
            base_folder: text(found.base),
            audio: text(found.audio),
        })
    })
    .await
}

/// Completes a result with the training project's Python. The returned item
/// lies in a temporary folder that lasts until `close_training`.
pub async fn export_training(request: TrainingExport) -> Result<TrainingItem, Problem> {
    let cancel = begin();
    crate::run(async move {
        let given = |text: Option<String>| text.filter(|text| !text.is_empty()).map(PathBuf::from);
        export::run(
            &source(request.path, request.inner),
            &PathBuf::from(request.python),
            &export::Materials {
                base: given(request.materials.base_folder),
                audio: given(request.materials.audio),
            },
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
        export::clear();
        Ok(())
    })
    .await;
}
