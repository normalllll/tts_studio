use crate::{
    api::{models::ModelEntry, problem::Problem},
    frb_generated::StreamSink,
    models,
    quality::{self, Options},
};
use anyhow::Context;

/// The step a check of recordings is at.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum CheckStage {
    /// Level, pauses, pitch and other properties of the sound.
    Measuring,
    Recognizing,
    Aligning,
}

/// `done` of the `total` steps of a stage. The first report of a stage comes
/// while its model is loading.
#[derive(Debug, Clone)]
pub struct CheckProgress {
    pub stage: CheckStage,
    pub done: u32,
    pub total: u32,
}

#[derive(Debug, Clone)]
pub struct CheckReport {
    /// The recordings in order, each with what was found, as a JSON list.
    pub rows_json: String,
    /// What recognized the speech, `cpu` or `cuda:N`.
    pub device: Option<String>,
    /// Why the CPU was used although the device was left to choose.
    pub fallback: Option<Problem>,
}

/// Checks the recordings of a JSON list. `aliases_json` maps words to how they
/// are read; with `speech`, what the recordings say is checked too. One check
/// runs at a time.
pub async fn check_recordings(
    rows_json: String,
    aliases_json: String,
    speech: bool,
    device: String,
) -> Result<CheckReport, Problem> {
    crate::run(async move {
        let options = Options {
            aliases: serde_json::from_str(&aliases_json).context("invalid aliases")?,
            speech,
            device,
        };
        let report = quality::check(quality::rows(&rows_json)?, options).await?;
        Ok(CheckReport {
            rows_json: serde_json::to_string(&report.rows)?,
            device: report.device,
            fallback: report.fallback,
        })
    })
    .await
    .map_err(Problem::from_error)
}

/// Ends the check in progress; its caller gets `Cancelled`.
#[flutter_rust_bridge::frb(sync)]
pub fn cancel_check() {
    quality::cancel();
}

/// Progress of checks, at most four times a second.
pub fn watch_checks(sink: StreamSink<CheckProgress>) {
    let mut receiver = quality::subscribe();
    crate::runtime().spawn(async move {
        loop {
            match receiver.recv().await {
                Ok(progress) => {
                    if sink.add(progress).is_err() {
                        break;
                    }
                }
                Err(tokio::sync::broadcast::error::RecvError::Lagged(_)) => continue,
                Err(_) => break,
            }
        }
    });
}

/// The models that recognize and align speech, installed as one. Changes and
/// installation go through the functions for base models.
pub async fn speech_model() -> Result<ModelEntry, Problem> {
    super::models::blocking(|| Ok(models::speech_model())).await
}

/// How many bytes are lacking on the disk to install the speech models.
pub async fn speech_model_shortfall() -> Result<u64, Problem> {
    super::models::blocking(|| Ok(models::speech_model_shortfall())).await
}

/// Deletes the speech models and what was downloaded of them. Fails while a
/// check is running.
pub async fn delete_speech_model() -> Result<(), Problem> {
    crate::run(async { models::delete_speech_model().await })
        .await
        .map_err(Problem::from_error)
}
