//! Recognizes a training result from its files: what it is, the base model it
//! belongs to and how that is known. Of the weights, only the names and shapes
//! of the tensors are read. Formats: PEFT folders of Irodori-TTS and of the Qwen3-TTS LoRA
//! trainer, voices saved by Irodori-TTS Desktop, Speaker Inversion files,
//! IndexTTS S2Mel LoRAs and condition vectors, and Studio's own assets.

use super::pytorch;
use crate::{
    api::problem::{Problem, ProblemCode},
    api::training::{BaseEvidence, TrainingStage},
    assets::{self, AssetKind, Content, Manifest},
    bases::{self, Base, Reading},
    files::{self, file_name, Safetensors},
};
use serde_json::{json, Value};
use std::{
    collections::BTreeMap,
    path::{Path, PathBuf},
};

pub const ADAPTER: &str = "adapter_model.safetensors";
/// LoRA weights in a PyTorch file, converted by the import.
pub const PYTORCH_ADAPTERS: [&str; 3] =
    ["adapter_model.bin", "adapter_model.pt", "adapter_model.pth"];
const ADAPTER_CONFIG: &str = "adapter_config.json";
const EMBEDDING: &str = "speaker_embedding.safetensors";
const SPEAKER_INVERSION: &str = ".speaker.safetensors";
/// Highest LoRA strength each kind of asset accepts.
const QWEN3_SCALE: f64 = 1.5;
const SCALE: f64 = 2.0;

/// What the tensors reveal about the base model.
#[derive(Debug, Clone, PartialEq)]
pub enum Structure {
    /// The weights could not be read.
    Unread,
    Qwen3 {
        width: u64,
    },
    Irodori {
        width: Option<u64>,
        blocks: usize,
        /// Whether tensors only v5 has, or only older generations have, are
        /// present. `None` when the LoRA leaves those parts alone.
        v5: Option<bool>,
    },
    IndexTts,
}

impl Structure {
    pub fn fits(&self, base: Base) -> bool {
        match self {
            Self::Unread => true,
            Self::Qwen3 { width } => match base {
                bases::QWEN3_LARGE => *width == 2048,
                bases::QWEN3_SMALL => *width == 1024,
                _ => false,
            },
            Self::Irodori { width, blocks, v5 } => {
                let (own, depth, is_v5) = match base {
                    bases::IRODORI_V5_SMALL => (1280, 12, true),
                    bases::IRODORI_V41_SMALL => (1280, 12, false),
                    bases::IRODORI_V4_LARGE => (2048, 24, false),
                    _ => return false,
                };
                width.is_none_or(|width| width == own)
                    && *blocks <= depth
                    && v5.is_none_or(|v5| v5 == is_v5)
            }
            Self::IndexTts => base == bases::INDEXTTS,
        }
    }

    /// The base model, when the tensors leave no other. Small LoRAs trained
    /// before v5 look the same in several generations.
    fn base(&self) -> Option<Base> {
        match self {
            Self::Qwen3 { .. } | Self::IndexTts => {
                bases::ALL.into_iter().find(|base| self.fits(*base))
            }
            Self::Irodori { v5: Some(true), .. } => Some(bases::IRODORI_V5_SMALL),
            Self::Irodori {
                width: Some(2048), ..
            } => Some(bases::IRODORI_V4_LARGE),
            _ => None,
        }
        .filter(|base| self.fits(*base))
    }
}

/// A training result with everything an import needs.
#[derive(Debug)]
pub struct Found {
    /// The folder or file the result is in.
    pub path: PathBuf,
    pub manifest: Manifest,
    pub files: Vec<(Content, String)>,
    /// The file with the trained weights, which tells results apart.
    pub weights: PathBuf,
    pub structure: Structure,
    pub base: Option<Base>,
    pub evidence: BaseEvidence,
    /// Why it cannot be imported as it is.
    pub problem: Option<Problem>,
    /// Lacks nothing but the speaker embedding, which can be computed.
    pub needs_speaker: bool,
    /// The name the training project recorded.
    pub recorded_name: Option<String>,
    pub speaker: Option<String>,
    pub stage: TrainingStage,
    pub number: Option<u64>,
    /// The id of the run a saved voice was taken from.
    pub run: Option<String>,
}

impl Found {
    fn new(path: &Path, kind: AssetKind, weights: PathBuf) -> Self {
        let mut manifest = Manifest::new(kind);
        manifest
            .source
            .insert("imported".into(), json!(file_name(path)));
        let (stage, number) = stage(&stem(path));
        Self {
            path: path.to_owned(),
            manifest,
            files: Vec::new(),
            weights,
            structure: Structure::Unread,
            base: None,
            evidence: BaseEvidence::None,
            problem: None,
            needs_speaker: false,
            recorded_name: None,
            speaker: None,
            stage,
            number,
            run: None,
        }
    }

    fn fail(&mut self, code: ProblemCode, detail: impl Into<String>) {
        if self.problem.is_none() {
            self.problem = Some(Problem::new(code, detail));
        }
    }

    /// Takes the base model a record names, if the tensors agree with it.
    fn record(&mut self, reading: Reading, evidence: BaseEvidence) {
        if self.base.is_some() {
            return;
        }
        match reading {
            Reading::Base(base) if self.structure.fits(base) => {
                self.base = Some(base);
                self.evidence = evidence;
            }
            // The user decides which of the two is right.
            Reading::Base(_) | Reading::Unknown => {}
            Reading::Unsupported(name) => self.fail(ProblemCode::UnsupportedVersion, name),
        }
    }

    fn deduce(&mut self) {
        if self.base.is_none() && self.problem.is_none() {
            if let Some(base) = self.structure.base() {
                self.base = Some(base);
                self.evidence = BaseEvidence::Tensors;
            }
        }
    }

    /// Whether the files allow `base`, which the user may have chosen.
    pub fn check_base(&self, base: Base) -> Result<(), Problem> {
        if !self.structure.fits(base) || self.manifest.family.as_deref() != Some(base.family) {
            return Err(match self.structure.base() {
                Some(own) => Problem::new(ProblemCode::BaseMismatch, own.name),
                None => Problem::new(ProblemCode::StructureMismatch, base.name),
            });
        }
        match self.base {
            Some(own) if own != base && self.evidence == BaseEvidence::Config => {
                Err(Problem::new(ProblemCode::BaseMismatch, own.name))
            }
            _ => Ok(()),
        }
    }

    /// The default LoRA strength and its limit, for kinds that have one.
    pub fn scale(&self) -> Option<(f64, f64)> {
        let limit = match self.manifest.kind {
            AssetKind::Qwen3Voice => QWEN3_SCALE,
            AssetKind::Lora | AssetKind::S2melLora => SCALE,
            _ => return None,
        };
        let value = self.manifest.defaults.get("lora_scale");
        Some((value.and_then(Value::as_f64).unwrap_or(1.0), limit))
    }
}

fn stem(path: &Path) -> String {
    let name = file_name(path);
    let name = name.strip_suffix(SPEAKER_INVERSION).unwrap_or(&name);
    name.strip_suffix(".safetensors").unwrap_or(name).to_owned()
}

/// Whether the name is one PyTorch files have.
pub fn is_pytorch(path: &Path) -> bool {
    path.extension().is_some_and(|extension| {
        ["bin", "pt", "pth"]
            .iter()
            .any(|known| extension.eq_ignore_ascii_case(known))
    })
}

/// Reads the training stage from a checkpoint name such as
/// `checkpoint_0001000`, `checkpoint-epoch-2`, `checkpoint_final` or `1500`.
fn stage(name: &str) -> (TrainingStage, Option<u64>) {
    let name = name.to_lowercase();
    let number = name
        .split(|c: char| !c.is_ascii_digit())
        .find(|digits| !digits.is_empty())
        .and_then(|digits| digits.parse().ok());
    let stage = if !generic(&name) {
        return (TrainingStage::Other, None);
    } else if name.contains("final") || name.contains("last") {
        TrainingStage::Final
    } else if name.contains("best") {
        TrainingStage::Best
    } else if number.is_none() {
        TrainingStage::Other
    } else if name.contains("epoch") {
        TrainingStage::Epoch
    } else {
        TrainingStage::Step
    };
    (stage, number)
}

/// Whether a file or folder name is one every training run uses, so it says
/// nothing about the voice.
pub fn generic(name: &str) -> bool {
    let name = name.to_lowercase();
    let exact = [
        "run", "runs", "output", "outputs", "lora", "loras", "adapter", "adapters", "model",
        "models", "result", "results", "train", "training", "saved", "voices", "projects", "data",
        "final", "last", "export", "exports",
    ];
    let prefixes = ["checkpoint", "ckpt", "best", "epoch", "step"];
    exact.contains(&name.as_str())
        || prefixes.iter().any(|prefix| {
            name.strip_prefix(prefix)
                .is_some_and(|rest| !rest.starts_with(|c: char| c.is_alphabetic()) || rest == "s")
        })
        || name.chars().all(|c| c.is_ascii_digit())
}

fn text(value: &Value) -> Option<String> {
    let text = value.as_str()?.trim();
    (!text.is_empty()).then(|| text.to_owned())
}

/// Reads an optional JSON object; a damaged one is a problem of the result.
fn optional_json(found: &mut Found, name: &str) -> Option<Value> {
    let path = found.path.join(name);
    if !path.is_file() {
        return None;
    }
    match files::read_json(&path) {
        Ok(value) if value.is_object() => Some(value),
        Ok(_) => {
            found.fail(ProblemCode::InvalidConfig, name);
            None
        }
        Err(error) => {
            found.problem.get_or_insert(Problem::from_error(error));
            None
        }
    }
}

/// The training results directly in `folder`.
pub fn folder(folder: &Path) -> Vec<Found> {
    let has = |name: &str| folder.join(name).is_file();
    if has(assets::ASSET_FILE) {
        if let Some(asset) = asset(folder) {
            return asset;
        }
    }
    if has(ADAPTER) || has(ADAPTER_CONFIG) || PYTORCH_ADAPTERS.iter().any(|name| has(name)) {
        return vec![adapter(folder)];
    }
    if let Some(found) = full_model(folder) {
        return vec![found];
    }
    let Ok(entries) = std::fs::read_dir(folder) else {
        return Vec::new();
    };
    let mut paths: Vec<_> = entries
        .flatten()
        .map(|entry| entry.path())
        .filter(|path| path.is_file())
        .collect();
    paths.sort();
    paths.iter().filter_map(|path| file(path)).collect()
}

/// A folder in Studio's asset format. Empty for assets that are not trained,
/// `None` when `asset.json` belongs to another program.
fn asset(folder: &Path) -> Option<Vec<Found>> {
    let value = files::read_json(&folder.join(assets::ASSET_FILE)).ok()?;
    let kind = AssetKind::parse(value["kind"].as_str()?).ok()?;
    if kind == AssetKind::Reference {
        return Some(Vec::new());
    }
    let mut found = Found::new(folder, kind, folder.join(kind.weights()));
    found.stage = TrainingStage::Saved;
    found.number = None;
    found.recorded_name = text(&value["name"]);
    match assets::load(folder) {
        Ok(asset) => {
            found.weights = folder.join(&asset.manifest.files[kind.files()[0].0]);
            found.files = asset
                .manifest
                .files
                .values()
                .chain(asset.manifest.preview.as_ref())
                .filter(|name| folder.join(name).is_file())
                .map(|name| (Content::Copy(folder.join(name)), name.clone()))
                .collect();
            found.manifest = asset.manifest;
            read_structure(&mut found);
            let reading = found
                .manifest
                .model
                .as_deref()
                .and_then(bases::find)
                .map_or(Reading::Unknown, Reading::Base);
            found.record(reading, BaseEvidence::Record);
            found.deduce();
        }
        Err(_) => {
            let missing = kind
                .files()
                .iter()
                .find(|(_, name)| !folder.join(name).is_file());
            match missing {
                Some((_, name)) => found.fail(ProblemCode::MissingFile, *name),
                None => found.fail(ProblemCode::DamagedFile, assets::ASSET_FILE),
            }
        }
    }
    Some(vec![found])
}

/// Reads the tensors of the weights and derives what they belong to.
fn read_structure(found: &mut Found) {
    let shapes = if is_pytorch(&found.weights) {
        pytorch::shapes(&found.weights).map_err(|error| error.explain(&found.weights))
    } else {
        Safetensors::open(&found.weights).map(|header| header.shapes())
    };
    match shapes {
        Ok(shapes) => match structure(&shapes) {
            Some(structure) => found.structure = structure,
            None => found.fail(ProblemCode::UnknownLora, file_name(&found.weights)),
        },
        Err(error) => {
            found.problem.get_or_insert(Problem::from_error(error));
        }
    }
}

fn structure(shapes: &BTreeMap<String, Vec<u64>>) -> Option<Structure> {
    let named = |part: &str| shapes.keys().any(|name| name.contains(part));
    if shapes.get("cond").is_some_and(|shape| shape == &[3, 1280]) {
        return Some(Structure::IndexTts);
    }
    if shapes
        .get("speaker_embedding")
        .is_some_and(|shape| shape.len() == 2)
    {
        return Some(Structure::Irodori {
            width: None,
            blocks: 0,
            v5: None,
        });
    }
    if !named("lora_A") {
        return None;
    }
    if shapes
        .keys()
        .any(|name| name.starts_with("estimator.") && name.ends_with(".lora_A"))
    {
        return Some(Structure::IndexTts);
    }
    // The input side of the projections that read the model's own width.
    let width = |part: &str, projections: &[&str]| {
        shapes
            .iter()
            .filter(|(name, _)| name.contains(part) && name.contains(".lora_A"))
            .filter(|(name, _)| projections.iter().any(|end| name.contains(end)))
            .find_map(|(_, shape)| shape.get(1).copied())
    };
    if named("talker.model.layers.") {
        let inputs = [
            ".q_proj.",
            ".k_proj.",
            ".v_proj.",
            ".o_proj.",
            ".gate_proj.",
            ".up_proj.",
        ];
        return Some(Structure::Qwen3 {
            width: width("talker.model.layers.", &inputs).unwrap_or(0),
        });
    }
    if named("blocks.") && named(".attention.") {
        let blocks = shapes
            .keys()
            .filter_map(|name| {
                name.split_once("blocks.")?
                    .1
                    .split('.')
                    .next()?
                    .parse()
                    .ok()
            })
            .max()
            .map_or(0, |last: usize| last + 1);
        let v5 = if [
            "_voice.",
            "_style.",
            "_latent.",
            "voice_modulation",
            "scope_rate",
        ]
        .iter()
        .any(|part| named(part))
        {
            Some(true)
        } else {
            named("caption").then_some(false)
        };
        return Some(Structure::Irodori {
            width: width("blocks.", &[".wq.", ".wk.", ".wv.", ".wo.", ".gate."]),
            blocks,
            v5,
        });
    }
    None
}

/// A PEFT folder: `adapter_config.json` with the weights beside it.
fn adapter(folder: &Path) -> Found {
    let mut found = Found::new(folder, AssetKind::Lora, folder.join(ADAPTER));
    let pytorch = PYTORCH_ADAPTERS
        .iter()
        .find(|name| folder.join(name).is_file());
    if let (false, Some(name)) = (found.weights.is_file(), pytorch) {
        found.weights = folder.join(name);
    }
    if found.weights.is_file() {
        read_structure(&mut found);
    } else {
        found.fail(ProblemCode::MissingFile, ADAPTER);
    }
    check_complete(&mut found);

    let settings = optional_json(&mut found, ADAPTER_CONFIG);
    match &settings {
        Some(settings) => {
            if !settings["r"].is_u64()
                || settings["peft_type"].as_str().is_some_and(|t| t != "LORA")
            {
                found.fail(ProblemCode::InvalidConfig, ADAPTER_CONFIG);
            }
            for key in ["r", "lora_alpha"] {
                if let Some(value) = settings.get(key) {
                    found.manifest.source.insert(key.into(), value.clone());
                }
            }
        }
        None => found.fail(ProblemCode::MissingFile, ADAPTER_CONFIG),
    }
    let config = optional_json(&mut found, "config.json");
    let is_qwen3 = match &found.structure {
        Structure::Qwen3 { .. } => true,
        Structure::Unread => {
            config
                .as_ref()
                .is_some_and(|config| config["model_type"] == "qwen3_tts")
                || folder.join(EMBEDDING).is_file()
        }
        _ => false,
    };
    if is_qwen3 {
        qwen3(&mut found, config);
    } else {
        irodori(&mut found, config);
    }
    found
}

/// Irodori-TTS lists the size of every file it finished writing. Trainer
/// state, which is not imported, may have been deleted since.
fn check_complete(found: &mut Found) {
    let Some(record) = optional_json(found, "complete.json") else {
        return;
    };
    if let Some(step) = record["step"].as_u64() {
        found.number = Some(step);
    }
    for (name, size) in record["files"].as_object().into_iter().flatten() {
        if !name.starts_with("adapter_") && name != "config.json" {
            continue;
        }
        let actual = std::fs::metadata(found.path.join(name))
            .map(|file| file.len())
            .ok();
        if actual != size.as_u64() {
            found.fail(ProblemCode::IncompleteCheckpoint, name.clone());
        }
    }
}

fn irodori(found: &mut Found, config: Option<Value>) {
    if let Some(voice) = optional_json(found, "voice.json") {
        found.stage = TrainingStage::Saved;
        found.number = voice["step"].as_u64();
        found.recorded_name = text(&voice["name"]);
        found.run = text(&voice["source_run_id"]);
        let reading = bases::irodori(&voice["base"]["architecture"]);
        if config.is_none() {
            found.record(reading, BaseEvidence::Record);
        }
    }
    if let Some(config) = config {
        found.record(bases::irodori(&config["model"]), BaseEvidence::Config);
    }
    found.deduce();
    if let Some(number) = found.number {
        found.manifest.source.insert("step".into(), json!(number));
    }
    found.files = [
        (found.weights.clone(), ADAPTER),
        (found.path.join(ADAPTER_CONFIG), ADAPTER_CONFIG),
    ]
    .map(|(path, name)| (Content::Copy(path), name.to_owned()))
    .into();
}

/// The model names its languages in English; assets record language tags.
fn language(name: &str) -> Option<&'static str> {
    const LANGUAGES: [(&str, &str); 10] = [
        ("chinese", "zh"),
        ("japanese", "ja"),
        ("english", "en"),
        ("korean", "ko"),
        ("german", "de"),
        ("french", "fr"),
        ("russian", "ru"),
        ("portuguese", "pt"),
        ("spanish", "es"),
        ("italian", "it"),
    ];
    LANGUAGES
        .iter()
        .find(|(known, _)| name.eq_ignore_ascii_case(known))
        .map(|(_, tag)| *tag)
}

/// A checkpoint of the Qwen3-TTS LoRA trainer. Beside the adapter it has the
/// model configuration with the trained speaker, and the speaker's embedding,
/// without which the LoRA has no voice.
fn qwen3(found: &mut Found, config: Option<Value>) {
    let mut manifest = Manifest::new(AssetKind::Qwen3Voice);
    manifest.source = std::mem::take(&mut found.manifest.source);
    found.manifest = manifest;
    let inference = optional_json(found, "inference.json").unwrap_or_default();
    let Some(mut config) = config else {
        found.fail(ProblemCode::MissingFile, "config.json");
        return;
    };
    let configured = bases::qwen3(&config);
    if let Reading::Base(base) = &configured {
        if !found.structure.fits(*base) {
            let own = found
                .structure
                .base()
                .map_or("another model", |base| base.name);
            found.fail(ProblemCode::BaseMismatch, own);
        }
    }
    found.record(configured, BaseEvidence::Config);
    found.deduce();

    let talker = &config["talker_config"];
    let speakers = talker["spk_id"].as_object();
    let speaker = text(&inference["speaker"])
        .or_else(|| Some(speakers?.keys().next()?.clone()))
        .map(|speaker| speaker.to_lowercase());
    let id = speaker
        .as_ref()
        .and_then(|speaker| speakers?.get(speaker)?.as_u64())
        .filter(|id| talker["vocab_size"].as_u64().is_some_and(|size| *id < size));
    let width = talker["hidden_size"].as_u64();
    let (Some(speaker), Some(id)) = (speaker, id) else {
        found.fail(ProblemCode::InvalidConfig, "config.json: spk_id");
        return;
    };
    config["tts_model_type"] = json!("custom_voice");
    config["talker_config"]["spk_id"] = json!({ speaker.clone(): id });
    config["talker_config"]["spk_is_dialect"] = json!({ speaker.clone(): false });
    let scale = match &inference["lora_scale"] {
        Value::Null => 1.0,
        value => value.as_f64().unwrap_or(-1.0),
    };
    if !(0.0..=QWEN3_SCALE).contains(&scale) {
        found.fail(ProblemCode::InvalidConfig, "inference.json: lora_scale");
    }
    let manifest = &mut found.manifest;
    manifest.defaults.insert("lora_scale".into(), json!(scale));
    manifest.source.insert("speaker".into(), json!(speaker));
    manifest.language = text(&inference["language"])
        .and_then(|name| language(&name))
        .map(str::to_owned);
    found.speaker = Some(speaker);

    let path = found.path.join(EMBEDDING);
    let embedding = if path.is_file() {
        let read = Safetensors::open(&path).and_then(|header| {
            let shape = header.shape("target_speaker_embedding");
            if shape.is_none_or(|shape| shape != [width.unwrap_or(0)]) {
                anyhow::bail!(Problem::new(ProblemCode::StructureMismatch, EMBEDDING));
            }
            header.extract(&path, "target_speaker_embedding", "speaker_embedding")
        });
        match read {
            Ok(bytes) => bytes,
            Err(error) => {
                found.problem.get_or_insert(Problem::from_error(error));
                return;
            }
        }
    } else {
        // The base model computes it, and everything else has to be in order.
        if found.base.is_none() {
            found.fail(ProblemCode::UnknownLora, file_name(&found.weights));
        }
        found.needs_speaker = found.problem.is_none();
        found.fail(ProblemCode::MissingSpeakerEmbedding, EMBEDDING);
        return;
    };
    let config = serde_json::to_vec_pretty(&config).unwrap_or_default();
    found.files = vec![
        (Content::Copy(found.weights.clone()), ADAPTER.into()),
        (
            Content::Copy(found.path.join(ADAPTER_CONFIG)),
            ADAPTER_CONFIG.into(),
        ),
        (Content::Bytes(embedding), EMBEDDING.into()),
        (Content::Bytes(config), "tts_config.json".into()),
    ];
}

/// Fine-tuning Qwen3-TTS with its own scripts saves a complete model with one
/// speaker, unlike the published models.
fn full_model(folder: &Path) -> Option<Found> {
    let weights = folder.join("model.safetensors");
    if !weights.is_file() {
        return None;
    }
    let config = files::read_json(&folder.join("config.json")).ok()?;
    let speakers = config["talker_config"]["spk_id"].as_object()?.len();
    if config["model_type"] != "qwen3_tts" || speakers != 1 {
        return None;
    }
    let mut found = Found::new(folder, AssetKind::Qwen3Voice, weights);
    found.record(bases::qwen3(&config), BaseEvidence::Config);
    found.fail(ProblemCode::FullModel, "");
    Some(found)
}

/// Whether `folder` is a published base model, which a user may pick by
/// mistake.
pub fn is_base_model(folder: &Path) -> bool {
    files::read_json(&folder.join("config.json")).is_ok_and(|config| {
        config["model_type"] == "qwen3_tts" && config["tts_model_type"] == "base"
    })
}

/// A training result that is a single safetensors file.
pub fn file(path: &Path) -> Option<Found> {
    let name = file_name(path);
    if !name.to_lowercase().ends_with(".safetensors") {
        return None;
    }
    let embedding = name.ends_with(SPEAKER_INVERSION);
    let single = |kind: AssetKind| {
        let mut found = Found::new(path, kind, path.to_owned());
        found.files = vec![(Content::Copy(path.to_owned()), kind.weights().to_owned())];
        found
    };
    let header = match Safetensors::open(path) {
        Ok(header) => header,
        // Only files that are training results by name are worth reporting.
        Err(error) if embedding => {
            let mut found = single(AssetKind::SpeakerEmbedding);
            found.problem = Some(Problem::from_error(error));
            return Some(found);
        }
        Err(_) => return None,
    };
    let trained = header.tensors().any(|name| {
        ["lora_A", "lora_B", "lora_down", "lora_up"]
            .iter()
            .any(|part| name.contains(part))
    });
    let structure = structure(&header.shapes());
    let mut found = match &structure {
        Some(Structure::IndexTts) if !trained => {
            let mut found = single(AssetKind::GptCondition);
            if let Some(hash) = header.metadata("base_gpt_sha256") {
                found
                    .manifest
                    .source
                    .insert("base_gpt_sha256".into(), json!(hash));
            }
            found
        }
        Some(Structure::IndexTts) => {
            let mut found = single(AssetKind::S2melLora);
            for key in ["r", "alpha"] {
                match header
                    .metadata(key)
                    .and_then(|text| text.parse::<f64>().ok())
                {
                    Some(value) => {
                        found.manifest.source.insert(key.into(), json!(value));
                    }
                    None => found.fail(ProblemCode::InvalidConfig, format!("{name}: {key}")),
                }
            }
            let training: Value = header
                .metadata("meta")
                .and_then(|text| serde_json::from_str(text).ok())
                .unwrap_or_default();
            for key in ["step", "base_sha256"] {
                if let Some(value) = training.get(key) {
                    found.manifest.source.insert(key.into(), value.clone());
                }
            }
            found.number = training["step"].as_u64().or(found.number);
            found
        }
        Some(Structure::Irodori { .. }) if !trained => {
            let mut found = single(AssetKind::SpeakerEmbedding);
            // The run writes its configuration beside its checkpoints.
            let config = path.parent().map(|folder| folder.join("config.json"));
            if let Some(config) = config.and_then(|path| files::read_json(&path).ok()) {
                found.record(bases::irodori(&config["model"]), BaseEvidence::Config);
            }
            found
        }
        // Loose LoRA weights lack the settings that say how to apply them.
        Some(_) => {
            let kind = match structure {
                Some(Structure::Qwen3 { .. }) => AssetKind::Qwen3Voice,
                _ => AssetKind::Lora,
            };
            let mut found = single(kind);
            found.fail(ProblemCode::MissingFile, ADAPTER_CONFIG);
            found
        }
        None if trained => {
            let mut found = single(AssetKind::Lora);
            found.fail(ProblemCode::UnknownLora, name);
            return Some(found);
        }
        None => return None,
    };
    if let Some(structure) = structure {
        found.structure = structure;
    }
    found.deduce();
    Some(found)
}

/// LoRA weights in a PyTorch file with a name of its own. They lack the
/// settings beside them, so this only explains what the file is.
pub fn loose_pytorch(path: &Path) -> Found {
    let mut found = Found::new(path, AssetKind::Lora, path.to_owned());
    read_structure(&mut found);
    match found.structure {
        // Studio needs the settings that only the safetensors file records.
        Structure::IndexTts => {
            found.fail(ProblemCode::UnsupportedPytorchFile, file_name(path));
        }
        Structure::Qwen3 { .. } => found.manifest = Manifest::new(AssetKind::Qwen3Voice),
        _ => {}
    }
    found.fail(ProblemCode::MissingFile, ADAPTER_CONFIG);
    found.deduce();
    found
}

/// Names from the training project around a result.
#[derive(Debug, Clone, PartialEq)]
pub struct Naming {
    /// Identifies the training run the result belongs to.
    pub group: String,
    pub group_name: String,
    pub name: String,
}

/// Records of runs and projects, read once per folder.
#[derive(Default)]
pub struct Records(BTreeMap<PathBuf, Option<Value>>);

impl Records {
    fn read(&mut self, path: PathBuf) -> Option<&Value> {
        self.0
            .entry(path)
            .or_insert_with_key(|path| {
                path.is_file()
                    .then(|| files::read_json(path).ok())
                    .flatten()
            })
            .as_ref()
    }
}

/// Names a result: by the name its project recorded, then by the run and the
/// project, then by the first folder with a name of its own. `shown` is the
/// path as the user knows it, which for an archive starts at the archive.
pub fn naming(found: &Found, shown: &Path, records: &mut Records) -> Naming {
    let mut run = None;
    let mut project = None;
    for folder in found.path.ancestors().skip(1).take(5) {
        if run.is_none() {
            run = records
                .read(folder.join("run.json"))
                .and_then(|value| Some((text(&value["id"]), text(&value["name"])?)))
                .map(|(id, name)| (id.unwrap_or_else(|| folder.display().to_string()), name));
        }
        if project.is_none() {
            project = records
                .read(folder.join("project.json"))
                .and_then(|value| text(&value["name"]));
        }
    }
    let owner = shown
        .ancestors()
        .find(|folder| !generic(&stem(folder)) && folder.file_name().is_some());
    let folder_name = owner.map(stem).unwrap_or_else(|| stem(shown));
    let recorded = found.recorded_name.clone();
    let own = match (&run, &project) {
        (Some((_, run)), Some(project)) if !run.starts_with(project.as_str()) => {
            format!("{project} · {run}")
        }
        (Some((_, run)), _) => run.clone(),
        (None, _) => recorded.clone().unwrap_or_else(|| match &found.speaker {
            // The folder says more than the speaker, unless it is unrelated.
            Some(speaker) if !contains(&folder_name, speaker) => speaker.clone(),
            _ => folder_name,
        }),
    };
    let group = found
        .run
        .clone()
        .or_else(|| run.map(|(id, _)| id))
        .or_else(|| owner.map(|folder| folder.display().to_string()))
        .unwrap_or_else(|| shown.display().to_string());
    Naming {
        group: format!("{}:{group}", found.manifest.kind.id()),
        group_name: own.clone(),
        name: recorded.unwrap_or(own),
    }
}

fn contains(name: &str, part: &str) -> bool {
    let plain = |text: &str| -> String {
        text.chars()
            .filter(|c| c.is_alphanumeric())
            .flat_map(char::to_lowercase)
            .collect()
    };
    plain(name).contains(&plain(part))
}
