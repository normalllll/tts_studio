//! Runs the program that writes down what recordings say and finds when each
//! word is spoken. It works through one batch and ends, which frees its
//! memory.

use super::compare::Word;
use crate::{
    api::problem::{Problem, ProblemCode},
    engine::{diagnose, process},
    logs, settings,
};
use anyhow::{bail, Context, Result};
use serde::Deserialize;
use serde_json::{json, Value};
use std::{
    collections::HashMap,
    path::{Path, PathBuf},
    process::Stdio,
    sync::{Arc, Mutex},
};
use tokio::{
    io::{AsyncBufReadExt, AsyncRead, BufReader},
    process::Command,
};
use tokio_util::sync::CancellationToken;

const LOG: &str = "speech-check";
const PROTOCOL: u64 = 1;
/// The models take no longer recordings.
pub const MAX_SECONDS: f64 = 115.0;

pub struct Models {
    pub recognizer: PathBuf,
    pub aligner: PathBuf,
}

pub struct Item {
    pub path: String,
    pub text: String,
    pub language: Option<&'static str>,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Stage {
    Recognize,
    Align,
}

/// What was found out about one recording.
#[derive(Debug, Default)]
pub struct Speech {
    pub heard: Option<String>,
    pub language: Option<String>,
    /// The words of the script, and of what was heard.
    pub script_words: Vec<Word>,
    pub heard_words: Vec<Word>,
    pub problem: Option<Problem>,
}

#[derive(Debug, Default)]
pub struct Outcome {
    pub items: Vec<Speech>,
    pub device: Option<String>,
    /// Why the CPU was used although a GPU was wanted.
    pub fallback: Option<Problem>,
}

#[derive(Debug, Deserialize)]
#[serde(tag = "event", rename_all = "snake_case")]
enum Event {
    Start {
        protocol: u64,
        device: String,
        fallback: Option<Failure>,
    },
    Stage {
        stage: String,
    },
    Recognized {
        id: String,
        text: String,
        language: Option<String>,
    },
    Aligned {
        id: String,
        source: String,
        words: Vec<Word>,
    },
    ItemError {
        id: String,
        #[serde(flatten)]
        failure: Failure,
    },
    Done,
    Error(Failure),
    #[serde(other)]
    Unknown,
}

#[derive(Debug, Deserialize)]
struct Failure {
    code: String,
    #[serde(default)]
    message: String,
}

impl Failure {
    fn problem(self) -> Problem {
        let code = match self.code.as_str() {
            "model_missing" => ProblemCode::ModelNotInstalled,
            "model_invalid" => ProblemCode::IncompleteModel,
            "audio_invalid" => ProblemCode::AudioUnreadable,
            "out_of_memory" => ProblemCode::OutOfMemory,
            "device_unavailable" => ProblemCode::GpuUnavailable,
            _ => ProblemCode::Other,
        };
        // These are told apart by words the engines use as well.
        if matches!(
            self.code.as_str(),
            "device_unavailable" | "library_missing" | "library_mismatch"
        ) {
            if let Some(problem) = diagnose::diagnose(&self.message) {
                return problem;
            }
        }
        Problem::new(code, self.message)
    }
}

/// The program that comes with Studio.
pub fn program() -> PathBuf {
    settings::studio_dir()
        .join("bin/engines")
        .join(format!("speech-check{}", std::env::consts::EXE_SUFFIX))
}

/// A request that is deleted with the check.
struct Request(PathBuf);

impl Drop for Request {
    fn drop(&mut self) {
        let _ = std::fs::remove_file(&self.0);
    }
}

/// Passes each line on until the stream ends.
async fn lines(stream: impl AsyncRead + Unpin, mut take: impl FnMut(&str)) {
    let mut reader = BufReader::new(stream);
    let mut line = Vec::new();
    loop {
        line.clear();
        match reader.read_until(b'\n', &mut line).await {
            Ok(0) | Err(_) => break,
            Ok(_) => take(String::from_utf8_lossy(&line).trim()),
        }
    }
}

/// Recognizes every recording and then aligns it. `progress` is called with
/// the stage and how many of how many steps of it are done.
pub async fn run(
    program: &Path,
    models: &Models,
    device: &str,
    items: &[Item],
    cancel: &CancellationToken,
    mut progress: impl FnMut(Stage, usize, usize),
) -> Result<Outcome> {
    let request = Request(std::env::temp_dir().join(format!(
        "tts-studio-check-{}-{:08x}.json",
        std::process::id(),
        rand::random::<u32>()
    )));
    let threads = std::thread::available_parallelism().map_or(4, |count| count.get().min(8));
    let list: Vec<Value> = items
        .iter()
        .enumerate()
        .map(|(id, item)| {
            let mut value = json!({
                "id": id.to_string(),
                "path": item.path,
                "text": item.text,
            });
            if let Some(language) = item.language {
                value["language"] = json!(language);
            }
            value
        })
        .collect();
    let body = json!({
        "protocol": PROTOCOL,
        "asr_model": models.recognizer,
        "align_model": models.aligner,
        "device": device,
        "threads": threads,
        "items": list,
    });
    std::fs::write(&request.0, body.to_string())
        .with_context(|| format!("cannot write {}", request.0.display()))?;

    let mut command = Command::new(program);
    command
        .arg("--request")
        .arg(&request.0)
        .env("TTS_STUDIO_PARENT_PID", std::process::id().to_string())
        .stdin(Stdio::null())
        .stdout(Stdio::piped())
        .stderr(Stdio::piped());
    let mut child = process::spawn_hidden(command, LOG).map_err(|error| {
        logs::error(LOG, format!("cannot start {}: {error}", program.display()));
        Problem::new(ProblemCode::EngineMissing, program.display().to_string())
    })?;
    let printed = Arc::new(Mutex::new(diagnose::Printed::default()));
    let errors = child.stderr.take().map(|stream| {
        let printed = printed.clone();
        tokio::spawn(async move {
            lines(stream, |line| {
                if !line.is_empty() {
                    printed.lock().unwrap().observe(line);
                    logs::push(LOG, logs::LogLevel::Output, line);
                }
            })
            .await;
        })
    });

    let mut outcome = Outcome {
        items: items.iter().map(|_| Speech::default()).collect(),
        ..Default::default()
    };
    let mut state = Reading {
        outcome: &mut outcome,
        stage: Stage::Recognize,
        done: 0,
        finished: false,
        failure: None,
    };
    let output = child.stdout.take().context("no output")?;
    let read = lines(output, |line| {
        if let Ok(event) = serde_json::from_str(line) {
            state.take(event, items, &mut progress);
        } else if !line.is_empty() {
            logs::push(LOG, logs::LogLevel::Output, line);
        }
    });
    tokio::select! {
        () = read => {}
        () = cancel.cancelled() => {
            process::terminate(&mut child).await;
            bail!(Problem::new(ProblemCode::Cancelled, ""));
        }
    }
    let status = child.wait().await?;
    if let Some(errors) = errors {
        let _ = errors.await;
    }
    let (finished, failure) = (state.finished, state.failure);
    let printed = printed.lock().unwrap().problem.take();
    if let Some(failure) = failure {
        let known = diagnose::conclude(&failure.detail, printed, true);
        bail!(match known {
            Some(known) if failure.code == ProblemCode::Other => known,
            _ => failure,
        });
    }
    if !finished {
        let text = format!("the process exited ({status})");
        bail!(diagnose::conclude(&text, printed, true)
            .unwrap_or_else(|| Problem::new(ProblemCode::EngineExited, text)));
    }
    // One recording that fails says so in its report; the same reason for
    // all of them is no matter of the recordings.
    let failed = |speech: &Speech| speech.heard.is_none() && speech.problem.is_some();
    if outcome.items.iter().all(failed) {
        if let Some(problem) = outcome.items.first().and_then(|item| item.problem.clone()) {
            if problem.code != ProblemCode::AudioUnreadable {
                bail!(problem);
            }
        }
    }
    Ok(outcome)
}

struct Reading<'a> {
    outcome: &'a mut Outcome,
    stage: Stage,
    done: usize,
    finished: bool,
    failure: Option<Problem>,
}

impl Reading<'_> {
    fn take(
        &mut self,
        event: Event,
        items: &[Item],
        progress: &mut impl FnMut(Stage, usize, usize),
    ) {
        let item = |outcome: &'_ mut Outcome, id: &str| -> Option<usize> {
            id.parse()
                .ok()
                .filter(|&index: &usize| index < outcome.items.len())
        };
        match event {
            Event::Start {
                protocol,
                device,
                fallback,
            } => {
                if protocol != PROTOCOL {
                    let text = format!("speech-check speaks protocol {protocol}");
                    self.failure = Some(Problem::new(ProblemCode::EngineMissing, text));
                }
                self.outcome.device = Some(device);
                self.outcome.fallback = fallback.map(Failure::problem);
                return;
            }
            Event::Stage { stage } => {
                self.stage = match stage.as_str() {
                    "align" => Stage::Align,
                    _ => Stage::Recognize,
                };
                self.done = 0;
            }
            Event::Recognized { id, text, language } => {
                let Some(index) = item(self.outcome, &id) else {
                    return;
                };
                let speech = &mut self.outcome.items[index];
                speech.heard = Some(text.trim().to_owned());
                speech.language = language;
                self.done += 1;
            }
            Event::Aligned { id, source, words } => {
                let Some(index) = item(self.outcome, &id) else {
                    return;
                };
                let speech = &mut self.outcome.items[index];
                match source.as_str() {
                    "text" => speech.script_words = words,
                    _ => speech.heard_words = words,
                }
                self.done += 1;
            }
            Event::ItemError { id, failure } => {
                let Some(index) = item(self.outcome, &id) else {
                    return;
                };
                let problem = failure.problem();
                logs::warn(LOG, format!("{}: {problem}", items[index].path));
                self.outcome.items[index].problem = Some(problem);
                self.done += 1;
            }
            Event::Done => self.finished = true,
            Event::Error(failure) => {
                let problem = failure.problem();
                logs::error(LOG, problem.to_string());
                self.failure = Some(problem);
                return;
            }
            Event::Unknown => return,
        }
        // The script and what was heard are aligned one after the other.
        let total = match self.stage {
            Stage::Recognize => items.len(),
            Stage::Align => self
                .outcome
                .items
                .iter()
                .zip(items)
                .map(|(speech, item)| {
                    usize::from(speech.heard.as_ref().is_some_and(|text| !text.is_empty()))
                        + usize::from(!item.text.is_empty())
                })
                .sum(),
        };
        progress(self.stage, self.done.min(total), total);
    }
}

/// Languages by the names engines use for them.
pub fn language(name: &str) -> Option<&'static str> {
    static NAMES: std::sync::LazyLock<HashMap<&str, &str>> = std::sync::LazyLock::new(|| {
        [
            ("zh", "chinese"),
            ("en", "english"),
            ("ja", "japanese"),
            ("ko", "korean"),
            ("de", "german"),
            ("fr", "french"),
            ("ru", "russian"),
            ("pt", "portuguese"),
            ("es", "spanish"),
            ("it", "italian"),
            ("yue", "cantonese"),
        ]
        .into_iter()
        .flat_map(|(code, name)| [(code, code), (name, code)])
        .chain([("jp", "ja"), ("cn", "zh"), ("zh-cn", "zh"), ("zh-tw", "zh")])
        .collect()
    });
    NAMES.get(name.trim().to_lowercase().as_str()).copied()
}

#[cfg(test)]
mod tests {
    use super::*;

    fn event(line: &str) -> Event {
        serde_json::from_str(line).unwrap()
    }

    fn items(count: usize) -> Vec<Item> {
        (0..count)
            .map(|i| Item {
                path: format!("{i}.wav"),
                text: "text".into(),
                language: None,
            })
            .collect()
    }

    #[test]
    fn follows_the_events_and_skips_unknown_ones() {
        let items = items(2);
        let mut outcome = Outcome {
            items: vec![Speech::default(), Speech::default()],
            ..Default::default()
        };
        let mut state = Reading {
            outcome: &mut outcome,
            stage: Stage::Recognize,
            done: 0,
            finished: false,
            failure: None,
        };
        let mut steps = Vec::new();
        for line in [
            r#"{"event":"start","protocol":1,"device":"cpu","fallback":{"code":"out_of_memory","message":"full"},"new":1}"#,
            r#"{"event":"stage","stage":"recognize","total":2}"#,
            r#"{"event":"recognized","id":"0","text":" hello ","language":"English"}"#,
            r#"{"event":"item_error","id":"1","stage":"recognize","code":"audio_invalid","message":"bad"}"#,
            r#"{"event":"recognized","id":"9","text":"stray","language":null}"#,
            r#"{"event":"heartbeat"}"#,
            r#"{"event":"stage","stage":"align","total":2}"#,
            r#"{"event":"aligned","id":"0","source":"text","words":[{"word":"text","start":0,"end":0.5,"confidence":1}]}"#,
            r#"{"event":"aligned","id":"0","source":"heard","words":[]}"#,
            r#"{"event":"done"}"#,
        ] {
            state.take(event(line), &items, &mut |stage, done, total| {
                steps.push((stage, done, total));
            });
        }
        assert!(state.finished && state.failure.is_none());
        assert_eq!(outcome.fallback.unwrap().code, ProblemCode::OutOfMemory);
        assert_eq!(outcome.items[0].heard.as_deref(), Some("hello"));
        assert_eq!(outcome.items[0].script_words.len(), 1);
        let problem = outcome.items[1].problem.as_ref().unwrap();
        assert_eq!(problem.code, ProblemCode::AudioUnreadable);
        assert_eq!(steps[2], (Stage::Recognize, 2, 2));
        assert_eq!(steps.last(), Some(&(Stage::Align, 2, 3)));
    }

    #[test]
    fn languages_have_one_code() {
        assert_eq!(language("Japanese"), Some("ja"));
        assert_eq!(language("zh"), Some("zh"));
        assert_eq!(language("auto"), None);
    }
}
