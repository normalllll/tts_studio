use crate::{
    api::{problem::Problem, studio::HistoryEntry},
    engine,
    frb_generated::StreamSink,
    history, run,
};
use anyhow::{Context, Result};
use serde_json::{json, Map, Value};
use std::{
    collections::HashMap,
    sync::{Mutex, OnceLock},
};
use tokio_util::sync::CancellationToken;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum EnginePhase {
    Stopped,
    Starting,
    Ready,
    Stopping,
    Failed,
}

#[derive(Debug, Clone)]
pub struct EngineSnapshot {
    pub id: String,
    pub phase: EnginePhase,
    /// Progress while starting, or the failure reason.
    pub message: Option<String>,
    /// The failure when it is a known one; while ready, what keeps the engine
    /// from using the GPU.
    pub problem: Option<Problem>,
    pub base_url: Option<String>,
    pub process_id: Option<u32>,
    pub busy: bool,
    pub waiting: u32,
    /// `GET /describe` document, present while ready.
    pub description_json: Option<String>,
}

/// Installed engines as JSON: `[{"manifest": {...}, "directory": "..."}]`.
pub fn installed_engines_json() -> Result<String> {
    let list: Vec<Value> = engine::installed()
        .into_iter()
        .map(|e| json!({"manifest": e.manifest, "directory": e.directory.display().to_string()}))
        .collect();
    Ok(serde_json::to_string(&list)?)
}

pub fn engine_problems() -> Vec<String> {
    engine::problems()
}

pub async fn rescan_engines() -> Result<Vec<String>> {
    run(async { Ok(engine::rescan()) }).await
}

pub fn engine_snapshots() -> Vec<EngineSnapshot> {
    engine::snapshots()
}

pub fn watch_engines(sink: StreamSink<EngineSnapshot>) {
    let mut receiver = engine::subscribe();
    crate::runtime().spawn(async move {
        loop {
            match receiver.recv().await {
                Ok(snapshot) => {
                    if sink.add(snapshot).is_err() {
                        break;
                    }
                }
                Err(tokio::sync::broadcast::error::RecvError::Lagged(_)) => {
                    // Resend everything so the UI converges on the latest state.
                    if engine::snapshots()
                        .into_iter()
                        .any(|s| sink.add(s).is_err())
                    {
                        break;
                    }
                }
                Err(_) => break,
            }
        }
    });
}

/// A running engine that starting another one would stop.
#[derive(Debug, Clone)]
pub struct EngineConflict {
    pub id: String,
    pub name: String,
    /// Synthesizing or with requests waiting; stopping it cancels them.
    pub busy: bool,
}

/// Engines that `start_engine(id)` would stop to stay within the running
/// limit, so the UI can confirm before interrupting work.
pub fn start_conflicts(id: String) -> Vec<EngineConflict> {
    engine::displaced(&id)
        .into_iter()
        .map(|engine| EngineConflict {
            id: engine.id,
            name: engine.name,
            busy: engine.busy,
        })
        .collect()
}

/// Starts an engine, stopping others when the running limit requires it.
pub async fn start_engine(id: String) -> Result<(), Problem> {
    run(async move { engine::start(&id, engine::Origin::User).await.map(|_| ()) })
        .await
        .map_err(Problem::from_error)
}

/// Asks a ready engine for its parameter list again.
pub async fn refresh_engine(id: String) -> Result<()> {
    run(async move { engine::refresh(&id).await }).await
}

pub async fn stop_engine(id: String) -> Result<()> {
    run(async move { engine::stop(&id).await }).await
}

/// Validates `params_json` against the engine's declared parameters and
/// returns the normalized values (defaults filled in) as JSON.
pub fn normalize_params(id: String, params_json: String) -> Result<String> {
    let description = engine::description(&id).context("engine is not ready")?;
    let params: Map<String, Value> = serde_json::from_str(&params_json)?;
    let values = engine::spec::normalize(&description.params, &params)?;
    Ok(serde_json::to_string(&values)?)
}

fn requests() -> &'static Mutex<HashMap<String, CancellationToken>> {
    static REQUESTS: OnceLock<Mutex<HashMap<String, CancellationToken>>> = OnceLock::new();
    REQUESTS.get_or_init(Default::default)
}

/// Outcome of a manual synthesis; `entry` is absent when it was cancelled.
#[derive(Debug, Clone)]
pub struct SynthesisOutcome {
    pub entry: Option<HistoryEntry>,
}

/// Synthesizes and records the result. `request_id` is chosen by the caller
/// so the request can be cancelled with `cancel_synthesis` while it waits or
/// runs.
pub async fn synthesize(
    request_id: String,
    engine_id: String,
    text: String,
    params_json: String,
) -> Result<SynthesisOutcome, Problem> {
    let cancel = CancellationToken::new();
    requests()
        .lock()
        .unwrap()
        .insert(request_id.clone(), cancel.clone());
    let result = run(async move {
        let params: Map<String, Value> = serde_json::from_str(&params_json)?;
        history::generate("studio", &engine_id, &text, &params, true, &cancel).await
    })
    .await;
    requests().lock().unwrap().remove(&request_id);
    match result {
        Ok((_, record)) => record
            .context("synthesis succeeded but the audio could not be saved")
            .map(|record| SynthesisOutcome {
                entry: Some(record.into()),
            })
            .map_err(Problem::from_error),
        Err(error) if engine::is_cancelled(&error) => Ok(SynthesisOutcome { entry: None }),
        Err(error) => Err(Problem::from_error(error)),
    }
}

/// Cancels a request started with `synthesize`; unknown ids are ignored.
pub fn cancel_synthesis(request_id: String) {
    if let Some(cancel) = requests().lock().unwrap().get(&request_id) {
        cancel.cancel();
    }
}
