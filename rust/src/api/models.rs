use crate::{api::problem::Problem, frb_generated::StreamSink, models};
use std::path::PathBuf;

/// Where a model of the download list stands. What is on disk decides;
/// `Queued` to `Checking` are the steps of a running installation.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum ModelPhase {
    NotInstalled,
    /// Partly downloaded; installing again continues.
    Paused,
    Queued,
    Downloading,
    Verifying,
    Converting,
    Checking,
    Installed,
    /// A file with the model's name exists, but no engine can load it.
    Damaged,
}

/// A base model Studio can install.
#[derive(Debug, Clone)]
pub struct ModelEntry {
    pub id: String,
    pub name: String,
    /// Purpose, as JSON text keyed by language.
    pub description_json: String,
    pub engine_id: String,
    /// Base model identifier of the LoRAs and other assets trained on it.
    pub base_model: String,
    pub languages: Vec<String>,
    /// Bytes to download, without parts other models already brought.
    pub download_bytes: u64,
    /// Bytes the finished model takes.
    pub installed_bytes: u64,
    /// Bytes the installation needs at its peak.
    pub disk_bytes: u64,
    /// Whether the download is converted after it finished.
    pub converts: bool,
    /// Where the finished model is, or will be.
    pub path: String,
    pub phase: ModelPhase,
    /// Bytes of the current phase; for `Paused`, of the download.
    pub done: u64,
    pub total: u64,
    pub bytes_per_second: u64,
    /// Id of the download source in use.
    pub source: Option<String>,
    /// Why the last installation stopped.
    pub problem: Option<Problem>,
}

#[derive(Debug, Clone)]
pub struct DownloadSource {
    pub id: String,
    /// Name, as JSON text keyed by language.
    pub name_json: String,
}

/// The model file an engine is set to load.
#[derive(Debug, Clone)]
pub struct EngineModel {
    pub engine_id: String,
    /// Key of the engine setting that holds the path.
    pub setting: String,
    pub path: String,
    /// Base model identifier, when the file is usable.
    pub base_model: Option<String>,
    /// Why the engine cannot load it.
    pub problem: Option<Problem>,
}

pub async fn list_models() -> Result<Vec<ModelEntry>, Problem> {
    blocking(|| Ok(models::list())).await
}

/// Entries as they change, several times a second while installing.
pub fn watch_models(sink: StreamSink<ModelEntry>) {
    let mut receiver = models::subscribe();
    crate::runtime().spawn(async move {
        loop {
            match receiver.recv().await {
                Ok(entry) => {
                    if sink.add(entry).is_err() {
                        break;
                    }
                }
                Err(tokio::sync::broadcast::error::RecvError::Lagged(_)) => continue,
                Err(_) => break,
            }
        }
    });
}

#[flutter_rust_bridge::frb(sync)]
pub fn download_sources() -> Vec<DownloadSource> {
    models::sources()
}

/// Installs a model, or continues an installation. Returns at once; progress
/// and failures arrive through `watch_models`.
pub async fn install_model(id: String) -> Result<(), Problem> {
    blocking(move || models::install(&id)).await
}

/// Stops an installation and keeps what was downloaded.
pub async fn pause_model(id: String) -> Result<(), Problem> {
    crate::run(async move { models::stop(&id, false).await })
        .await
        .map_err(Problem::from_error)
}

/// Stops an installation and deletes what was downloaded for this model.
pub async fn cancel_model(id: String) -> Result<(), Problem> {
    crate::run(async move { models::stop(&id, true).await })
        .await
        .map_err(Problem::from_error)
}

/// The model file of every engine that has one on the download list.
pub async fn engine_models() -> Result<Vec<EngineModel>, Problem> {
    blocking(|| Ok(models::engine_models())).await
}

/// Checks a file the user chose for an engine.
pub async fn check_model_file(engine_id: String, path: String) -> Result<EngineModel, Problem> {
    blocking(move || models::check_file(&engine_id, &PathBuf::from(path))).await
}

pub(crate) async fn blocking<T: Send + 'static>(
    work: impl FnOnce() -> anyhow::Result<T> + Send + 'static,
) -> Result<T, Problem> {
    crate::run(async { tokio::task::spawn_blocking(work).await? })
        .await
        .map_err(Problem::from_error)
}
