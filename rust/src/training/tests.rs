use super::*;
use crate::{
    api::training::{BaseEvidence, TrainingItem, TrainingScan, TrainingStage, TrainingState},
    files::{
        testing::{safetensors, tensor, Temp},
        Safetensors,
    },
};
use serde_json::Value;
use std::fs;

const V5: &str = "sbintuitions/modernbert-ja-310m";

/// Tensors of an Irodori LoRA; `extra` names a part only some versions have.
fn irodori(width: u64, extra: &str, seed: u64) -> Vec<u8> {
    let mut header = json!({
        "__metadata__": {"seed": seed.to_string()},
        "base_model.model.blocks.0.attention.wq.lora_A.weight": tensor(&[16, width]),
        "base_model.model.blocks.11.attention.wk_text.lora_A.weight": tensor(&[16, 512]),
    });
    if !extra.is_empty() {
        header[format!("base_model.model.blocks.0.attention.{extra}.lora_A.weight")] =
            tensor(&[16, 512]);
    }
    safetensors(header)
}

/// A checkpoint folder of the Irodori-TTS trainer.
fn irodori_checkpoint(temp: &Temp, folder: &str, weights: &[u8], model: Option<Value>) {
    temp.write(&format!("{folder}/{}", recognize::ADAPTER), weights);
    temp.write(
        &format!("{folder}/adapter_config.json"),
        r#"{"peft_type":"LORA","r":16,"lora_alpha":32}"#,
    );
    if let Some(model) = model {
        temp.write(
            &format!("{folder}/config.json"),
            json!({ "model": model }).to_string(),
        );
    }
}

fn v5_model() -> Value {
    json!({"model_dim": 1280, "num_layers": 12, "prefix_dim": 768, "text_tokenizer_repo": V5})
}

fn v4_model() -> Value {
    json!({"model_dim": 1280, "num_layers": 12, "text_tokenizer_repo": V5})
}

/// A checkpoint of the Qwen3-TTS LoRA trainer.
fn qwen3_checkpoint(temp: &Temp, folder: &str, width: u64) {
    let tensor_name = "base_model.model.talker.model.layers.0.self_attn.q_proj.lora_A.weight";
    temp.write(
        &format!("{folder}/{}", recognize::ADAPTER),
        safetensors(json!({"__metadata__": {"at": folder}, tensor_name: tensor(&[16, width])})),
    );
    temp.write(
        &format!("{folder}/adapter_config.json"),
        r#"{"peft_type":"LORA","r":16,"lora_alpha":32}"#,
    );
    temp.write(
        &format!("{folder}/config.json"),
        json!({
            "model_type": "qwen3_tts", "tts_model_size": "1b7", "tts_model_type": "custom_voice",
            "talker_config": {
                "hidden_size": 2048, "vocab_size": 3072,
                "spk_id": {"sherry": 3000, "other": 3001}, "spk_is_dialect": {"other": "x"},
            },
        })
        .to_string(),
    );
    temp.write(
        &format!("{folder}/inference.json"),
        r#"{"speaker":"Sherry","language":"Japanese","lora_scale":0.8}"#,
    );
    let mut header = json!({"target_speaker_embedding": tensor(&[2048])});
    header["target_speaker_embedding"]["dtype"] = json!("BF16");
    temp.write(
        &format!("{folder}/speaker_embedding.safetensors"),
        safetensors(header),
    );
}

fn run(temp: &Temp, folder: &str) -> TrainingScan {
    scan(
        &temp.path(folder),
        &temp.path("library"),
        &CancellationToken::new(),
    )
    .unwrap()
}

fn only(temp: &Temp, folder: &str) -> TrainingItem {
    let mut items = run(temp, folder).items;
    assert_eq!(items.len(), 1, "{items:#?}");
    items.remove(0)
}

fn at(temp: &Temp, path: &str) -> Source {
    Source {
        path: temp.path(path),
        inner: None,
    }
}

fn code<T: std::fmt::Debug>(result: Result<T>) -> ProblemCode {
    Problem::from_error(result.unwrap_err()).code
}

fn reason(item: &TrainingItem) -> ProblemCode {
    item.problem.as_ref().expect("a problem").code
}

#[test]
fn imports_a_qwen3_checkpoint_as_the_export_script_did() {
    let temp = Temp::new();
    let folder = "runs/sherry/checkpoints/checkpoint-epoch-2";
    qwen3_checkpoint(&temp, folder, 2048);
    let item = only(&temp, "runs");
    assert_eq!(item.kind, "qwen3_voice");
    assert_eq!(item.name, "sherry");
    assert_eq!((item.stage, item.number), (TrainingStage::Epoch, Some(2)));
    assert_eq!(item.base_model.as_deref(), Some("qwen3-tts-12hz-1.7b-base"));
    assert_eq!(item.evidence, BaseEvidence::Config);
    assert_eq!(item.state, TrainingState::Ready);
    assert_eq!(item.lora_scale, Some(0.8));

    let library = temp.path("library");
    let base = "qwen3-tts-12hz-1.7b-base";
    let asset = import(
        &library,
        &at(&temp, folder),
        " Sherry ",
        base,
        None,
        &CancellationToken::new(),
    )
    .unwrap();
    let manifest = &asset.manifest;
    assert_eq!(manifest.name, "Sherry");
    assert_eq!(manifest.language.as_deref(), Some("ja"));
    assert_eq!(manifest.model.as_deref(), Some(base));
    assert_eq!(manifest.defaults["lora_scale"], json!(0.8));
    assert_eq!(manifest.source["speaker"], json!("sherry"));
    let config = crate::files::read_json(&asset.directory.join("tts_config.json")).unwrap();
    assert_eq!(config["tts_model_type"], "custom_voice");
    assert_eq!(config["talker_config"]["spk_id"], json!({"sherry": 3000}));
    assert_eq!(
        config["talker_config"]["spk_is_dialect"],
        json!({"sherry": false})
    );
    let embedding =
        crate::files::Safetensors::open(&asset.directory.join("speaker_embedding.safetensors"))
            .unwrap();
    assert_eq!(embedding.shape("speaker_embedding"), Some(vec![2048]));

    // The library recognizes the same weights, whatever their name.
    assert_eq!(only(&temp, "runs").state, TrainingState::Imported);
    let louder = import(
        &library,
        &at(&temp, folder),
        "b",
        base,
        Some(1.2),
        &CancellationToken::new(),
    )
    .unwrap();
    assert_eq!(louder.manifest.defaults["lora_scale"], json!(1.2));
    let result = import(
        &library,
        &at(&temp, folder),
        "b",
        base,
        Some(1.6),
        &CancellationToken::new(),
    );
    assert_eq!(code(result), ProblemCode::InvalidScale);
}

#[test]
fn explains_what_a_qwen3_checkpoint_lacks() {
    let temp = Temp::new();
    let base = "qwen3-tts-12hz-1.7b-base";
    let case = |name: &str, change: &dyn Fn(&str), expected: ProblemCode| {
        let folder = format!("{name}/checkpoint-epoch-1");
        qwen3_checkpoint(&temp, &folder, 2048);
        change(&folder);
        let item = only(&temp, name);
        assert_eq!(reason(&item), expected, "{name}");
        let result = import(
            &temp.path("library"),
            &at(&temp, &folder),
            "x",
            base,
            None,
            &CancellationToken::new(),
        );
        assert_eq!(code(result), expected, "{name}");
    };
    let remove = |file: &'static str| {
        let temp = &temp;
        move |folder: &str| fs::remove_file(temp.path(folder).join(file)).unwrap()
    };
    case(
        "no-speaker",
        &remove("speaker_embedding.safetensors"),
        ProblemCode::MissingSpeakerEmbedding,
    );
    case(
        "no-config",
        &remove("config.json"),
        ProblemCode::MissingFile,
    );
    case(
        "no-settings",
        &remove("adapter_config.json"),
        ProblemCode::MissingFile,
    );
    case(
        "small",
        &|folder| qwen3_checkpoint(&temp, folder, 1024),
        ProblemCode::BaseMismatch,
    );
    case(
        "cut",
        &|folder| {
            let path = temp.path(folder).join(recognize::ADAPTER);
            let bytes = fs::read(&path).unwrap();
            fs::write(&path, &bytes[..bytes.len() - 4]).unwrap();
        },
        ProblemCode::DamagedFile,
    );
    case(
        "embedding",
        &|folder| {
            let wrong = safetensors(json!({"target_speaker_embedding": tensor(&[1024])}));
            temp.write(&format!("{folder}/speaker_embedding.safetensors"), wrong);
        },
        ProblemCode::StructureMismatch,
    );
    case(
        "speakers",
        &|folder| {
            temp.write(
                &format!("{folder}/inference.json"),
                r#"{"speaker":"nobody"}"#,
            );
        },
        ProblemCode::InvalidConfig,
    );
    assert!(!temp.path("library").exists());

    let item = only(&temp, "no-speaker");
    assert_eq!(item.state, TrainingState::NeedsExport);
}

#[test]
fn a_complete_model_is_not_a_lora() {
    let temp = Temp::new();
    let model = |folder: &str, kind: &str, speakers: Value| {
        temp.write(&format!("{folder}/model.safetensors"), "weights");
        temp.write(
            &format!("{folder}/config.json"),
            json!({"model_type": "qwen3_tts", "tts_model_type": kind, "tts_model_size": "1b7",
                   "talker_config": {"spk_id": speakers}})
            .to_string(),
        );
    };
    model(
        "tuned/checkpoint-epoch-3",
        "custom_voice",
        json!({"me": 3000}),
    );
    model("base", "base", json!({}));
    model("published", "custom_voice", json!({"a": 1, "b": 2}));
    assert_eq!(reason(&only(&temp, "tuned")), ProblemCode::FullModel);
    assert_eq!(run(&temp, ".").items.len(), 1);
    let result = scan(
        &temp.path("base"),
        &temp.path("library"),
        &CancellationToken::new(),
    );
    assert_eq!(code(result), ProblemCode::BaseModelFolder);
}

#[test]
fn groups_a_desktop_project_and_prefers_the_saved_voice() {
    let temp = Temp::new();
    let run_folder = "data/projects/P1/runs/R1";
    temp.write("data/projects/P1/project.json", r#"{"name":"シェリー"}"#);
    temp.write(
        &format!("{run_folder}/run.json"),
        r#"{"id":"run-1","name":"second try"}"#,
    );
    for (name, seed) in [("0000500", 1), ("0001000", 2), ("final", 3)] {
        let folder = format!("{run_folder}/checkpoints/checkpoint_{name}");
        let weights = irodori(1280, "wk_voice", seed);
        irodori_checkpoint(&temp, &folder, &weights, Some(v5_model()));
        // The trainer state may be deleted to save space.
        let files = json!({"trainer_state.pt": 5, "adapter_model.safetensors": weights.len()});
        temp.write(
            &format!("{folder}/complete.json"),
            json!({"files": files, "step": 1650}).to_string(),
        );
    }
    let items = run(&temp, "data").items;
    let stages: Vec<_> = items.iter().map(|item| item.stage).collect();
    assert_eq!(
        stages,
        [
            TrainingStage::Final,
            TrainingStage::Step,
            TrainingStage::Step
        ]
    );
    assert!(items
        .iter()
        .all(|item| item.name == "シェリー · second try"));
    assert!(items[0].recommended && !items[1].recommended && !items[2].recommended);
    assert_eq!(items[0].base_model.as_deref(), Some("irodori-v5-small"));

    irodori_checkpoint(&temp, "data/voices/v", &irodori(1280, "wk_voice", 2), None);
    temp.write(
        "data/voices/v/voice.json",
        json!({"name": "シェリー（元気）", "step": 1000, "source_run_id": "run-1",
               "base": {"architecture": v5_model()}})
        .to_string(),
    );
    let items = run(&temp, "data").items;
    assert_eq!(items.len(), 4);
    assert_eq!(items[0].name, "シェリー（元気）");
    assert_eq!(items[0].evidence, BaseEvidence::Record);
    assert!(items.iter().all(|item| item.group == items[0].group));
    let recommended: Vec<_> = items.iter().map(|item| item.recommended).collect();
    assert_eq!(recommended, [true, false, false, false]);
}

#[test]
fn asks_for_the_base_model_when_the_files_do_not_tell() {
    let temp = Temp::new();
    let folder = "outputs/my voice/checkpoint_0000300";
    irodori_checkpoint(&temp, folder, &irodori(1280, "wk_caption", 1), None);
    let item = only(&temp, "outputs");
    assert_eq!(item.name, "my voice");
    assert_eq!(item.state, TrainingState::NeedsBase);
    assert_eq!(item.evidence, BaseEvidence::None);

    let source = at(&temp, folder);
    check_base(&source, "irodori-v4.1-small").unwrap();
    for wrong in ["irodori-v5-small", "irodori-v4-large", "index-tts-2.5"] {
        assert_eq!(
            code(check_base(&source, wrong)),
            ProblemCode::StructureMismatch,
            "{wrong}"
        );
    }
    let library = temp.path("library");
    let asset = import(
        &library,
        &source,
        "v",
        "irodori-v4.1-small",
        None,
        &CancellationToken::new(),
    )
    .unwrap();
    assert_eq!(asset.manifest.model.as_deref(), Some("irodori-v4.1-small"));
    assert_eq!(asset.manifest.source["lora_alpha"], json!(32));
}

#[test]
fn finds_the_base_model_in_tensors_and_configurations() {
    let temp = Temp::new();
    let read = |name: &str, weights: &[u8], model: Option<Value>| {
        let folder = format!("{name}/checkpoint_final");
        irodori_checkpoint(&temp, &folder, weights, model);
        only(&temp, name)
    };
    let v5 = read("a", &irodori(1280, "wv_style", 1), None);
    assert_eq!(v5.base_model.as_deref(), Some("irodori-v5-small"));
    assert_eq!(v5.evidence, BaseEvidence::Tensors);
    let large = read("b", &irodori(2048, "", 1), None);
    assert_eq!(large.base_model.as_deref(), Some("irodori-v4-large"));
    let small = read("c", &irodori(1280, "", 1), Some(v4_model()));
    assert_eq!(small.base_model.as_deref(), Some("irodori-v4.1-small"));
    assert_eq!(small.evidence, BaseEvidence::Config);
    // The configuration rules out what the tensors alone would allow.
    let source = at(&temp, "c/checkpoint_final");
    assert_eq!(
        code(check_base(&source, "irodori-v5-small")),
        ProblemCode::BaseMismatch
    );
    // Neither is trusted when they contradict each other.
    let contradiction = read("d", &irodori(1280, "wk_voice", 1), Some(v4_model()));
    assert_eq!(
        contradiction.base_model.as_deref(),
        Some("irodori-v5-small")
    );
    let old = json!({"model_dim": 1280, "num_layers": 12, "text_tokenizer_repo": "llm-jp/x"});
    let old = read("e", &irodori(1280, "", 1), Some(old));
    assert_eq!(reason(&old), ProblemCode::UnsupportedVersion);
}

#[test]
fn notices_checkpoints_that_were_not_written_completely() {
    let temp = Temp::new();
    let folder = "out/checkpoint_0000100";
    let weights = irodori(1280, "wk_voice", 1);
    irodori_checkpoint(&temp, folder, &weights, Some(v5_model()));
    temp.write(
        &format!("{folder}/complete.json"),
        json!({"files": {"adapter_model.safetensors": weights.len() + 1}, "step": 100}).to_string(),
    );
    assert_eq!(
        reason(&only(&temp, "out")),
        ProblemCode::IncompleteCheckpoint
    );
}

#[test]
fn reads_single_file_results() {
    let temp = Temp::new();
    temp.write(
        "irodori/config.json",
        json!({ "model": v5_model() }).to_string(),
    );
    temp.write(
        "irodori/checkpoint_0000200.speaker.safetensors",
        safetensors(json!({"speaker_embedding": tensor(&[16, 768])})),
    );
    let embedding = only(&temp, "irodori");
    assert_eq!(embedding.kind, "speaker_embedding");
    assert_eq!(embedding.name, "irodori");
    assert_eq!(embedding.number, Some(200));
    assert_eq!(embedding.base_model.as_deref(), Some("irodori-v5-small"));
    assert_eq!(embedding.lora_scale, None);

    temp.write(
        "index/cond/full/ckpt/320.safetensors",
        safetensors(
            json!({"__metadata__": {"base_gpt_sha256": "abc"}, "cond": tensor(&[3, 1280])}),
        ),
    );
    temp.write(
        "index/cfm/r16/ckpt/1500.safetensors",
        safetensors(json!({
            "__metadata__": {"r": "16", "alpha": "32.0", "meta": "{\"step\":1500}"},
            "estimator.transformer.layers.0.attention.wo.lora_A": tensor(&[16, 512]),
        })),
    );
    let items = run(&temp, "index").items;
    let kinds: Vec<_> = items.iter().map(|item| item.kind.as_str()).collect();
    assert_eq!(kinds, ["gpt_condition", "s2mel_lora"]);
    assert_eq!(items[1].name, "r16");
    assert_eq!(items[1].number, Some(1500));
    let library = temp.path("library");
    let source = at(&temp, "index/cfm/r16/ckpt/1500.safetensors");
    let asset = import(
        &library,
        &source,
        "声学",
        "index-tts-2.5",
        None,
        &CancellationToken::new(),
    )
    .unwrap();
    assert_eq!(asset.manifest.source["alpha"], json!(32.0));
    assert_eq!(asset.manifest.files["adapter"], "s2mel_lora.safetensors");
    let source = at(&temp, "index/cond/full/ckpt/320.safetensors");
    let asset = import(
        &library,
        &source,
        "语气",
        "index-tts-2.5",
        None,
        &CancellationToken::new(),
    )
    .unwrap();
    assert_eq!(asset.manifest.source["base_gpt_sha256"], json!("abc"));
}

#[test]
fn names_the_folder_that_cannot_be_opened() {
    let temp = Temp::new();
    let gone = temp.path("gone");
    let error = scan(&gone, &temp.path("library"), &CancellationToken::new()).unwrap_err();
    let problem = Problem::from_error(error);
    assert_eq!(problem.code, ProblemCode::NotFound);
    assert_eq!(problem.detail, gone.display().to_string());
}

#[test]
fn skips_environments_and_names_what_it_cannot_use() {
    let temp = Temp::new();
    let lora = safetensors(json!({"unet.down.lora_down.weight": tensor(&[4, 4])}));
    temp.write("p/style.safetensors", &lora);
    temp.write(
        "p/dataset/latent.safetensors",
        safetensors(json!({"x": tensor(&[4])})),
    );
    for hidden in [".git", "node_modules", ".cache", "venv"] {
        temp.write(&format!("p/{hidden}/a.safetensors"), &lora);
    }
    temp.write("p/.venv/pyvenv.cfg", "");
    temp.write("p/.venv/Scripts/python.exe", "");
    temp.write("p/.venv/Lib/site-packages/a.safetensors", &lora);
    temp.write("p/python/python.exe", "");
    temp.write("p/python/Lib/site-packages/a.safetensors", &lora);
    let found = run(&temp, "p");
    assert_eq!(found.items.len(), 1, "{:?}", found.items);
    assert_eq!(reason(&found.items[0]), ProblemCode::UnknownLora);
    assert_eq!(found.pythons.len(), 2, "{:?}", found.pythons);

    fs::create_dir_all(temp.path("empty")).unwrap();
    assert!(run(&temp, "empty").items.is_empty());
    let cancel = CancellationToken::new();
    cancel.cancel();
    let result = scan(&temp.path("p"), &temp.path("library"), &cancel);
    assert_eq!(code(result), ProblemCode::Cancelled);
    let gone = scan(
        &temp.path("gone"),
        &temp.path("library"),
        &CancellationToken::new(),
    );
    assert_eq!(code(gone), ProblemCode::NotFound);
}

/// A LoRA PyTorch wrote; its names belong to no known model.
const PLAIN: &[u8] = include_bytes!("pytorch/fixtures/plain.bin");

/// The LoRA of `irodori`, or of a Qwen3 checkpoint, as a PyTorch file.
fn pytorch(tensors: &[(&str, [u32; 2])]) -> Vec<u8> {
    pytorch::tests::lora_file(tensors)
}

fn irodori_pytorch() -> Vec<u8> {
    pytorch(&[
        (
            "base_model.model.blocks.0.attention.wq.lora_A.weight",
            [16, 1280],
        ),
        (
            "base_model.model.blocks.11.attention.wk_voice.lora_A.weight",
            [16, 512],
        ),
    ])
}

/// Replaces the weights of a checkpoint by a PyTorch file.
fn as_pytorch(temp: &Temp, folder: &str, name: &str, bytes: &[u8]) {
    let _ = fs::remove_file(temp.path(folder).join(recognize::ADAPTER));
    temp.write(&format!("{folder}/{name}"), bytes);
}

#[test]
fn imports_pytorch_weights_like_safetensors() {
    let temp = Temp::new();
    let library = temp.path("library");
    for name in recognize::PYTORCH_ADAPTERS {
        let folder = format!("{}/tone/checkpoint_final", name.replace('.', "-"));
        // Nothing but the tensors tells the base model.
        irodori_checkpoint(&temp, &folder, b"", None);
        as_pytorch(&temp, &folder, name, &irodori_pytorch());
        let root = folder.split('/').next().unwrap();
        let item = only(&temp, root);
        assert_eq!(item.state, TrainingState::Ready, "{:?}", item.problem);
        assert_eq!(item.evidence, BaseEvidence::Tensors);
        assert_eq!(item.base_model.as_deref(), Some("irodori-v5-small"));
        assert_eq!(item.name, "tone");
        // The file itself may be chosen too.
        assert_eq!(only(&temp, &format!("{folder}/{name}")).state, item.state);

        let going = CancellationToken::new();
        let source = at(&temp, &folder);
        let asset = import(&library, &source, "音色", "irodori-v5-small", None, &going).unwrap();
        let weights = Safetensors::open(&asset.directory.join(recognize::ADAPTER)).unwrap();
        assert_eq!(
            weights.shapes(),
            pytorch::shapes(&temp.path(&folder).join(name)).unwrap()
        );
        assert!(!asset.directory.join(name).exists());
        assert_eq!(only(&temp, root).state, TrainingState::Imported);
        fs::remove_dir_all(&library).unwrap();
    }
}

#[test]
fn a_cancelled_or_failed_conversion_leaves_no_asset() {
    let temp = Temp::new();
    let folder = "out/tone/checkpoint_final";
    irodori_checkpoint(&temp, folder, b"", Some(v5_model()));
    let mut bytes = irodori_pytorch();
    as_pytorch(&temp, folder, "adapter_model.bin", &bytes);
    let library = temp.path("library");
    let cancel = CancellationToken::new();
    cancel.cancel();
    let run = |cancel| {
        import(
            &library,
            &at(&temp, folder),
            "a",
            "irodori-v5-small",
            None,
            cancel,
        )
    };
    assert_eq!(code(run(&cancel)), ProblemCode::Cancelled);
    // Damage in the tensor data shows only while converting.
    let data = 3f32.to_le_bytes();
    let position = bytes.windows(4).position(|bytes| bytes == data).unwrap();
    bytes[position] ^= 1;
    as_pytorch(&temp, folder, "adapter_model.bin", &bytes);
    assert_eq!(only(&temp, "out").state, TrainingState::Ready);
    assert_eq!(
        code(run(&CancellationToken::new())),
        ProblemCode::DamagedFile
    );
    let left = fs::read_dir(&library).map_or(0, |entries| entries.count());
    assert_eq!(left, 0);
}

#[test]
fn explains_pytorch_files_it_cannot_import() {
    let temp = Temp::new();
    let folder = "out/tone";
    irodori_checkpoint(&temp, folder, b"", Some(v5_model()));
    let lora = irodori_pytorch();
    let cases: [(&[u8], ProblemCode); 7] = [
        (&lora[..lora.len() - 9], ProblemCode::DamagedFile),
        (b"", ProblemCode::DamagedFile),
        (b"not a PyTorch file", ProblemCode::UnsupportedPytorchFile),
        (&pytorch::tests::file(b"}."), ProblemCode::NotALora),
        (
            &pytorch::tests::file(b"}X\x09\0\0\0optimizer}s."),
            ProblemCode::TrainingStateFile,
        ),
        (
            &pytorch::tests::file(b"cnt\nsystem\n."),
            ProblemCode::UnsafePytorchFile,
        ),
        (PLAIN, ProblemCode::UnknownLora),
    ];
    for (bytes, expected) in cases {
        as_pytorch(&temp, folder, "adapter_model.bin", bytes);
        let item = only(&temp, "out");
        assert_eq!(item.state, TrainingState::Unusable);
        assert_eq!(reason(&item), expected);
        // The same reason for the file under a name of its own.
        temp.write("loose/模型.PT", bytes);
        assert_eq!(reason(&only(&temp, "loose/模型.PT")), expected);
    }
    // A LoRA without its settings.
    temp.write("loose/模型.PT", &lora);
    let item = only(&temp, "loose/模型.PT");
    assert_eq!(reason(&item), ProblemCode::MissingFile);
    assert_eq!(item.problem.unwrap().detail, "adapter_config.json");
}

#[test]
fn loose_pytorch_files_of_a_folder_are_named_only_when_nothing_else_is_there() {
    let temp = Temp::new();
    temp.write(
        "p/state.pth",
        pytorch::tests::file(b"}X\x09\0\0\0optimizer}s."),
    );
    temp.write("p/vocoder.pt", pytorch::tests::file(b"}."));
    assert_eq!(reason(&only(&temp, "p")), ProblemCode::TrainingStateFile);
    irodori_checkpoint(&temp, "p/tone", &irodori(1280, "wk_voice", 3), None);
    assert_eq!(only(&temp, "p").state, TrainingState::Ready);
}

#[test]
fn only_a_missing_speaker_embedding_needs_an_export() {
    let temp = Temp::new();
    let folder = "runs/sherry/checkpoint-epoch-2";
    qwen3_checkpoint(&temp, folder, 2048);
    let weights = pytorch(&[(
        "base_model.model.talker.model.layers.0.self_attn.q_proj.lora_A.weight",
        [16, 2048],
    )]);
    as_pytorch(&temp, folder, "adapter_model.bin", &weights);
    assert_eq!(only(&temp, "runs").state, TrainingState::Ready);
    fs::remove_file(temp.path(folder).join("speaker_embedding.safetensors")).unwrap();
    let item = only(&temp, "runs");
    assert_eq!(item.state, TrainingState::NeedsExport);
    assert_eq!(reason(&item), ProblemCode::MissingSpeakerEmbedding);
    // Damaged weights are not worth it.
    as_pytorch(&temp, folder, "adapter_model.bin", &weights[..200]);
    assert_eq!(only(&temp, "runs").state, TrainingState::Unusable);
}

#[test]
fn reads_pytorch_weights_from_archives() {
    let temp = Temp::new();
    let weights = irodori_pytorch();
    let files: [(&str, &[u8]); 2] = [
        ("音色 1/adapter_model.bin", &weights),
        ("音色 1/adapter_config.json", br#"{"r":16,"lora_alpha":32}"#),
    ];
    zip(&temp, "shared.zip", &files);
    let item = only(&temp, "shared.zip");
    assert_eq!(item.state, TrainingState::Ready, "{:?}", item.problem);
    let source = Source {
        path: item.path.into(),
        inner: item.inner,
    };
    let library = temp.path("library");
    let going = CancellationToken::new();
    import(&library, &source, "a", "irodori-v5-small", None, &going).unwrap();
    assert_eq!(only(&temp, "shared.zip").state, TrainingState::Imported);
}

fn zip(temp: &Temp, name: &str, files: &[(&str, &[u8])]) {
    use std::io::Write;
    let path = temp.write(name, "");
    let mut archive = zip::ZipWriter::new(fs::File::create(path).unwrap());
    for (name, bytes) in files {
        archive
            .start_file(*name, zip::write::SimpleFileOptions::default())
            .unwrap();
        archive.write_all(bytes).unwrap();
    }
    archive.finish().unwrap();
}

#[test]
fn reads_voices_from_archives() {
    let temp = Temp::new();
    let weights = irodori(1280, "wk_voice", 9);
    let settings = br#"{"r":16,"lora_alpha":32}"#;
    let voice = json!({"name": "千世", "base": {"architecture": v5_model()}}).to_string();
    let files: [(&str, &[u8]); 4] = [
        ("adapter_model.safetensors", &weights),
        ("adapter_config.json", settings),
        ("voice.json", voice.as_bytes()),
        ("../escape.json", b"{}"),
    ];
    zip(&temp, "shared/voice.zip", &files);
    zip(&temp, "shared/photos.zip", &[("a.jpg", b"x")]);
    let item = only(&temp, "shared");
    assert_eq!(item.name, "千世");
    assert_eq!(item.inner.as_deref(), Some(""));
    assert_eq!(item.state, TrainingState::Ready);
    assert_eq!(only(&temp, "shared/voice.zip").name, "千世");
    let source = Source {
        path: item.path.into(),
        inner: item.inner,
    };
    let library = temp.path("library");
    let asset = import(
        &library,
        &source,
        "千世",
        "irodori-v5-small",
        None,
        &CancellationToken::new(),
    )
    .unwrap();
    assert_eq!(
        fs::read(asset.directory.join(recognize::ADAPTER)).unwrap(),
        weights
    );

    // A packed copy of a folder is not listed twice.
    irodori_checkpoint(&temp, "both/voice", &weights, Some(v5_model()));
    zip(&temp, "both/voice.zip", &files);
    assert_eq!(only(&temp, "both").inner, None);
    let photos = scan(
        &temp.path("shared/photos.zip"),
        &library,
        &CancellationToken::new(),
    );
    assert_eq!(code(photos), ProblemCode::NotTrainingResult);
}

#[test]
fn takes_studio_assets_as_they_are() {
    let temp = Temp::new();
    qwen3_checkpoint(&temp, "run/checkpoint-epoch-0", 2048);
    let base = "qwen3-tts-12hz-1.7b-base";
    let source = at(&temp, "run/checkpoint-epoch-0");
    let asset = import(
        &temp.path("other"),
        &source,
        "声音",
        base,
        None,
        &CancellationToken::new(),
    )
    .unwrap();
    let item = only(&temp, "other");
    assert_eq!(item.name, "声音");
    assert_eq!(item.evidence, BaseEvidence::Record);
    assert_eq!(item.stage, TrainingStage::Saved);
    let source = Source {
        path: asset.directory,
        inner: None,
    };
    let copy = import(
        &temp.path("library"),
        &source,
        "声音",
        base,
        None,
        &CancellationToken::new(),
    )
    .unwrap();
    assert_eq!(copy.manifest.source["speaker"], json!("sherry"));
    fs::remove_file(source.path.join("tts_config.json")).unwrap();
    assert_eq!(reason(&only(&temp, "other")), ProblemCode::MissingFile);
}

/// Prints what is found in the folders of `TTS_STUDIO_SCAN`, separated by
/// semicolons, compared with the library `TTS_STUDIO_LIBRARY`.
#[test]
#[ignore = "reads real training projects"]
fn lists_a_real_project() {
    let library = std::env::var("TTS_STUDIO_LIBRARY").unwrap_or_default();
    for root in std::env::var("TTS_STUDIO_SCAN").unwrap().split(';') {
        let start = std::time::Instant::now();
        match scan(
            Path::new(root),
            Path::new(&library),
            &CancellationToken::new(),
        ) {
            Ok(found) => {
                println!("{root}: {} in {:?}", found.items.len(), start.elapsed());
                for item in found.items {
                    println!(
                        "  {}{} [{}] {:?} {:?} {} | {:?} {:?} | {:?} {} | {}{}",
                        if item.recommended { "* " } else { "  " },
                        item.name,
                        item.group_name,
                        item.stage,
                        item.number,
                        item.kind,
                        item.base_model,
                        item.evidence,
                        item.state,
                        item.problem.map(|p| p.to_string()).unwrap_or_default(),
                        item.path.trim_start_matches(root),
                        item.inner
                            .map(|inner| format!("!{inner}"))
                            .unwrap_or_default(),
                    );
                }
                println!(
                    "  python: {:?} unreadable: {:?}",
                    found.pythons, found.unreadable
                );
            }
            Err(error) => println!("{root}: {error:#}"),
        }
    }
}

/// Imports the results in `TTS_STUDIO_IMPORT` (`path|name|base` separated by
/// semicolons) into the library `TTS_STUDIO_LIBRARY`.
#[test]
#[ignore = "imports real training results"]
fn imports_real_results() {
    let library = std::env::var("TTS_STUDIO_LIBRARY").unwrap();
    for line in std::env::var("TTS_STUDIO_IMPORT").unwrap().split(';') {
        let parts: Vec<_> = line.split('|').collect();
        let source = Source {
            path: parts[0].into(),
            inner: None,
        };
        let asset = import(
            Path::new(&library),
            &source,
            parts[1],
            parts[2],
            None,
            &CancellationToken::new(),
        )
        .unwrap();
        println!("{} -> {}", parts[0], asset.directory.display());
    }
}

/// Exports the results in `TTS_STUDIO_EXPORT` (`path|python|base|audio`
/// separated by semicolons, the last two may be empty) and imports them into
/// the library `TTS_STUDIO_LIBRARY`.
#[tokio::test]
#[ignore = "needs an environment with PyTorch"]
async fn exports_with_a_real_python() {
    let library = std::env::var("TTS_STUDIO_LIBRARY").unwrap();
    let library = Path::new(&library);
    for line in std::env::var("TTS_STUDIO_EXPORT").unwrap().split(';') {
        let parts: Vec<_> = line.split('|').collect();
        let given = |text: &str| (!text.is_empty()).then(|| PathBuf::from(text));
        let mut source = Source {
            path: parts[0].into(),
            inner: None,
        };
        println!("{}", parts[0]);
        // A result may lack both the weights and the speaker embedding.
        loop {
            let found = export::materials(&source).unwrap_or_default();
            let materials = export::Materials {
                base: given(parts[2]).or(found.base),
                audio: given(parts[3]).or(found.audio),
            };
            let python = Path::new(parts[1]);
            let cancel = CancellationToken::new();
            match export::run(&source, python, &materials, library, &cancel).await {
                Err(error) => {
                    println!("  failed: {}", Problem::from_error(error));
                    break;
                }
                Ok(item) => {
                    println!("  {:?} {:?}", item.state, item.base_model);
                    source.path = item.path.into();
                    if item.state == TrainingState::NeedsExport {
                        continue;
                    }
                    if let Some(base) = &item.base_model {
                        let asset = import(
                            library,
                            &source,
                            "export",
                            base,
                            None,
                            &CancellationToken::new(),
                        )
                        .unwrap();
                        println!("  imported as {}", asset.id);
                    }
                    break;
                }
            }
        }
    }
    export::clear();
}
