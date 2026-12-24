use crate::{
    api::problem::Problem, frb_generated::StreamSink, gateway, history, logs, run, settings,
};
use anyhow::Result;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum LogLevel {
    Info,
    Warning,
    Error,
    /// Standard output or error stream of an engine process.
    Output,
}

#[derive(Debug, Clone)]
pub struct LogLine {
    pub sequence: u64,
    pub time_ms: i64,
    /// Engine id, `jianying`, or `studio` for the host and gateway.
    pub source: String,
    pub level: LogLevel,
    pub text: String,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum GatewayPhase {
    Stopped,
    Running,
    Failed,
}

#[derive(Debug, Clone)]
pub struct GatewayStatus {
    pub phase: GatewayPhase,
    pub url: Option<String>,
    pub port: Option<u16>,
    pub error: Option<String>,
    /// The failure when it is a known one.
    pub problem: Option<Problem>,
}

#[derive(Debug, Clone)]
pub struct Bootstrap {
    pub studio_dir: String,
    pub settings_path: String,
    /// Full settings document (see `settings::StudioSettings`).
    pub settings_json: String,
    pub settings_error: Option<String>,
    pub engine_problems: Vec<String>,
}

#[derive(Debug, Clone)]
pub struct HistoryEntry {
    pub id: String,
    pub created_ms: i64,
    pub source: String,
    pub engine_id: String,
    pub engine_name: String,
    pub text: String,
    pub params_json: String,
    pub metadata_json: String,
    pub audio_path: String,
    pub sample_rate: u32,
    pub duration_secs: f64,
    pub elapsed_secs: f64,
}

impl From<history::Record> for HistoryEntry {
    fn from(record: history::Record) -> Self {
        Self {
            audio_path: history::audio_path(&record.id).display().to_string(),
            params_json: serde_json::to_string(&record.params).unwrap_or_default(),
            metadata_json: record.metadata.to_string(),
            id: record.id,
            created_ms: record.created_ms,
            source: record.source,
            engine_id: record.engine_id,
            engine_name: record.engine_name,
            text: record.text,
            sample_rate: record.sample_rate,
            duration_secs: record.duration_secs,
            elapsed_secs: record.elapsed_secs,
        }
    }
}

#[flutter_rust_bridge::frb(init)]
pub fn init_app() {
    static INIT: std::sync::Once = std::sync::Once::new();
    INIT.call_once(flutter_rust_bridge::setup_default_user_utils);
}

/// Loads settings, discovers engines and starts the gateway and engines that
/// are configured to start automatically.
pub async fn bootstrap() -> Result<Bootstrap> {
    run(async {
        let problems = crate::engine::rescan();
        let current = settings::current();
        if current.gateway.auto_start && gateway::status().phase != GatewayPhase::Running {
            let _ = gateway::start().await;
        }
        crate::engine::start_auto_engines().await;
        Ok(Bootstrap {
            studio_dir: settings::studio_dir().display().to_string(),
            settings_path: settings::settings_path().display().to_string(),
            settings_json: serde_json::to_string(&current)?,
            settings_error: settings::load_error(),
            engine_problems: problems,
        })
    })
    .await
}

pub fn settings_json() -> Result<String> {
    Ok(serde_json::to_string(&settings::current())?)
}

/// Replaces the whole settings document. When the engine directories
/// changed they are rescanned and the problems found are returned; otherwise
/// the result is `None`. Gateway address changes apply on the next gateway
/// start.
pub async fn save_settings(json: String) -> Result<Option<Vec<String>>> {
    run(async move {
        let value: settings::StudioSettings = serde_json::from_str(&json)?;
        let dirs_changed = value.engine_dirs != settings::current().engine_dirs;
        settings::save(value)?;
        crate::models::source_changed();
        Ok(dirs_changed.then(crate::engine::rescan))
    })
    .await
}

/// Records a failure the interface describes in its own words.
#[flutter_rust_bridge::frb(sync)]
pub fn log_error(text: String) {
    logs::error("studio", text);
}

pub fn recent_logs() -> Vec<LogLine> {
    logs::recent()
}

pub fn watch_logs(sink: StreamSink<LogLine>) {
    let mut receiver = logs::subscribe();
    crate::runtime().spawn(async move {
        loop {
            match receiver.recv().await {
                Ok(line) => {
                    if sink.add(line).is_err() {
                        break;
                    }
                }
                Err(tokio::sync::broadcast::error::RecvError::Lagged(_)) => continue,
                Err(_) => break,
            }
        }
    });
}

pub fn gateway_status() -> GatewayStatus {
    gateway::status()
}

pub fn watch_gateway(sink: StreamSink<GatewayStatus>) {
    let mut receiver = gateway::subscribe();
    crate::runtime().spawn(async move {
        loop {
            match receiver.recv().await {
                Ok(status) => {
                    if sink.add(status).is_err() {
                        break;
                    }
                }
                Err(tokio::sync::broadcast::error::RecvError::Lagged(_)) => {
                    if sink.add(gateway::status()).is_err() {
                        break;
                    }
                }
                Err(_) => break,
            }
        }
    });
}

pub async fn start_gateway() -> Result<GatewayStatus, Problem> {
    run(gateway::start()).await.map_err(Problem::from_error)
}

pub async fn stop_gateway() -> Result<GatewayStatus> {
    run(async {
        gateway::stop().await;
        Ok(gateway::status())
    })
    .await
}

pub async fn list_history(limit: u32) -> Result<Vec<HistoryEntry>> {
    run(async move {
        Ok(history::list(limit as usize)
            .into_iter()
            .map(HistoryEntry::from)
            .collect())
    })
    .await
}

pub fn watch_history(sink: StreamSink<HistoryEntry>) {
    let mut receiver = history::subscribe();
    crate::runtime().spawn(async move {
        loop {
            match receiver.recv().await {
                Ok(record) => {
                    if sink.add(record.into()).is_err() {
                        break;
                    }
                }
                Err(tokio::sync::broadcast::error::RecvError::Lagged(_)) => continue,
                Err(_) => break,
            }
        }
    });
}

pub async fn delete_history(id: String) -> Result<()> {
    run(async move { history::delete(&id) }).await
}

/// Stops engines and the gateway before the window closes.
pub async fn shutdown() -> Result<()> {
    run(async {
        crate::models::stop_all().await;
        crate::engine::stop_all().await;
        gateway::stop().await;
        Ok(())
    })
    .await
}
