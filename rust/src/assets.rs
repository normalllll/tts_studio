//! The asset library: one folder per asset under the library root, holding
//! `asset.json` and the files it names. The format is the contract between
//! Studio and the engines, documented in docs/assets.md.

use crate::settings;
use anyhow::{bail, ensure, Context, Result};
use serde::{Deserialize, Serialize};
use serde_json::{json, Map, Value};
use std::{
    collections::BTreeMap,
    fs,
    io::Read,
    path::{Component, Path, PathBuf},
};

pub const ASSET_FILE: &str = "asset.json";
pub const FORMAT: u32 = 1;

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum AssetKind {
    Reference,
    #[serde(rename = "qwen3_voice")]
    Qwen3Voice,
    Lora,
    SpeakerEmbedding,
    GptCondition,
    #[serde(rename = "s2mel_lora")]
    S2melLora,
}

impl AssetKind {
    pub const ALL: [Self; 6] = [
        Self::Reference,
        Self::Qwen3Voice,
        Self::Lora,
        Self::SpeakerEmbedding,
        Self::GptCondition,
        Self::S2melLora,
    ];

    pub fn id(self) -> &'static str {
        match self {
            Self::Reference => "reference",
            Self::Qwen3Voice => "qwen3_voice",
            Self::Lora => "lora",
            Self::SpeakerEmbedding => "speaker_embedding",
            Self::GptCondition => "gpt_condition",
            Self::S2melLora => "s2mel_lora",
        }
    }

    pub fn parse(id: &str) -> Result<Self> {
        Self::ALL
            .into_iter()
            .find(|kind| kind.id() == id)
            .with_context(|| format!("unknown asset type {id}"))
    }

    /// The engine family the asset only works with; reference audio works
    /// with every engine.
    pub fn family(self) -> Option<&'static str> {
        match self {
            Self::Reference => None,
            Self::Qwen3Voice => Some("qwen3_tts"),
            Self::Lora | Self::SpeakerEmbedding => Some("irodori_tts"),
            Self::GptCondition | Self::S2melLora => Some("index_tts2"),
        }
    }

    /// Keys of `files`, each with the file name an import gives it. Adapter
    /// folders keep the PEFT names, which the engines load them by.
    fn files(self) -> &'static [(&'static str, &'static str)] {
        match self {
            Self::Reference => &[("audio", "audio.wav")],
            Self::Qwen3Voice => &[
                ("adapter", "adapter_model.safetensors"),
                ("adapter_config", "adapter_config.json"),
                ("speaker_embedding", "speaker_embedding.safetensors"),
                ("tts_config", "tts_config.json"),
            ],
            Self::Lora => &[
                ("adapter", "adapter_model.safetensors"),
                ("adapter_config", "adapter_config.json"),
            ],
            Self::SpeakerEmbedding => &[("embedding", "speaker_embedding.safetensors")],
            Self::GptCondition => &[("condition", "gpt_condition.safetensors")],
            Self::S2melLora => &[("adapter", "s2mel_lora.safetensors")],
        }
    }

    fn fixed_names(self) -> bool {
        matches!(self, Self::Qwen3Voice | Self::Lora)
    }

    /// Base model identifiers an asset of this kind can be trained on.
    pub fn models(self) -> &'static [&'static str] {
        match self.family() {
            Some("qwen3_tts") => &["qwen3-tts-12hz-1.7b-base", "qwen3-tts-12hz-0.6b-base"],
            Some("irodori_tts") => &["irodori-v4.1-small", "irodori-v4-large", "irodori-v5-small"],
            Some("index_tts2") => &["index-tts-2.5"],
            _ => &[],
        }
    }
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Manifest {
    pub format: u32,
    pub kind: AssetKind,
    pub name: String,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub family: Option<String>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub model: Option<String>,
    pub files: BTreeMap<String, String>,
    /// Verbatim transcript of a reference clip.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub text: Option<String>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub language: Option<String>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub preview: Option<String>,
    #[serde(default, skip_serializing_if = "Map::is_empty")]
    pub defaults: Map<String, Value>,
    /// Where the asset came from, for display only.
    #[serde(default, skip_serializing_if = "Map::is_empty")]
    pub source: Map<String, Value>,
}

#[derive(Debug, Clone)]
pub struct Asset {
    pub id: String,
    pub directory: PathBuf,
    pub manifest: Manifest,
}

impl Asset {
    /// The clip the UI plays: the declared preview, or a reference's audio.
    pub fn preview_path(&self) -> Option<PathBuf> {
        let name = self.manifest.preview.as_ref().or_else(|| {
            (self.manifest.kind == AssetKind::Reference)
                .then(|| self.manifest.files.get("audio"))
                .flatten()
        })?;
        let path = self.directory.join(name);
        path.is_file().then_some(path)
    }
}

pub fn root() -> PathBuf {
    settings::resolve(&settings::current().asset_dir)
}

fn valid_id(id: &str) -> bool {
    !id.is_empty()
        && id
            .chars()
            .all(|c| c.is_ascii_alphanumeric() || c == '-' || c == '_')
}

fn plain_file_name(name: &str) -> bool {
    let mut components = Path::new(name).components();
    matches!(components.next(), Some(Component::Normal(_)))
        && components.next().is_none()
        && !name.contains(['/', '\\', ':'])
}

/// Reads and checks the asset in `directory`.
pub fn load(directory: &Path) -> Result<Asset> {
    let path = directory.join(ASSET_FILE);
    let bytes = fs::read(&path).with_context(|| format!("cannot read {}", path.display()))?;
    let bytes = bytes.strip_prefix(b"\xef\xbb\xbf").unwrap_or(&bytes);
    let manifest: Manifest = serde_json::from_slice(bytes)
        .with_context(|| format!("cannot parse {}", path.display()))?;
    check(directory, &manifest).with_context(|| format!("invalid {}", path.display()))?;
    let id = directory
        .file_name()
        .and_then(|name| name.to_str())
        .unwrap_or_default()
        .to_owned();
    Ok(Asset {
        id,
        directory: directory.to_owned(),
        manifest,
    })
}

fn check(directory: &Path, manifest: &Manifest) -> Result<()> {
    ensure!(
        manifest.format == FORMAT,
        "unsupported asset format version {}",
        manifest.format
    );
    ensure!(!manifest.name.trim().is_empty(), "the name is missing");
    let kind = manifest.kind;
    ensure!(
        manifest.family.as_deref() == kind.family(),
        "a {} asset must have family {}",
        kind.id(),
        kind.family().unwrap_or("none")
    );
    for (key, canonical) in kind.files() {
        let name = manifest
            .files
            .get(*key)
            .with_context(|| format!("files is missing {key}"))?;
        ensure!(
            plain_file_name(name),
            "files.{key} must be a file name inside the asset folder"
        );
        ensure!(
            !kind.fixed_names() || name == canonical,
            "files.{key} must be {canonical}"
        );
        ensure!(directory.join(name).is_file(), "missing file {name}");
    }
    if let Some(preview) = &manifest.preview {
        ensure!(
            plain_file_name(preview),
            "preview must be a file name inside the asset folder"
        );
    }
    Ok(())
}

/// Every asset under `root`, by name. Broken folders are reported instead of
/// hiding the others.
pub fn list(root: &Path) -> (Vec<Asset>, Vec<String>) {
    let mut assets = Vec::new();
    let mut problems = Vec::new();
    let Ok(entries) = fs::read_dir(root) else {
        return (assets, problems);
    };
    let mut directories: Vec<_> = entries
        .flatten()
        .map(|entry| entry.path())
        .filter(|path| path.is_dir())
        // Dot folders are imports in progress.
        .filter(|path| {
            !path
                .file_name()
                .is_some_and(|name| name.to_string_lossy().starts_with('.'))
        })
        .collect();
    directories.sort();
    for directory in directories {
        match load(&directory) {
            Ok(asset) if valid_id(&asset.id) => assets.push(asset),
            Ok(_) => problems.push(format!(
                "{}: asset folder names may only use ASCII letters, digits, - and _",
                directory.display()
            )),
            Err(error) => problems.push(format!("{error:#}")),
        }
    }
    assets.sort_by(|a, b| {
        a.manifest
            .name
            .to_lowercase()
            .cmp(&b.manifest.name.to_lowercase())
            .then_with(|| a.id.cmp(&b.id))
    });
    (assets, problems)
}

/// Whether a parameter that accepts `kinds` of `family` accepts the asset.
pub fn accepts(manifest: &Manifest, kinds: &[String], family: Option<&str>) -> bool {
    kinds.iter().any(|kind| kind == manifest.kind.id())
        && match (&manifest.family, family) {
            (Some(own), Some(wanted)) => own == wanted,
            _ => true,
        }
}

fn is_wav(path: &Path) -> bool {
    path.extension()
        .is_some_and(|extension| extension.eq_ignore_ascii_case("wav"))
}

/// Checks the value of an `asset` parameter: an asset folder, or a WAV file
/// where reference audio is accepted.
pub fn check_value(value: &str, kinds: &[String], family: Option<&str>) -> Result<()> {
    let path = Path::new(value);
    ensure!(
        path.is_absolute(),
        "expected an absolute asset path: {value}"
    );
    if path.is_file() {
        ensure!(
            kinds.iter().any(|kind| kind == AssetKind::Reference.id()) && is_wav(path),
            "expected an asset folder: {value}"
        );
        return Ok(());
    }
    ensure!(path.is_dir(), "asset not found: {value}");
    let asset = load(path)?;
    let manifest = &asset.manifest;
    ensure!(
        kinds.iter().any(|kind| kind == manifest.kind.id()),
        "asset \"{}\" has type {}, but {} is required here",
        manifest.name,
        manifest.kind.id(),
        kinds.join(", ")
    );
    ensure!(
        accepts(manifest, kinds, family),
        "asset \"{}\" belongs to {}, but {} is required here",
        manifest.name,
        manifest.family.as_deref().unwrap_or_default(),
        family.unwrap_or_default()
    );
    Ok(())
}

/// What an import will produce from a chosen file or folder, for the user to
/// confirm or complete.
#[derive(Debug, Clone, PartialEq)]
pub struct SourceInfo {
    pub name: String,
    /// The base model, when the source records it.
    pub model: Option<String>,
}

#[derive(Debug, Clone, Default)]
pub struct Import {
    /// The WAV, safetensors file or folder the user chose.
    pub source: PathBuf,
    /// Empty keeps the name found in the source.
    pub name: String,
    /// Transcript of a reference clip.
    pub text: String,
    pub language: String,
    /// Empty keeps the base model found in the source.
    pub model: String,
}

/// The parts of a new asset, gathered from the source before anything is
/// written.
struct Plan {
    manifest: Manifest,
    /// Source file and the name it gets in the asset folder.
    copies: Vec<(PathBuf, String)>,
}

fn file_stem(path: &Path) -> String {
    path.file_stem()
        .map(|name| name.to_string_lossy().into_owned())
        .unwrap_or_default()
}

fn folder_name(path: &Path) -> String {
    path.file_name()
        .map(|name| name.to_string_lossy().into_owned())
        .unwrap_or_default()
}

fn read_json(path: &Path) -> Result<Value> {
    let bytes = fs::read(path).with_context(|| format!("cannot read {}", path.display()))?;
    let bytes = bytes.strip_prefix(b"\xef\xbb\xbf").unwrap_or(&bytes);
    serde_json::from_slice(bytes).with_context(|| format!("cannot parse {}", path.display()))
}

/// The JSON header of a safetensors file: tensor entries and `__metadata__`.
fn safetensors_header(path: &Path) -> Result<Map<String, Value>> {
    const LIMIT: u64 = 16 * 1024 * 1024;
    let invalid = || format!("{} is not a safetensors file", path.display());
    ensure!(
        path.extension()
            .is_some_and(|extension| extension.eq_ignore_ascii_case("safetensors")),
        "{}",
        invalid()
    );
    let mut file =
        fs::File::open(path).with_context(|| format!("cannot open {}", path.display()))?;
    let mut length = [0; 8];
    file.read_exact(&mut length).with_context(invalid)?;
    let length = u64::from_le_bytes(length);
    ensure!(
        length <= LIMIT && length < file.metadata()?.len(),
        "{}",
        invalid()
    );
    let mut header = vec![0; length as usize];
    file.read_exact(&mut header).with_context(invalid)?;
    serde_json::from_slice(&header).with_context(invalid)
}

fn shape(header: &Map<String, Value>, tensor: &str) -> Option<Vec<u64>> {
    header
        .get(tensor)?
        .get("shape")?
        .as_array()?
        .iter()
        .map(Value::as_u64)
        .collect()
}

/// A safetensors metadata value; training tools store nested JSON as strings.
fn metadata<'a>(header: &'a Map<String, Value>, key: &str) -> Option<&'a str> {
    header.get("__metadata__")?.get(key)?.as_str()
}

fn insert_number(map: &mut Map<String, Value>, key: &str, text: Option<&str>) {
    if let Some(number) = text.and_then(|text| text.parse::<f64>().ok()) {
        map.insert(key.into(), json!(number));
    }
}

/// The Irodori architecture of a training run's `config.json`.
fn irodori_model(config: &Value) -> Option<&'static str> {
    let model = &config["model"];
    // v5 configs carry a prefix encoder. v5 Small shares v4.1 Small's DiT size.
    if model.get("prefix_dim").is_some() {
        return Some("irodori-v5-small");
    }
    match (model["model_dim"].as_u64(), model["num_layers"].as_u64()) {
        (Some(1280), Some(12)) => Some("irodori-v4.1-small"),
        (Some(2048), Some(24)) => Some("irodori-v4-large"),
        _ => None,
    }
}

fn plan(kind: AssetKind, source: &Path) -> Result<Plan> {
    ensure!(source.exists(), "{} not found", source.display());
    let mut manifest = Manifest {
        format: FORMAT,
        kind,
        name: file_stem(source),
        family: kind.family().map(str::to_owned),
        model: None,
        files: kind
            .files()
            .iter()
            .map(|(key, name)| ((*key).to_owned(), (*name).to_owned()))
            .collect(),
        text: None,
        language: None,
        preview: None,
        defaults: Map::new(),
        source: Map::new(),
    };
    manifest.source.insert("tool".into(), json!("tts-studio"));
    manifest
        .source
        .insert("imported".into(), json!(folder_name(source)));
    let single = |name: &str| vec![(source.to_owned(), name.to_owned())];
    let copies = match kind {
        AssetKind::Reference => {
            ensure!(is_wav(source), "reference audio must be a WAV file");
            let wav = hound::WavReader::open(source)
                .with_context(|| format!("{} is not a readable WAV file", source.display()))?;
            ensure!(wav.duration() > 0, "the reference audio is empty");
            single(kind.files()[0].1)
        }
        AssetKind::Qwen3Voice => {
            ensure!(
                source.is_dir(),
                "a Qwen3 voice must be an asset folder written by the export script"
            );
            let asset = load(source)?;
            ensure!(
                asset.manifest.kind == kind,
                "this folder is a {} asset",
                asset.manifest.kind.id()
            );
            manifest = asset.manifest;
            manifest
                .files
                .values()
                .chain(manifest.preview.as_ref())
                .map(|name| (source.join(name), name.clone()))
                .collect()
        }
        AssetKind::Lora => {
            ensure!(source.is_dir(), "a LoRA must be a PEFT adapter folder");
            manifest.name = folder_name(source);
            let adapter = source.join("adapter_model.safetensors");
            let header = safetensors_header(&adapter)?;
            ensure!(
                header.keys().any(|key| key.contains("lora_A")),
                "adapter_model.safetensors has no LoRA weights"
            );
            let config = read_json(&source.join("adapter_config.json"))?;
            for key in ["r", "lora_alpha"] {
                if let Some(value) = config.get(key) {
                    manifest.source.insert(key.into(), value.clone());
                }
            }
            let training = source.join("config.json");
            if training.is_file() {
                manifest.model = irodori_model(&read_json(&training)?).map(str::to_owned);
            }
            kind.files()
                .iter()
                .map(|(_, name)| (source.join(name), (*name).to_owned()))
                .collect()
        }
        AssetKind::SpeakerEmbedding => {
            let header = safetensors_header(source)?;
            ensure!(
                shape(&header, "speaker_embedding").is_some_and(|shape| shape.len() == 2),
                "a speaker embedding needs a 2-D tensor named speaker_embedding"
            );
            single(kind.files()[0].1)
        }
        AssetKind::GptCondition => {
            let header = safetensors_header(source)?;
            ensure!(
                shape(&header, "cond").as_deref() == Some(&[3, 1280]),
                "a condition vector needs a tensor named cond of shape [3,1280]"
            );
            manifest.model = Some(kind.models()[0].to_owned());
            if let Some(hash) = metadata(&header, "base_gpt_sha256") {
                manifest
                    .source
                    .insert("base_gpt_sha256".into(), json!(hash));
            }
            single(kind.files()[0].1)
        }
        AssetKind::S2melLora => {
            let header = safetensors_header(source)?;
            ensure!(
                header.keys().any(|key| key.ends_with(".lora_A")),
                "the file has no S2Mel LoRA weights"
            );
            ensure!(
                metadata(&header, "r").is_some() && metadata(&header, "alpha").is_some(),
                "the S2Mel LoRA metadata lacks r or alpha"
            );
            manifest.model = Some(kind.models()[0].to_owned());
            insert_number(&mut manifest.source, "r", metadata(&header, "r"));
            insert_number(&mut manifest.source, "alpha", metadata(&header, "alpha"));
            let training: Value = metadata(&header, "meta")
                .and_then(|text| serde_json::from_str(text).ok())
                .unwrap_or_default();
            for key in ["step", "base_sha256"] {
                if let Some(value) = training.get(key) {
                    manifest.source.insert(key.into(), value.clone());
                }
            }
            single(kind.files()[0].1)
        }
    };
    for (path, _) in &copies {
        ensure!(path.is_file(), "missing file {}", path.display());
    }
    Ok(Plan { manifest, copies })
}

pub fn inspect(kind: AssetKind, source: &Path) -> Result<SourceInfo> {
    let manifest = plan(kind, source)?.manifest;
    Ok(SourceInfo {
        name: manifest.name,
        model: manifest.model,
    })
}

/// A folder id derived from the name, made unique within `root`.
fn new_id(root: &Path, kind: AssetKind, name: &str) -> String {
    let mut base = String::new();
    for c in name.chars() {
        if c.is_ascii_alphanumeric() || c == '_' {
            base.push(c);
        } else if !base.is_empty() && !base.ends_with('-') {
            base.push('-');
        }
    }
    let mut base: String = base.trim_end_matches('-').chars().take(48).collect();
    if base.is_empty() {
        base = format!("{}-{:06x}", kind.id(), rand::random::<u32>() >> 8);
    }
    let mut id = base.clone();
    let mut number = 2;
    while root.join(&id).exists() {
        id = format!("{base}-{number}");
        number += 1;
    }
    id
}

/// Copies the source into a new asset. The folder appears in the library only
/// once it is complete.
pub fn import(root: &Path, kind: AssetKind, request: &Import) -> Result<Asset> {
    let Plan {
        mut manifest,
        copies,
    } = plan(kind, &request.source)?;
    let given = |value: &str| Some(value.trim().to_owned()).filter(|value| !value.is_empty());
    if let Some(name) = given(&request.name) {
        manifest.name = name;
    }
    if let Some(model) = given(&request.model) {
        ensure!(
            kind.models().contains(&model.as_str()),
            "unknown base model id {model}"
        );
        manifest.model = Some(model);
    }
    if kind == AssetKind::Reference {
        manifest.text = given(&request.text);
        manifest.language = given(&request.language);
    }
    ensure!(!manifest.name.trim().is_empty(), "enter a name");

    fs::create_dir_all(root)
        .with_context(|| format!("cannot create the asset library {}", root.display()))?;
    let staging = root.join(format!(".import-{:08x}", rand::random::<u32>()));
    fs::create_dir(&staging).with_context(|| format!("cannot write {}", root.display()))?;
    let publish = || -> Result<Asset> {
        for (from, name) in &copies {
            fs::copy(from, staging.join(name))
                .with_context(|| format!("cannot copy {}", from.display()))?;
        }
        fs::write(
            staging.join(ASSET_FILE),
            serde_json::to_vec_pretty(&manifest)?,
        )?;
        load(&staging)?;
        let directory = root.join(new_id(root, kind, &manifest.name));
        fs::rename(&staging, &directory)
            .with_context(|| format!("cannot write {}", directory.display()))?;
        load(&directory)
    };
    publish().inspect_err(|_| {
        let _ = fs::remove_dir_all(&staging);
    })
}

/// Removes the asset folder `id` from the library.
pub fn delete(root: &Path, id: &str) -> Result<()> {
    if !valid_id(id) {
        bail!("invalid asset id");
    }
    let directory = root.join(id);
    ensure!(
        directory.join(ASSET_FILE).is_file(),
        "the asset does not exist"
    );
    fs::remove_dir_all(&directory).with_context(|| format!("cannot delete {}", directory.display()))
}

#[cfg(test)]
mod tests {
    use super::*;

    struct Temp(PathBuf);
    impl Temp {
        fn new() -> Self {
            let path =
                std::env::temp_dir().join(format!("tts-assets-{:016x}", rand::random::<u64>()));
            fs::create_dir_all(&path).unwrap();
            Self(path)
        }
        fn path(&self, name: &str) -> PathBuf {
            self.0.join(name)
        }
        fn write(&self, name: &str, bytes: impl AsRef<[u8]>) -> PathBuf {
            let path = self.path(name);
            fs::create_dir_all(path.parent().unwrap()).unwrap();
            fs::write(&path, bytes).unwrap();
            path
        }
    }
    impl Drop for Temp {
        fn drop(&mut self) {
            let _ = fs::remove_dir_all(&self.0);
        }
    }

    fn safetensors(header: Value) -> Vec<u8> {
        let header = header.to_string();
        let mut bytes = (header.len() as u64).to_le_bytes().to_vec();
        bytes.extend_from_slice(header.as_bytes());
        bytes.extend_from_slice(&[0; 16]);
        bytes
    }

    fn tensor(shape: &[u64]) -> Value {
        json!({"dtype": "F32", "shape": shape, "data_offsets": [0, 16]})
    }

    fn wav(temp: &Temp, name: &str) -> PathBuf {
        let path = temp.path(name);
        let spec = hound::WavSpec {
            channels: 1,
            sample_rate: 24000,
            bits_per_sample: 16,
            sample_format: hound::SampleFormat::Int,
        };
        let mut writer = hound::WavWriter::create(&path, spec).unwrap();
        for _ in 0..240 {
            writer.write_sample(0i16).unwrap();
        }
        writer.finalize().unwrap();
        path
    }

    fn request(source: PathBuf, name: &str) -> Import {
        Import {
            source,
            name: name.into(),
            ..Default::default()
        }
    }

    fn qwen_folder(temp: &Temp) -> PathBuf {
        for name in [
            "adapter_model.safetensors",
            "adapter_config.json",
            "speaker_embedding.safetensors",
            "tts_config.json",
        ] {
            temp.write(&format!("export/{name}"), "{}");
        }
        temp.write(
            "export/asset.json",
            json!({
                "format": 1, "kind": "qwen3_voice", "name": "Sherry", "family": "qwen3_tts",
                "model": "qwen3-tts-12hz-1.7b-base", "language": "zh",
                "files": {
                    "adapter": "adapter_model.safetensors",
                    "adapter_config": "adapter_config.json",
                    "speaker_embedding": "speaker_embedding.safetensors",
                    "tts_config": "tts_config.json"
                },
                "defaults": {"lora_scale": 0.8}
            })
            .to_string(),
        );
        temp.path("export")
    }

    #[test]
    fn imports_reference_audio_with_transcript() {
        let temp = Temp::new();
        let library = temp.path("library");
        let source = wav(&temp, "清晨 clip.wav");
        let asset = import(
            &library,
            AssetKind::Reference,
            &Import {
                source,
                name: "晨读".into(),
                text: " おはよう ".into(),
                language: "ja".into(),
                model: String::new(),
            },
        )
        .unwrap();
        assert!(asset.id.starts_with("reference-"), "{}", asset.id);
        assert_eq!(asset.manifest.name, "晨读");
        assert_eq!(asset.manifest.text.as_deref(), Some("おはよう"));
        assert_eq!(asset.manifest.language.as_deref(), Some("ja"));
        assert_eq!(asset.manifest.family, None);
        assert_eq!(
            asset.preview_path(),
            Some(asset.directory.join("audio.wav"))
        );
    }

    #[test]
    fn imports_a_qwen3_voice_folder_as_it_is() {
        let temp = Temp::new();
        let library = temp.path("library");
        let source = qwen_folder(&temp);
        let asset = import(&library, AssetKind::Qwen3Voice, &request(source, "")).unwrap();
        assert_eq!(asset.id, "Sherry");
        assert_eq!(asset.manifest.language.as_deref(), Some("zh"));
        assert_eq!(asset.manifest.defaults["lora_scale"], json!(0.8));
        assert!(asset.directory.join("tts_config.json").is_file());
    }

    #[test]
    fn imports_a_lora_and_reads_its_base_model() {
        let temp = Temp::new();
        let library = temp.path("library");
        temp.write(
            "checkpoint_final/adapter_model.safetensors",
            safetensors(json!({"blocks.0.attention.wq.lora_A.weight": tensor(&[16, 4])})),
        );
        temp.write(
            "checkpoint_final/adapter_config.json",
            r#"{"r":16,"lora_alpha":32}"#,
        );
        temp.write(
            "checkpoint_final/config.json",
            r#"{"model":{"model_dim":2048,"num_layers":24}}"#,
        );
        let source = temp.path("checkpoint_final");
        let info = inspect(AssetKind::Lora, &source).unwrap();
        assert_eq!(info.name, "checkpoint_final");
        assert_eq!(info.model.as_deref(), Some("irodori-v4-large"));
        let first = import(&library, AssetKind::Lora, &request(source.clone(), "voice")).unwrap();
        assert_eq!(first.manifest.model.as_deref(), Some("irodori-v4-large"));
        assert_eq!(first.manifest.source["lora_alpha"], json!(32));
        // A second import of the same name gets its own folder.
        let second = import(&library, AssetKind::Lora, &request(source, "voice")).unwrap();
        assert_eq!(second.id, "voice-2");
    }

    #[test]
    fn tells_a_v5_training_config_from_a_v4_one_of_the_same_size() {
        let v4 = json!({"model": {"model_dim": 1280, "num_layers": 12}});
        let v5 = json!({"model": {"model_dim": 1280, "num_layers": 12, "prefix_dim": 768}});
        assert_eq!(irodori_model(&v4), Some("irodori-v4.1-small"));
        assert_eq!(irodori_model(&v5), Some("irodori-v5-small"));
    }

    #[test]
    fn imports_single_file_assets() {
        let temp = Temp::new();
        let library = temp.path("library");
        let embedding = temp.write(
            "embedding.safetensors",
            safetensors(json!({"speaker_embedding": tensor(&[16, 768])})),
        );
        let mut chosen = request(embedding, "speaker");
        chosen.model = "irodori-v4.1-small".into();
        let asset = import(&library, AssetKind::SpeakerEmbedding, &chosen).unwrap();
        assert_eq!(asset.manifest.model.as_deref(), Some("irodori-v4.1-small"));

        let condition = temp.write(
            "320.safetensors",
            safetensors(json!({
                "__metadata__": {"base_gpt_sha256": "abc"},
                "cond": tensor(&[3, 1280])
            })),
        );
        let asset = import(&library, AssetKind::GptCondition, &request(condition, "")).unwrap();
        assert_eq!(asset.manifest.name, "320");
        assert_eq!(asset.manifest.model.as_deref(), Some("index-tts-2.5"));
        assert_eq!(asset.manifest.source["base_gpt_sha256"], json!("abc"));

        let lora = temp.write(
            "1500.safetensors",
            safetensors(json!({
                "__metadata__": {"r": "16", "alpha": "32.0", "meta": "{\"step\":1500}"},
                "estimator.transformer.layers.0.attention.wo.lora_A": tensor(&[16, 512])
            })),
        );
        let asset = import(&library, AssetKind::S2melLora, &request(lora, "声学")).unwrap();
        assert_eq!(asset.manifest.source["alpha"], json!(32.0));
        assert_eq!(asset.manifest.source["step"], json!(1500));
        assert_eq!(asset.manifest.files["adapter"], "s2mel_lora.safetensors");
        assert_eq!(list(&library).0.len(), 3);
    }

    #[test]
    fn rejects_wrong_sources_without_leaving_anything() {
        let temp = Temp::new();
        let library = temp.path("library");
        let pickle = temp.write("model.pth", "pickle");
        let other = temp.write("other.safetensors", safetensors(json!({"x": tensor(&[1])})));
        for kind in AssetKind::ALL {
            for source in [&pickle, &other] {
                assert!(
                    import(&library, kind, &request(source.clone(), "n")).is_err(),
                    "{kind:?}"
                );
            }
        }
        let mut chosen = request(wav(&temp, "a.wav"), "a");
        chosen.model = "index-tts-2.5".into();
        assert!(import(&library, AssetKind::Reference, &chosen).is_err());
        assert!(fs::read_dir(&library).map_or(true, |mut entries| entries.next().is_none()));
    }

    #[test]
    fn lists_assets_and_reports_broken_folders() {
        let temp = Temp::new();
        let library = temp.path("library");
        import(
            &library,
            AssetKind::Reference,
            &request(wav(&temp, "b.wav"), "b"),
        )
        .unwrap();
        import(
            &library,
            AssetKind::Reference,
            &request(wav(&temp, "a.wav"), "a"),
        )
        .unwrap();
        temp.write("library/broken/asset.json", "{");
        temp.write(
            "library/escape/asset.json",
            r#"{"format":1,"kind":"reference","name":"x","files":{"audio":"../a/audio.wav"}}"#,
        );
        temp.write(
            "library/wrong-family/asset.json",
            r#"{"format":1,"kind":"reference","name":"x","family":"qwen3_tts","files":{"audio":"audio.wav"}}"#,
        );
        temp.write("library/.import-1/asset.json", "{");
        let (assets, problems) = list(&library);
        let names: Vec<_> = assets.iter().map(|a| a.manifest.name.as_str()).collect();
        assert_eq!(names, ["a", "b"]);
        assert_eq!(problems.len(), 3, "{problems:?}");
    }

    #[test]
    fn checks_values_against_kinds_and_family() {
        let temp = Temp::new();
        let library = temp.path("library");
        let clip = wav(&temp, "clip.wav");
        let reference =
            import(&library, AssetKind::Reference, &request(clip.clone(), "r")).unwrap();
        let voice = import(
            &library,
            AssetKind::Qwen3Voice,
            &request(qwen_folder(&temp), ""),
        )
        .unwrap();
        let kinds = |names: &[&str]| names.iter().map(|n| n.to_string()).collect::<Vec<_>>();
        let path = |p: &Path| p.display().to_string();

        let reference_kinds = kinds(&["reference"]);
        check_value(&path(&reference.directory), &reference_kinds, None).unwrap();
        check_value(&path(&clip), &reference_kinds, None).unwrap();
        check_value(
            &path(&voice.directory),
            &kinds(&["qwen3_voice"]),
            Some("qwen3_tts"),
        )
        .unwrap();

        let wrong_kind = check_value(&path(&voice.directory), &reference_kinds, None).unwrap_err();
        assert!(wrong_kind.to_string().contains("has type"));
        let wrong_family = check_value(
            &path(&voice.directory),
            &kinds(&["qwen3_voice"]),
            Some("irodori_tts"),
        )
        .unwrap_err();
        assert!(wrong_family.to_string().contains("irodori_tts"));
        assert!(check_value(&path(&clip), &kinds(&["lora"]), None).is_err());
        assert!(check_value(&path(&temp.path("missing")), &reference_kinds, None).is_err());
        assert!(check_value("library/r", &reference_kinds, None).is_err());

        assert!(accepts(
            &voice.manifest,
            &kinds(&["qwen3_voice"]),
            Some("qwen3_tts")
        ));
        assert!(!accepts(
            &voice.manifest,
            &kinds(&["qwen3_voice"]),
            Some("index_tts2")
        ));
        assert!(accepts(
            &reference.manifest,
            &reference_kinds,
            Some("index_tts2")
        ));
    }

    #[test]
    fn deletes_only_assets_of_the_library() {
        let temp = Temp::new();
        let library = temp.path("library");
        let asset = import(
            &library,
            AssetKind::Reference,
            &request(wav(&temp, "a.wav"), "a"),
        )
        .unwrap();
        temp.write("library/plain/file.txt", "keep");
        assert!(delete(&library, "..").is_err());
        assert!(delete(&library, "plain").is_err());
        delete(&library, &asset.id).unwrap();
        assert!(!asset.directory.exists());
        assert!(temp.path("library/plain/file.txt").is_file());
    }
}
