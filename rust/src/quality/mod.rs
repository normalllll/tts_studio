//! Checking dubbing recordings. Sound is measured here; what the recordings
//! say is recognized by a separate program when its models are installed.
//! The result only points out what to listen to.

mod compare;
mod cuts;
mod diff;
mod groups;
mod metrics;
mod reading;
mod speech;
mod text;

pub use crate::api::quality::{CheckProgress, CheckStage};
use crate::{
    api::problem::{Problem, ProblemCode},
    models,
};
use anyhow::{bail, Context, Result};
use compare::Word;
use cuts::Cuts;
use metrics::Measures;
use serde::Serialize;
use serde_json::{json, Map, Value};
use speech::{Item, Speech, Stage};
use std::{
    collections::HashSet,
    path::{Path, PathBuf},
    sync::{Mutex, OnceLock},
    time::{Duration, Instant},
};
use text::{normalized, Aliases};
use tokio::sync::broadcast;
use tokio_util::sync::CancellationToken;

/// Something to listen to. One without a start concerns the whole recording.
#[derive(Debug, Clone, Default, PartialEq, Serialize)]
pub struct Finding {
    pub kind: String,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub start: Option<f64>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub end: Option<f64>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub detail: Option<String>,
    /// Whether it is only worth knowing, and no doubt.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub note: Option<bool>,
}

impl Finding {
    fn at(kind: &str, start: f64, end: f64) -> Self {
        Self {
            kind: kind.to_owned(),
            start: Some(rounded(start, 3)),
            end: Some(rounded(end, 3)),
            ..Default::default()
        }
    }
}

fn rounded(value: f64, digits: i32) -> f64 {
    let scale = 10f64.powi(digits);
    (value * scale).round() / scale
}

/// One recording and what is known about it so far.
#[derive(Debug, Default)]
struct Row {
    /// What the caller sent; the results are added to it.
    fields: Map<String, Value>,
    number: Option<i64>,
    /// Whether it goes on from the recording before it.
    continued: bool,
    /// Role, language and style; only recordings alike in all are compared.
    group: String,
    measures: Measures,
    issues: Vec<String>,
    findings: Vec<Finding>,
    /// Characters per second.
    speed: f64,
    heard: Option<String>,
    /// How much of the script was heard, from 0 to 1.
    likeness: Option<f64>,
    /// None when it was not looked for, `Some(None)` when nothing was found.
    alignment: Option<Option<Cuts>>,
    /// What was checked: `sound`, `words`, `captions`.
    checks: Vec<&'static str>,
    /// Why its words were not checked although they should have been:
    /// `long` or `failed`.
    unread: Option<&'static str>,
}

impl Row {
    fn new(fields: Map<String, Value>) -> Self {
        Self {
            number: fields.get("number").and_then(Value::as_i64),
            continued: fields.get("continued").and_then(Value::as_bool) == Some(true),
            group: json!([
                fields.get("role"),
                fields.get("language"),
                fields.get("style")
            ])
            .to_string(),
            fields,
            ..Default::default()
        }
    }

    fn field(&self, key: &str) -> &str {
        self.fields
            .get(key)
            .and_then(Value::as_str)
            .unwrap_or_default()
    }

    fn captions(&self) -> Vec<String> {
        self.fields
            .get("captions")
            .and_then(Value::as_array)
            .into_iter()
            .flatten()
            .filter_map(|caption| caption.as_str().map(str::to_owned))
            .collect()
    }

    fn issue(&mut self, kind: &str) {
        self.issues.push(kind.to_owned());
    }

    fn into_json(mut self) -> Value {
        let measures = &self.measures;
        let mut set = |key: &str, value: Value| self.fields.insert(key.to_owned(), value);
        set("seconds", json!(measures.seconds));
        set("db", json!(measures.db));
        set("f0", json!(measures.f0));
        set("span", json!(measures.span));
        set("speed", json!(self.speed));
        set("issues", json!(self.issues));
        set("findings", json!(self.findings));
        set("checks", json!(self.checks));
        if let Some(unread) = self.unread {
            set("unread", json!(unread));
        }
        if let Some(heard) = self.heard {
            set("heard", json!(heard));
        }
        if let Some(cuts) = self.alignment {
            set("alignment", json!(cuts));
        }
        Value::Object(self.fields)
    }
}

pub struct Options {
    pub aliases: Map<String, Value>,
    /// Whether to check what the recordings say too.
    pub speech: bool,
    /// `auto`, `cpu` or `cuda:N`.
    pub device: String,
}

pub struct Report {
    pub rows: Vec<Value>,
    pub device: Option<String>,
    pub fallback: Option<Problem>,
}

/// The check in progress. Its models cannot be deleted meanwhile.
fn running() -> &'static Mutex<Option<CancellationToken>> {
    static RUNNING: Mutex<Option<CancellationToken>> = Mutex::new(None);
    &RUNNING
}

struct Turn(CancellationToken);

impl Turn {
    fn take() -> Result<Self> {
        let mut running = running().lock().unwrap();
        if running.is_some() {
            bail!(Problem::new(ProblemCode::CheckRunning, ""));
        }
        let cancel = CancellationToken::new();
        *running = Some(cancel.clone());
        Ok(Self(cancel))
    }
}

impl Drop for Turn {
    fn drop(&mut self) {
        *running().lock().unwrap() = None;
    }
}

/// Keeps checks from starting until it is dropped. Fails during a check.
pub fn claim() -> Result<impl Drop> {
    Turn::take()
}

/// Ends the check in progress, whose caller gets `Cancelled`.
pub fn cancel() {
    if let Some(cancel) = &*running().lock().unwrap() {
        cancel.cancel();
    }
}

fn events() -> &'static broadcast::Sender<CheckProgress> {
    static EVENTS: OnceLock<broadcast::Sender<CheckProgress>> = OnceLock::new();
    EVENTS.get_or_init(|| broadcast::channel(256).0)
}

pub fn subscribe() -> broadcast::Receiver<CheckProgress> {
    events().subscribe()
}

/// Reports at most four times a second, and whenever a stage begins or ends.
#[derive(Default)]
struct Reporter(Option<(CheckStage, Instant)>);

impl Reporter {
    fn report(&mut self, stage: CheckStage, done: usize, total: usize) {
        let recent = self.0.is_some_and(|(last, time)| {
            last == stage && time.elapsed() < Duration::from_millis(250)
        });
        if recent && done < total {
            return;
        }
        self.0 = Some((stage, Instant::now()));
        let _ = events().send(CheckProgress {
            stage,
            done: done as u32,
            total: total as u32,
        });
    }
}

pub async fn check(rows: Vec<Map<String, Value>>, options: Options) -> Result<Report> {
    let turn = Turn::take()?;
    let models = if options.speech {
        let (recognizer, aligner) = models::speech_models()?;
        Some((
            speech::program(),
            speech::Models {
                recognizer,
                aligner,
            },
        ))
    } else {
        None
    };
    let aliases = Aliases::new(&options.aliases);
    let mut reporter = Reporter::default();
    let mut rows: Vec<Row> = rows.into_iter().map(Row::new).collect();

    let total = rows.len();
    reporter.report(CheckStage::Measuring, 0, total);
    for (i, row) in rows.iter_mut().enumerate() {
        let path = PathBuf::from(row.field("path"));
        let work = tokio::task::spawn_blocking(move || {
            anyhow::Ok(metrics::measure(&crate::speech::read_mono(
                &path,
                metrics::RATE,
            )?))
        });
        row.measures = tokio::select! {
            measures = work => measures??,
            () = turn.0.cancelled() => bail!(Problem::new(ProblemCode::Cancelled, "")),
        };
        reporter.report(CheckStage::Measuring, i + 1, total);
    }

    let mut report = Report {
        rows: Vec::new(),
        device: None,
        fallback: None,
    };
    let mut heard = Vec::new();
    if let Some((program, models)) = models {
        let items: Vec<Item> = rows
            .iter()
            .map(|row| Item {
                path: row.field("path").to_owned(),
                text: row.field("text").to_owned(),
                language: speech::language(row.field("language")),
            })
            .collect();
        reporter.report(CheckStage::Recognizing, 0, total);
        let result = speech::run(
            &program,
            &models,
            &options.device,
            &items,
            &turn.0,
            |stage, done, total| {
                let stage = match stage {
                    Stage::Recognize => CheckStage::Recognizing,
                    Stage::Align => CheckStage::Aligning,
                };
                reporter.report(stage, done, total);
            },
        )
        .await;
        let outcome = match result {
            Err(error) => {
                if let Some(problem) = Problem::of(&error).filter(|problem| {
                    // The files looked complete before the check.
                    matches!(
                        problem.code,
                        ProblemCode::IncompleteModel | ProblemCode::ModelNotInstalled
                    )
                }) {
                    models::distrust_speech_models(problem);
                }
                return Err(error);
            }
            Ok(outcome) => outcome,
        };
        report.device = outcome.device;
        report.fallback = outcome.fallback;
        heard = outcome.items;
    }
    report.rows = tokio::task::spawn_blocking(move || conclude(rows, heard, &aliases)).await??;
    Ok(report)
}

/// Draws the conclusions from what was measured and heard.
fn conclude(mut rows: Vec<Row>, speech: Vec<Speech>, aliases: &Aliases) -> Result<Vec<Value>> {
    let mut seen = HashSet::new();
    let mut speech = speech.into_iter();
    for row in &mut rows {
        row.checks.push("sound");
        row.issues = std::mem::take(&mut row.measures.issues);
        row.findings = std::mem::take(&mut row.measures.findings);
        if !seen.insert(row.measures.fingerprint.clone()) {
            row.issue("duplicate");
        }
        if let Some(speech) = speech.next() {
            hear(row, speech, aliases)?;
        }
        let spoken = normalized(row.field("text"), aliases).len();
        if row.measures.seconds > 0.0 {
            row.speed = spoken as f64 / row.measures.seconds;
        }
    }
    groups::continuity(&mut rows);
    groups::outliers(&mut rows);
    Ok(rows.into_iter().map(Row::into_json).collect())
}

/// Compares what a recording says with its script.
fn hear(row: &mut Row, speech: Speech, aliases: &Aliases) -> Result<()> {
    let Some(heard) = speech.heard else {
        let long = row.measures.seconds > speech::MAX_SECONDS;
        row.unread = Some(if long { "long" } else { "failed" });
        return Ok(());
    };
    if row.field("text").trim().is_empty() {
        row.fields.insert("text".into(), json!(heard));
    }
    let seconds = row.measures.seconds;
    let language = speech::language(row.field("language"))
        .or_else(|| speech::language(speech.language.as_deref()?));
    let clock = compare::clock(&heard, &speech.heard_words, seconds, aliases);
    let script = row.field("text").to_owned();
    for (issue, finding) in compare::compare(&script, &heard, seconds, aliases, &clock, language) {
        row.issues.push(issue);
        row.findings.push(finding);
    }
    row.likeness = compare::likeness(&script, &heard, aliases, language);
    row.checks.push("words");
    let captions = row.captions();
    let aligned = |words: &[Word]| !words.is_empty();
    if captions.len() > 1 && (aligned(&speech.script_words) || aligned(&speech.heard_words)) {
        let samples = crate::speech::read_mono(Path::new(row.field("path")), cuts::RATE)?;
        let script = cuts::boundaries(&captions, &speech.script_words);
        row.alignment = Some(cuts::find(
            &samples,
            &captions,
            &heard,
            aliases,
            &clock,
            script.as_deref(),
        ));
        row.checks.push("captions");
    }
    row.heard = Some(heard);
    Ok(())
}

/// The rows of a request, as the interface sends them.
pub fn rows(text: &str) -> Result<Vec<Map<String, Value>>> {
    serde_json::from_str(text).context("invalid recordings")
}

#[cfg(test)]
mod tests;
