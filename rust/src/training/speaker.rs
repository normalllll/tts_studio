//! Completes a Qwen3 LoRA that lacks its speaker embedding. The engine program
//! computes it from the reference audio of the training, with the speaker
//! encoder of the installed base model. The training project is only read.

use super::{archive::Workspace, convert, open, recognize, scan, Source};
use crate::{
    api::{
        problem::{Problem, ProblemCode},
        training::TrainingItem,
    },
    bases::Base,
    engine::{diagnose::diagnose, process},
    files::{self, file_name},
    logs, models, recording, settings,
};
use anyhow::{bail, ensure, Context, Result};
use serde_json::{json, Value};
use std::{
    fs,
    path::{Path, PathBuf},
    process::Stdio,
    sync::Mutex,
};
use tokio::{
    io::{AsyncBufReadExt, AsyncReadExt, BufReader},
    process::Command,
};
use tokio_util::sync::CancellationToken;

const LOG: &str = "speaker";
const EMBEDDING: &str = "speaker_embedding.safetensors";

/// Completed results wait here until they are imported or given up.
static COMPLETED: Mutex<Vec<Workspace>> = Mutex::new(Vec::new());

/// Deletes the completed results.
pub fn clear() {
    COMPLETED.lock().unwrap().clear();
}

/// The clip a run took its speaker embedding from, when the training project
/// tells: every line of the training list names it. The list lies beside the
/// checkpoints or their folder.
pub fn reference_audio(source: &Source) -> Option<PathBuf> {
    use std::io::BufRead;
    if source.inner.is_some() {
        return None;
    }
    for folder in source.path.ancestors().skip(1).take(3) {
        let mut lists: Vec<_> = fs::read_dir(folder)
            .ok()?
            .flatten()
            .map(|entry| entry.path())
            .filter(|path| {
                let name = file_name(path).to_lowercase();
                name.starts_with("train") && name.ends_with(".jsonl")
            })
            .collect();
        lists.sort();
        for list in lists {
            let mut line = String::new();
            let read = fs::File::open(&list)
                .and_then(|file| std::io::BufReader::new(file).read_line(&mut line));
            let value: Value = match read {
                Ok(_) => serde_json::from_str(&line).unwrap_or_default(),
                Err(_) => continue,
            };
            // Relative paths start at the list; an absolute one replaces it.
            let audio = value["ref_audio"].as_str().map(|path| folder.join(path));
            if let Some(audio) = audio.filter(|path| path.is_file()) {
                return Some(audio.components().collect());
            }
        }
    }
    None
}

/// Completes a result in a temporary folder and reports what is there now.
pub async fn run(
    source: &Source,
    audio: &Path,
    library: &Path,
    cancel: &CancellationToken,
) -> Result<TrainingItem> {
    let space = Workspace::new()?;
    // The folder keeps its name, which tells the stage of the training.
    let name = match &source.inner {
        Some(inner) if !inner.is_empty() => file_name(Path::new(inner)),
        _ => file_name(&source.path),
    };
    let folder = space.path().join("result").join(name);
    let clip = space.path().join("reference.wav");
    let base = {
        let (source, audio, cancel) = (source.clone(), audio.to_owned(), cancel.clone());
        let (folder, clip) = (folder.clone(), clip.clone());
        tokio::task::spawn_blocking(move || prepare(&source, &audio, &folder, &clip, &cancel))
            .await??
    };
    let model = {
        let id = base.id;
        tokio::task::spawn_blocking(move || models::installed_base(id)).await?
    }
    .ok_or_else(|| Problem::new(ProblemCode::ModelNotInstalled, base.name))?;
    let request = json!({
        "protocol": 1,
        "model": model,
        "audio": clip,
        "output": folder.join(EMBEDDING),
    });
    extract(space.path(), &request, &file_name(audio), cancel).await?;

    let library = library.to_owned();
    let token = cancel.clone();
    let result = tokio::task::spawn_blocking(move || scan(&folder, &library, &token)).await??;
    let item = result
        .items
        .into_iter()
        .next()
        .ok_or_else(|| Problem::new(ProblemCode::SpeakerFailed, "no result"))?;
    if let Some(problem) = &item.problem {
        return Err(problem.clone().into());
    }
    COMPLETED.lock().unwrap().push(space);
    Ok(item)
}

/// Collects the files of a result in `folder`, its weights as safetensors, and
/// writes the whole reference audio to `clip`. Returns the base model.
fn prepare(
    source: &Source,
    audio: &Path,
    folder: &Path,
    clip: &Path,
    cancel: &CancellationToken,
) -> Result<Base> {
    let (mut found, _unpacked) = open(source, cancel)?;
    ensure!(
        found.needs_speaker,
        "the result does not lack only its speaker embedding"
    );
    let base = found.base.context("the base model is unknown")?;
    recording::write_wav(audio, recording::Range::default(), clip)?;
    let _converted = convert(&mut found, cancel)?;
    fs::create_dir_all(folder)?;
    let settings = ["adapter_config.json", "config.json", "inference.json"]
        .map(|name| (found.path.join(name), name));
    for (from, name) in [(found.weights.clone(), recognize::ADAPTER)]
        .into_iter()
        .chain(settings)
    {
        if from.is_file() {
            fs::copy(&from, folder.join(name))
                .with_context(|| format!("cannot copy {}", from.display()))?;
        }
    }
    Ok(base)
}

/// Runs the engine program, which writes the embedding and ends.
async fn extract(
    space: &Path,
    request: &Value,
    audio: &str,
    cancel: &CancellationToken,
) -> Result<()> {
    let program = settings::engine_program("qwen3tts");
    let input = space.join("request.json");
    fs::write(&input, request.to_string())?;
    let mut command = Command::new(&program);
    command
        .args(["--extract-speaker", "--request"])
        .arg(&input)
        .current_dir(space)
        .env("TTS_STUDIO_PARENT_PID", std::process::id().to_string())
        .stdin(Stdio::null())
        .stdout(Stdio::piped())
        .stderr(Stdio::piped());
    let mut child = process::spawn_hidden(command, LOG)
        .map_err(|_| Problem::new(ProblemCode::EngineMissing, program.display().to_string()))?;
    let mut output = child.stdout.take().context("no output")?;
    let mut lines = BufReader::new(child.stderr.take().context("no output")?);
    let work = async {
        let (mut text, mut last) = (Vec::new(), String::new());
        let errors = async {
            let mut line = Vec::new();
            while matches!(lines.read_until(b'\n', &mut line).await, Ok(count) if count > 0) {
                let text = String::from_utf8_lossy(&line).trim_end().to_owned();
                line.clear();
                if !text.trim().is_empty() {
                    logs::push(LOG, logs::LogLevel::Output, &text);
                    last = text;
                }
            }
        };
        let (read, ()) = tokio::join!(output.read_to_end(&mut text), errors);
        read?;
        anyhow::Ok((String::from_utf8_lossy(&text).into_owned(), last))
    };
    let result = tokio::select! {
        result = work => Some(result?),
        () = cancel.cancelled() => None,
    };
    let Some((events, last)) = result else {
        process::terminate(&mut child).await;
        bail!(Problem::new(ProblemCode::Cancelled, ""));
    };
    child.wait().await?;
    outcome(&events, &last, audio).inspect_err(|error| logs::error(LOG, format!("{error:#}")))
}

/// What the program's events say. `last` is the last line it logged, for an
/// end without an event.
fn outcome(events: &str, last: &str, audio: &str) -> Result<()> {
    let event: Value = events
        .lines()
        .rev()
        .find_map(|line| serde_json::from_str(line).ok())
        .unwrap_or_default();
    if event["event"] == "done" {
        return Ok(());
    }
    let message = event["message"].as_str().unwrap_or(last);
    let problem = match event["code"].as_str().unwrap_or_default() {
        "audio_invalid" => Problem::new(ProblemCode::AudioUnreadable, audio),
        "audio_too_short" => Problem::new(ProblemCode::AudioTooShort, audio),
        "model_missing" => Problem::new(
            ProblemCode::ModelNotInstalled,
            file_name(Path::new(message)),
        ),
        // The header was read before, so the rest of the file is damaged.
        "model_invalid" => {
            let name = message.split_once(": ").map_or(message, |(name, _)| name);
            Problem::new(ProblemCode::IncompleteModel, name)
        }
        "write_failed" if files::free_space(&std::env::temp_dir()).is_some_and(|b| b < 1 << 20) => {
            Problem::new(ProblemCode::DiskFull, message)
        }
        _ => diagnose(message).unwrap_or_else(|| Problem::new(ProblemCode::SpeakerFailed, message)),
    };
    bail!(problem)
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::files::testing::Temp;

    #[test]
    fn finds_the_clip_a_speaker_was_trained_with() {
        let temp = Temp::new();
        let clip = temp.write("run/wav/参考 1.wav", "");
        temp.write(
            "run/train.raw.jsonl",
            json!({"audio": "a.wav", "ref_audio": "wav/参考 1.wav"}).to_string() + "\n{}\n",
        );
        temp.write(
            "run/val.jsonl",
            json!({"ref_audio": "gone.wav"}).to_string(),
        );
        let weights = temp.write("run/checkpoints/checkpoint-epoch-1/adapter_model.bin", "");
        let checkpoint = weights.parent().unwrap();
        let audio = |path: &Path, inner: Option<&str>| {
            reference_audio(&Source {
                path: path.to_owned(),
                inner: inner.map(str::to_owned),
            })
        };
        let clip: PathBuf = clip.components().collect();
        assert_eq!(audio(checkpoint, None), Some(clip));
        assert_eq!(audio(checkpoint, Some("")), None);
        assert_eq!(audio(&temp.path("other/checkpoint"), None), None);
    }

    #[test]
    fn explains_every_failure_of_the_program() {
        let check = |code: &str, message: &str| {
            let event = json!({"event": "error", "code": code, "message": message});
            let error = outcome(&format!("{event}\n"), "", "参考.mp3").unwrap_err();
            let problem = Problem::from_error(error);
            (problem.code, problem.detail)
        };
        let text = |code, detail: &str| (code, detail.to_owned());
        for (code, message, expected) in [
            (
                "bad_request",
                "protocol must be 1",
                text(ProblemCode::SpeakerFailed, "protocol must be 1"),
            ),
            (
                "model_missing",
                "C:/m/base.gguf",
                text(ProblemCode::ModelNotInstalled, "base.gguf"),
            ),
            (
                "model_invalid",
                "base.gguf: no speaker encoder",
                text(ProblemCode::IncompleteModel, "base.gguf"),
            ),
            (
                "audio_invalid",
                "the WAV file is damaged",
                text(ProblemCode::AudioUnreadable, "参考.mp3"),
            ),
            (
                "audio_too_short",
                "the audio lasts less than 0.1 seconds",
                text(ProblemCode::AudioTooShort, "参考.mp3"),
            ),
            (
                "library_missing",
                "engine library missing: ggml.dll",
                text(ProblemCode::EngineLibraryMissing, "ggml.dll"),
            ),
            (
                "library_mismatch",
                "engine library from another build: soxr.dll",
                text(ProblemCode::EngineLibraryMismatch, "soxr.dll"),
            ),
            (
                "internal",
                "bad allocation",
                text(ProblemCode::SpeakerFailed, "bad allocation"),
            ),
        ] {
            assert_eq!(check(code, message), expected, "{code}");
        }
        assert!(outcome("{\"event\":\"done\",\"dimension\":2048}\n", "", "").is_ok());
        let ended = Problem::from_error(outcome("", "last words", "").unwrap_err());
        assert_eq!(ended.code, ProblemCode::SpeakerFailed);
        assert_eq!(ended.detail, "last words");
    }
}
