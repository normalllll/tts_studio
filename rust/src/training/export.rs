//! Completes a training result Studio cannot read itself with the Python of
//! the training project: LoRA weights in a PyTorch file, or a Qwen3 LoRA
//! without its speaker embedding. Studio's own script runs there; the
//! project and its environment stay as they are.

use super::{
    archive::Workspace,
    open,
    recognize::{self, Found},
    scan, Source,
};
use crate::{
    api::{
        problem::{Problem, ProblemCode},
        training::{ExportNeed, TrainingItem},
    },
    bases,
    engine::process,
    files::{self, file_name},
    logs, settings,
};
use anyhow::{bail, ensure, Context, Result};
use serde_json::{json, Value};
use std::{
    fs,
    io::Write,
    path::{Path, PathBuf},
    process::Stdio,
    sync::Mutex,
};
use tokio::{
    io::{AsyncBufReadExt, AsyncReadExt, BufReader},
    process::Command,
};
use tokio_util::sync::CancellationToken;

const SCRIPT: &str = include_str!("export_lora.py");
const LOG: &str = "lora-export";
/// The first PyTorch that can read tensors without running code.
const TORCH: (u64, u64) = (1, 13);
const PYTHON: (u64, u64) = (3, 8);

/// Exported results wait here until they are imported or given up.
static EXPORTS: Mutex<Vec<Workspace>> = Mutex::new(Vec::new());

/// Deletes the exports.
pub fn clear() {
    EXPORTS.lock().unwrap().clear();
}

fn modules(need: ExportNeed) -> &'static [&'static str] {
    match need {
        ExportNeed::Adapter => &["torch", "safetensors"],
        ExportNeed::SpeakerEmbedding => &["torch", "safetensors", "librosa", "qwen_tts"],
    }
}

struct Script<'a> {
    python: &'a Path,
    space: &'a Path,
    log: Option<fs::File>,
}

impl Script<'_> {
    /// Runs a task and returns its result, or the problem it reports.
    async fn run(
        &mut self,
        task: &str,
        request: &Value,
        cancel: &CancellationToken,
    ) -> Result<Value> {
        let script = self.space.join("export_lora.py");
        fs::write(&script, SCRIPT)?;
        let input = self.space.join("request.json");
        fs::write(&input, request.to_string())?;
        let mut command = Command::new(self.python);
        // Isolated: no user packages, no variables of another Python, and no
        // compiled files left in the environment.
        command
            .args(["-I", "-B", "-X", "utf8"])
            .args([&script, Path::new(task), &input])
            .current_dir(self.space)
            .env("NUMBA_CACHE_DIR", self.space.join("cache"))
            .env("MPLCONFIGDIR", self.space.join("cache"))
            .env("HF_HOME", self.space.join("cache"))
            .env("HF_HUB_OFFLINE", "1")
            .env("TRANSFORMERS_OFFLINE", "1")
            .stdin(Stdio::null())
            .stdout(Stdio::piped())
            .stderr(Stdio::piped());
        let unusable = |detail: String| Problem::new(ProblemCode::PythonUnusable, detail);
        let mut child = process::spawn_hidden(command, LOG)
            .map_err(|error| unusable(format!("{}: {error}", self.python.display())))?;
        let mut output = child.stdout.take().context("no output")?;
        let mut lines = BufReader::new(child.stderr.take().context("no output")?);
        let work = async {
            let (mut text, mut last) = (Vec::new(), String::new());
            let log = &mut self.log;
            let errors = async {
                let mut line = Vec::new();
                while matches!(lines.read_until(b'\n', &mut line).await, Ok(count) if count > 0) {
                    let text = String::from_utf8_lossy(&line).trim_end().to_owned();
                    line.clear();
                    if let Some(log) = log {
                        let _ = writeln!(log, "{text}");
                    }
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
        let Some((text, last)) = result else {
            process::terminate(&mut child).await;
            bail!(Problem::new(ProblemCode::Cancelled, ""));
        };
        let status = child.wait().await?;
        let result: Option<Value> = text
            .lines()
            .rev()
            .find(|line| !line.trim().is_empty())
            .and_then(|line| serde_json::from_str(line).ok());
        let Some(result) = result.filter(|_| status.success()) else {
            if task == "check" {
                bail!(unusable(if last.is_empty() {
                    status.to_string()
                } else {
                    last
                }));
            }
            bail!(Problem::new(ProblemCode::ExportFailed, last));
        };
        let detail = result["detail"].as_str().unwrap_or_default();
        let code = match result["problem"].as_str() {
            None => return Ok(result),
            Some("unsafe") => ProblemCode::UnsafePytorchFile,
            Some("damaged") => ProblemCode::DamagedFile,
            Some("not_lora") => ProblemCode::UnknownLora,
            Some("modules") => ProblemCode::ModulesMissing,
            Some("base") => ProblemCode::BaseFolderUnusable,
            Some("audio") => ProblemCode::AudioUnusable,
            Some(_) => ProblemCode::ExportFailed,
        };
        bail!(Problem::new(code, detail))
    }
}

/// The leading numbers of a version such as `2.7.1+cu128`.
fn version(text: &str) -> (u64, u64) {
    let mut parts = text
        .split(|c: char| !c.is_ascii_digit())
        .map(|part| part.parse().unwrap_or(0));
    (parts.next().unwrap_or(0), parts.next().unwrap_or(0))
}

/// Checks that an interpreter can do an export and describes it.
pub async fn check(python: &Path, need: ExportNeed, cancel: &CancellationToken) -> Result<String> {
    ensure!(
        python.is_file(),
        Problem::new(ProblemCode::NotFound, python.display().to_string())
    );
    let space = Workspace::new()?;
    let mut script = Script {
        python,
        space: space.path(),
        log: None,
    };
    let report = script
        .run("check", &json!({ "modules": modules(need) }), cancel)
        .await?;
    describe(&report, need)
}

fn describe(report: &Value, need: ExportNeed) -> Result<String> {
    let part = |index: usize| report["python"][index].as_u64().unwrap_or(0);
    let python = format!("Python {}.{}.{}", part(0), part(1), part(2));
    ensure!(
        (part(0), part(1)) >= PYTHON,
        Problem::new(ProblemCode::PythonTooOld, python)
    );
    let found = &report["modules"];
    let missing: Vec<_> = modules(need)
        .iter()
        .filter(|name| !found[**name].is_string())
        .copied()
        .collect();
    ensure!(
        missing.is_empty(),
        Problem::new(ProblemCode::ModulesMissing, missing.join(", "))
    );
    let torch = found["torch"].as_str().unwrap_or_default();
    ensure!(
        torch == "?" || version(torch) >= TORCH,
        Problem::new(ProblemCode::PythonTooOld, format!("PyTorch {torch}"))
    );
    Ok(format!("{python}, PyTorch {torch}"))
}

/// What the training project offers for computing a speaker embedding.
#[derive(Debug, Default, PartialEq)]
pub struct Materials {
    pub base: Option<PathBuf>,
    pub audio: Option<PathBuf>,
}

pub fn materials(source: &Source) -> Result<Materials> {
    let (found, _space) = open(source, &CancellationToken::new())?;
    if source.inner.is_some() {
        return Ok(Materials::default());
    }
    let settings = files::read_json(&found.path.join("adapter_config.json")).unwrap_or_default();
    let base = settings["base_model_name_or_path"]
        .as_str()
        .map(PathBuf::from)
        .filter(|path| path.is_absolute() && check_base_folder(path, &found).is_ok());
    Ok(Materials {
        base,
        audio: reference_audio(&found.path),
    })
}

/// The clip a run took its speaker embedding from: every line of the training
/// list names it. The list lies beside the checkpoints or their folder.
fn reference_audio(checkpoint: &Path) -> Option<PathBuf> {
    use std::io::BufRead;
    for folder in checkpoint.ancestors().skip(1).take(3) {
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
                return Some(audio);
            }
        }
    }
    None
}

/// The folder has to hold the original weights of the model the LoRA was
/// trained on.
fn check_base_folder(folder: &Path, found: &Found) -> Result<()> {
    let unusable = || {
        Problem::new(
            ProblemCode::BaseFolderUnusable,
            folder.display().to_string(),
        )
    };
    let config = files::read_json(&folder.join("config.json")).map_err(|_| unusable())?;
    let has_weights = fs::read_dir(folder)?
        .flatten()
        .any(|entry| file_name(&entry.path()).ends_with(".safetensors"));
    ensure!(
        config["model_type"] == "qwen3_tts" && config["tts_model_type"] == "base" && has_weights,
        unusable()
    );
    if let (bases::Reading::Base(actual), Some(wanted)) = (bases::qwen3(&config), found.base) {
        ensure!(
            actual == wanted,
            Problem::new(ProblemCode::BaseMismatch, wanted.name)
        );
    }
    Ok(())
}

/// Completes a result in a temporary folder and reports what is there now.
pub async fn run(
    source: &Source,
    python: &Path,
    materials: &Materials,
    library: &Path,
    cancel: &CancellationToken,
) -> Result<TrainingItem> {
    let (found, _unpacked) = {
        let (source, cancel) = (source.clone(), cancel.clone());
        tokio::task::spawn_blocking(move || open(&source, &cancel)).await??
    };
    let need = found.need.context("nothing to export")?;
    if need == ExportNeed::SpeakerEmbedding {
        let base = materials.base.as_deref().unwrap_or(Path::new(""));
        check_base_folder(base, &found)?;
        let audio = materials.audio.as_deref().unwrap_or(Path::new(""));
        ensure!(
            audio.is_file(),
            Problem::new(ProblemCode::AudioUnusable, audio.display().to_string())
        );
    }
    check(python, need, cancel).await?;

    let space = Workspace::new()?;
    // The folder keeps its name, which tells the stage of the training.
    let name = match &source.inner {
        Some(inner) if !inner.is_empty() => file_name(Path::new(inner)),
        _ => file_name(&source.path),
    };
    let folder = space.path().join("result").join(name);
    fs::create_dir_all(&folder)?;
    for name in [
        recognize::ADAPTER,
        "adapter_config.json",
        "config.json",
        "inference.json",
        "voice.json",
        "speaker_embedding.safetensors",
    ]
    .into_iter()
    .chain(recognize::PYTORCH_ADAPTERS)
    {
        let from = found.path.join(name);
        if from.is_file() {
            fs::copy(&from, folder.join(name))
                .with_context(|| format!("cannot copy {}", from.display()))?;
        }
    }

    let (path, log) = log_file()?;
    let mut script = Script {
        python,
        space: space.path(),
        log: Some(log),
    };
    logs::info(
        LOG,
        format!("using {}; log: {}", python.display(), path.display()),
    );
    // A result can lack the speaker embedding and have PyTorch weights too.
    if recognize::PYTORCH_ADAPTERS.contains(&file_name(&found.weights).as_str()) {
        let request = json!({
            "source": folder.join(file_name(&found.weights)),
            "output": folder.join(recognize::ADAPTER),
        });
        script.run("adapter", &request, cancel).await?;
    }
    if need == ExportNeed::SpeakerEmbedding {
        let request = json!({
            "base": materials.base,
            "audio": materials.audio,
            "output": folder.join("speaker_embedding.safetensors"),
        });
        script.run("speaker", &request, cancel).await?;
    }

    let library = library.to_owned();
    let token = cancel.clone();
    let result = tokio::task::spawn_blocking(move || scan(&folder, &library, &token)).await??;
    let item = result
        .items
        .into_iter()
        .next()
        .ok_or_else(|| Problem::new(ProblemCode::ExportFailed, ""))?;
    if let Some(problem) = &item.problem {
        return Err(problem.clone().into());
    }
    EXPORTS.lock().unwrap().push(space);
    Ok(item)
}

fn log_file() -> Result<(PathBuf, fs::File)> {
    let folder = settings::studio_dir().join("user").join("logs");
    fs::create_dir_all(&folder).with_context(|| format!("cannot write {}", folder.display()))?;
    let time = std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)?
        .as_secs();
    let path = folder.join(format!("lora-export-{time}.log"));
    let file = fs::File::create(&path)?;
    Ok((path, file))
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::files::testing::Temp;

    fn code(result: Result<String>) -> ProblemCode {
        Problem::from_error(result.unwrap_err()).code
    }

    #[test]
    fn judges_an_interpreter_by_its_modules() {
        let need = ExportNeed::Adapter;
        let report = |python: Value, modules: Value| {
            describe(&json!({"python": python, "modules": modules}), need)
        };
        let modules = json!({"torch": "2.7.1+cu128", "safetensors": "0.5"});
        assert_eq!(
            report(json!([3, 11, 9]), modules.clone()).unwrap(),
            "Python 3.11.9, PyTorch 2.7.1+cu128"
        );
        assert_eq!(
            code(report(json!([3, 7, 1]), modules)),
            ProblemCode::PythonTooOld
        );
        assert_eq!(
            code(report(
                json!([3, 11, 9]),
                json!({"torch": "1.12.1", "safetensors": "0.5"})
            )),
            ProblemCode::PythonTooOld
        );
        let error = report(
            json!([3, 11, 9]),
            json!({"torch": "2.1", "safetensors": null}),
        );
        let problem = Problem::from_error(error.unwrap_err());
        assert_eq!(problem.code, ProblemCode::ModulesMissing);
        assert_eq!(problem.detail, "safetensors");
    }

    #[tokio::test]
    async fn explains_an_interpreter_that_does_not_run() {
        let temp = Temp::new();
        let cancel = CancellationToken::new();
        let missing = check(&temp.path("python.exe"), ExportNeed::Adapter, &cancel).await;
        assert_eq!(code(missing), ProblemCode::NotFound);
        let broken = temp.write("python.exe", "not a program");
        let result = check(&broken, ExportNeed::Adapter, &cancel).await;
        assert_eq!(code(result), ProblemCode::PythonUnusable);
    }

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
        let checkpoint = temp.path("run/checkpoints/checkpoint-epoch-1");
        fs::create_dir_all(&checkpoint).unwrap();
        let found = reference_audio(&checkpoint).unwrap();
        assert_eq!(
            fs::canonicalize(found).unwrap(),
            fs::canonicalize(clip).unwrap()
        );
        assert_eq!(reference_audio(&temp.path("other/checkpoint")), None);
    }
}
