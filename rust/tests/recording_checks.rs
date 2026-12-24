//! Checks of recordings with and without the models that recognize speech.
//! `examples/speech-check.rs` stands in for the program that runs them, and
//! empty files of the right size for the models.

mod common;

use common::block_on;
use serde_json::{json, Value};
use std::{
    path::{Path, PathBuf},
    time::Duration,
};
use tts_studio_core::api::{
    models::ModelPhase,
    problem::ProblemCode,
    quality::{cancel_check, check_recordings, delete_speech_model, speech_model, CheckReport},
};

struct Folder(PathBuf);

impl Drop for Folder {
    fn drop(&mut self) {
        let _ = std::fs::remove_dir_all(&self.0);
    }
}

impl Folder {
    fn write(&self, name: &str, bytes: impl AsRef<[u8]>) -> PathBuf {
        let path = self.0.join(name);
        std::fs::create_dir_all(path.parent().unwrap()).unwrap();
        std::fs::write(&path, bytes).unwrap();
        path
    }

    /// Half a second of a tone, long enough to be measured.
    fn recording(&self, name: &str, hertz: f64) -> String {
        let path = self.0.join(name);
        let spec = hound::WavSpec {
            channels: 1,
            sample_rate: 24000,
            bits_per_sample: 16,
            sample_format: hound::SampleFormat::Int,
        };
        let mut writer = hound::WavWriter::create(&path, spec).unwrap();
        for i in 0..36000 {
            let sound = (6000..30000).contains(&i);
            let wave = (f64::from(i) * hertz * std::f64::consts::TAU / 24000.0).sin();
            let value = if sound { wave * 8000.0 } else { 0.0 };
            writer.write_sample(value as i16).unwrap();
        }
        writer.finalize().unwrap();
        path.display().to_string()
    }

    /// A file with the header of a model and the size of the published one.
    fn model(&self, name: &str, family: &str, size: u64) -> PathBuf {
        let mut bytes = b"GGUF".to_vec();
        bytes.extend(3u32.to_le_bytes());
        bytes.extend(0u64.to_le_bytes());
        bytes.extend(1u64.to_le_bytes());
        for (i, text) in ["audiocpp.model_spec.family", family].iter().enumerate() {
            if i == 1 {
                bytes.extend(8u32.to_le_bytes());
            }
            bytes.extend((text.len() as u64).to_le_bytes());
            bytes.extend(text.as_bytes());
        }
        let path = self.write(&format!("models/{name}"), bytes);
        #[cfg(windows)]
        {
            // Takes no space beyond what is written.
            let _ = std::process::Command::new("fsutil")
                .args(["sparse", "setflag"])
                .arg(&path)
                .output();
        }
        let file = std::fs::OpenOptions::new().write(true).open(&path).unwrap();
        file.set_len(size).unwrap();
        path
    }

    fn behave(&self, script: Value) {
        self.write("bin/engines/speech-check.json", script.to_string());
    }
}

fn check(rows: &Value, speech: bool, device: &str) -> Result<Vec<Value>, ProblemCode> {
    report(rows, speech, device).map(|report| serde_json::from_str(&report.rows_json).unwrap())
}

fn report(rows: &Value, speech: bool, device: &str) -> Result<CheckReport, ProblemCode> {
    block_on(check_recordings(
        rows.to_string(),
        "{}".into(),
        speech,
        device.into(),
    ))
    .map_err(|problem| problem.code)
}

fn phase() -> ModelPhase {
    block_on(speech_model()).unwrap().phase
}

const RECOGNIZER: (&str, &str, u64) = ("qwen3-asr-1.7b-q8_0.gguf", "qwen3_asr", 2_473_017_600);
const ALIGNER: (&str, &str, u64) = (
    "qwen3-forced-aligner-0.6b-q8_0.gguf",
    "qwen3_forced_aligner",
    1_142_622_368,
);

#[test]
fn checks_what_the_installed_models_allow() {
    let root = std::env::temp_dir().join(format!("tts-studio-it-{:016x}", rand::random::<u64>()));
    let folder = Folder(root.clone());
    std::fs::create_dir_all(&root).unwrap();
    tts_studio_core::headless::set_studio_dir(root).unwrap();
    // How far below the target folder tests are built depends on Cargo.
    let name = format!("examples/speech-check{}", std::env::consts::EXE_SUFFIX);
    let tests = std::env::current_exe().unwrap();
    let program = tests
        .ancestors()
        .map(|folder| folder.join(&name))
        .find(|program| program.is_file())
        .expect("`cargo test` builds the examples unless told what to test");
    let installed = format!("bin/engines/speech-check{}", std::env::consts::EXE_SUFFIX);
    folder.write(&installed, std::fs::read(program).unwrap());
    let rows = json!([
        {"number": 1, "path": folder.recording("1.wav", 200.0), "text": "今天天气很好",
         "language": "zh", "role": "甲", "captions": ["今天", "天气很好"]},
        {"number": 2, "path": folder.recording("2.wav", 210.0), "text": "我们出去走走",
         "language": "zh", "role": "甲"},
    ]);

    // Without the models only the sound is checked.
    assert_eq!(phase(), ModelPhase::NotInstalled);
    assert_eq!(
        check(&rows, true, "auto").unwrap_err(),
        ProblemCode::ModelNotInstalled
    );
    let basic = check(&rows, false, "auto").unwrap();
    assert_eq!(basic[0]["checks"], json!(["sound"]));
    assert!(basic[0].get("heard").is_none() && basic[0].get("alignment").is_none());
    assert!((basic[0]["f0"].as_f64().unwrap() - 200.0).abs() < 2.0);

    // One file, or one of the wrong size, is no installation.
    let (name, family, size) = RECOGNIZER;
    folder.model(name, family, size);
    assert_eq!(phase(), ModelPhase::Paused);
    let (name, family, size) = ALIGNER;
    folder.model(name, family, size - 1);
    assert_eq!(phase(), ModelPhase::Damaged);
    assert_eq!(
        check(&rows, true, "auto").unwrap_err(),
        ProblemCode::IncompleteModel
    );
    folder.model(name, family, size);
    assert_eq!(phase(), ModelPhase::Installed);

    // What is heard, and what differs from the script.
    folder.behave(
        json!({"heard": {"我们出去走走": "我们出去"}, "fallback": "library_missing",
        "message": "CUDA library missing: ggml-cuda.dll"}),
    );
    let full = report(&rows, true, "auto").unwrap();
    assert_eq!(full.device.as_deref(), Some("cpu"));
    let fallback = full.fallback.unwrap();
    assert_eq!(fallback.code, ProblemCode::CudaLibraryMissing);
    assert_eq!(fallback.detail, "ggml-cuda.dll");
    let full: Vec<Value> = serde_json::from_str(&full.rows_json).unwrap();
    assert_eq!(full[0]["checks"], json!(["sound", "words", "captions"]));
    assert_eq!(full[1]["checks"], json!(["sound", "words"]));
    assert_eq!(full[0]["heard"], "今天天气很好");
    assert!(full[0].get("alignment").is_some());
    let kinds: Vec<_> = full[1]["findings"].as_array().unwrap().iter().collect();
    assert!(
        kinds.iter().any(|finding| finding["detail"].is_string()),
        "{kinds:?}"
    );

    // Failures name their cause.
    folder.behave(json!({"error": "out_of_memory"}));
    assert_eq!(
        check(&rows, true, "auto").unwrap_err(),
        ProblemCode::OutOfMemory
    );
    assert!(check(&rows, true, "cpu").is_ok());
    folder
        .behave(json!({"error": "library_missing", "message": "engine library missing: ggml.dll"}));
    assert_eq!(
        check(&rows, true, "cpu").unwrap_err(),
        ProblemCode::EngineLibraryMissing
    );
    folder.behave(json!({"exit": true}));
    assert_eq!(
        check(&rows, true, "auto").unwrap_err(),
        ProblemCode::EngineExited
    );
    let unreadable = json!([{"path": folder.write("bad.wav", "text"), "text": "好"}]);
    assert_eq!(
        check(&unreadable, true, "auto").unwrap_err(),
        ProblemCode::AudioUnreadable
    );

    // One check runs at a time, its models stay, and it can be ended.
    folder.behave(json!({"delay": 20_000}));
    std::thread::scope(|scope| {
        let first = scope.spawn(|| check(&rows, true, "auto"));
        std::thread::sleep(Duration::from_millis(1500));
        assert_eq!(
            check(&rows, false, "auto").unwrap_err(),
            ProblemCode::CheckRunning
        );
        let refused = block_on(delete_speech_model()).unwrap_err();
        assert_eq!(refused.code, ProblemCode::CheckRunning);
        assert_eq!(phase(), ModelPhase::Installed);
        cancel_check();
        assert_eq!(first.join().unwrap().unwrap_err(), ProblemCode::Cancelled);
    });

    // Files that look complete but cannot be loaded are not trusted again.
    folder.behave(json!({"error": "model_invalid"}));
    assert_eq!(
        check(&rows, true, "auto").unwrap_err(),
        ProblemCode::IncompleteModel
    );
    assert_eq!(phase(), ModelPhase::Damaged);

    block_on(delete_speech_model()).unwrap();
    assert_eq!(phase(), ModelPhase::NotInstalled);
    let left = |name: &str| Path::new(&folder.0).join("models").join(name).exists();
    assert!(!left(RECOGNIZER.0) && !left(ALIGNER.0));
    assert!(check(&rows, false, "auto").is_ok());

    std::fs::remove_file(folder.0.join(installed)).unwrap();
    for (name, family, size) in [RECOGNIZER, ALIGNER] {
        folder.model(name, family, size);
    }
    assert_eq!(
        check(&rows, true, "auto").unwrap_err(),
        ProblemCode::EngineMissing
    );
}
