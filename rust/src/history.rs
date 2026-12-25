//! Generated audio is kept as `<id>.wav` with a `<id>.json` record next to it
//! in the output directory. The record is the full request snapshot, so a
//! result always shows the engine and parameters that produced it.

use crate::{engine::Synthesis, logs, settings};
use anyhow::{ensure, Context, Result};
use serde::{Deserialize, Serialize};
use serde_json::{Map, Value};
use std::{path::PathBuf, sync::OnceLock};
use tokio::sync::broadcast;

fn events() -> &'static broadcast::Sender<Record> {
    static EVENTS: OnceLock<broadcast::Sender<Record>> = OnceLock::new();
    EVENTS.get_or_init(|| broadcast::channel(64).0)
}

/// Every saved record, whichever entry point produced it.
pub fn subscribe() -> broadcast::Receiver<Record> {
    events().subscribe()
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Record {
    pub id: String,
    pub created_ms: i64,
    /// `studio` for manual synthesis, `jianying` or `gateway` otherwise.
    pub source: String,
    pub engine_id: String,
    pub engine_name: String,
    pub text: String,
    pub params: Map<String, Value>,
    pub metadata: Value,
    pub sample_rate: u32,
    pub duration_secs: f64,
    pub elapsed_secs: f64,
}

fn directory() -> PathBuf {
    settings::resolve(&settings::current().output_dir)
}

pub fn audio_path(id: &str) -> PathBuf {
    directory().join(format!("{id}.wav"))
}

fn valid_id(id: &str) -> bool {
    !id.is_empty() && id.chars().all(|c| c.is_ascii_alphanumeric() || c == '-')
}

pub fn save(
    source: &str,
    engine_id: &str,
    engine_name: &str,
    text: &str,
    synthesis: &Synthesis,
) -> Result<Record> {
    let directory = directory();
    std::fs::create_dir_all(&directory)
        .with_context(|| format!("cannot create {}", directory.display()))?;
    let created_ms = logs::now_ms();
    let id = format!("{created_ms}-{:04x}", rand::random::<u16>());
    let record = Record {
        id: id.clone(),
        created_ms,
        source: source.to_owned(),
        engine_id: engine_id.to_owned(),
        engine_name: engine_name.to_owned(),
        text: text.to_owned(),
        params: synthesis.params.clone(),
        metadata: synthesis.metadata.clone(),
        sample_rate: synthesis.sample_rate,
        duration_secs: synthesis.duration_secs,
        elapsed_secs: synthesis.elapsed_secs,
    };
    if let Some(original) = &synthesis.original {
        std::fs::write(directory.join(format!("{id}.original.wav")), original)?;
    }
    std::fs::write(directory.join(format!("{id}.wav")), &synthesis.wav)?;
    std::fs::write(
        directory.join(format!("{id}.json")),
        serde_json::to_vec_pretty(&record)?,
    )?;
    let _ = events().send(record.clone());
    Ok(record)
}

/// Synthesizes through the shared engine queue and records the result when
/// requested. Used by every entry point so they behave identically.
pub async fn generate(
    source: &str,
    engine_id: &str,
    text: &str,
    params: &Map<String, Value>,
    record: bool,
    cancel: &tokio_util::sync::CancellationToken,
) -> Result<(Synthesis, Option<Record>)> {
    // Only the desktop project can pass a previous take. Never persist its
    // path or codes as reusable engine settings, or broadcast codes to history.
    let project = if source == "studio" && engine_id == "qwen3tts" {
        params.get("_project_context")
    } else {
        None
    };
    // Saved settings can hold parameters of another model; a client that names
    // one would otherwise not learn that it had no effect.
    let declared_only = source == "gateway";
    let mut synthesis =
        crate::engine::synthesize(engine_id, text, params, declared_only, project, cancel).await?;
    let codes = project.and_then(|_| synthesis.metadata.as_object_mut()?.remove("_codec"));
    let mut saved = if record {
        let name = crate::engine::installed()
            .into_iter()
            .find(|engine| engine.manifest.id == engine_id)
            .map(|engine| engine.manifest.name)
            .unwrap_or_else(|| engine_id.to_owned());
        match save(source, engine_id, &name, text.trim(), &synthesis) {
            Ok(record) => Some(record),
            Err(error) => {
                logs::warn(
                    "studio",
                    format!("failed to save the generation record: {error:#}"),
                );
                None
            }
        }
    } else {
        None
    };
    if let (Some(record), Some(codes)) = (&mut saved, codes) {
        record.metadata["_codec"] = codes;
    }
    Ok((synthesis, saved))
}

/// Newest first. Records without audio are skipped. Ids start with the
/// creation time in milliseconds, so file names sort by age and only the
/// newest records are read.
pub fn list(limit: usize) -> Vec<Record> {
    let Ok(entries) = std::fs::read_dir(directory()) else {
        return Vec::new();
    };
    let mut paths: Vec<PathBuf> = entries
        .flatten()
        .map(|entry| entry.path())
        .filter(|path| path.extension().is_some_and(|ext| ext == "json"))
        .collect();
    paths.sort_by_key(|path| (age_key(path), path.clone()));
    paths.reverse();
    let mut records: Vec<Record> = paths
        .into_iter()
        .filter_map(|path| std::fs::read(&path).ok())
        .filter_map(|bytes| serde_json::from_slice::<Record>(&bytes).ok())
        .filter(|record| valid_id(&record.id) && audio_path(&record.id).is_file())
        .take(limit)
        .collect();
    records.sort_by_key(|record| std::cmp::Reverse(record.created_ms));
    records
}

/// Creation time parsed from a record file name; 0 for other names.
fn age_key(path: &std::path::Path) -> i64 {
    path.file_stem()
        .and_then(|stem| stem.to_str())
        .and_then(|stem| stem.split('-').next())
        .and_then(|ms| ms.parse().ok())
        .unwrap_or(0)
}

pub fn delete(id: &str) -> Result<()> {
    ensure!(valid_id(id), "invalid history id");
    let directory = directory();
    for extension in ["wav", "original.wav", "json"] {
        let path = directory.join(format!("{id}.{extension}"));
        if path.exists() {
            std::fs::remove_file(&path)
                .with_context(|| format!("cannot delete {}", path.display()))?;
        }
    }
    Ok(())
}
