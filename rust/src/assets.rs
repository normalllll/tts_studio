//! The asset library: one folder per asset under the library root, holding
//! `asset.json` and the files it names. The format is the contract between
//! Studio and the engines, documented in docs/assets.md.

use crate::{
    api::problem::{Problem, ProblemCode},
    files::file_name,
    recording::{self, Range},
    settings,
};
use anyhow::{bail, ensure, Context, Result};
use serde::{Deserialize, Serialize};
use serde_json::{json, Map, Value};
use std::{
    collections::BTreeMap,
    fs,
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
    pub fn files(self) -> &'static [(&'static str, &'static str)] {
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

    /// The name of the file with the trained weights, or the audio.
    pub fn weights(self) -> &'static str {
        self.files()[0].1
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

impl Manifest {
    pub fn new(kind: AssetKind) -> Self {
        let mut source = Map::new();
        source.insert("tool".into(), json!("tts-studio"));
        Self {
            format: FORMAT,
            kind,
            name: String::new(),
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
            source,
        }
    }
}

/// What a file of a new asset is made from.
#[derive(Debug, Clone)]
pub enum Content {
    Copy(PathBuf),
    /// Part of an audio file, written as WAV.
    Recording(PathBuf, Range),
    Bytes(Vec<u8>),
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

pub fn is_wav(path: &Path) -> bool {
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

/// Adds a recording, or `range` of it, with its transcript to the library.
pub fn import_reference(
    root: &Path,
    source: &Path,
    range: Range,
    name: &str,
    text: &str,
    language: &str,
) -> Result<Asset> {
    let given = |value: &str| Some(value.trim().to_owned()).filter(|value| !value.is_empty());
    let mut manifest = Manifest::new(AssetKind::Reference);
    manifest.name = given(name).unwrap_or_else(|| {
        source
            .file_stem()
            .map(|name| name.to_string_lossy().into_owned())
            .unwrap_or_default()
    });
    manifest.text = given(text);
    manifest.language = given(language);
    manifest
        .source
        .insert("imported".into(), json!(file_name(source)));
    let files = [(
        Content::Recording(source.to_owned(), range),
        AssetKind::Reference.weights().to_owned(),
    )];
    publish(root, &manifest, &files)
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

/// Writes a new asset. The folder appears in the library only once it is
/// complete.
pub fn publish(root: &Path, manifest: &Manifest, files: &[(Content, String)]) -> Result<Asset> {
    ensure!(!manifest.name.trim().is_empty(), "enter a name");
    fs::create_dir_all(root)
        .with_context(|| format!("cannot create the asset library {}", root.display()))?;
    let staging = root.join(format!(".import-{:08x}", rand::random::<u32>()));
    fs::create_dir(&staging).with_context(|| format!("cannot write {}", root.display()))?;
    let write = || -> Result<Asset> {
        for (content, name) in files {
            let target = staging.join(name);
            match content {
                Content::Copy(from) => {
                    if !from.is_file() {
                        bail!(Problem::new(ProblemCode::MissingFile, file_name(from)));
                    }
                    fs::copy(from, target)
                        .with_context(|| format!("cannot copy {}", from.display()))?;
                }
                Content::Recording(from, range) => recording::write_wav(from, *range, &target)?,
                Content::Bytes(bytes) => fs::write(target, bytes)?,
            }
        }
        fs::write(
            staging.join(ASSET_FILE),
            serde_json::to_vec_pretty(manifest)?,
        )?;
        load(&staging)?;
        let directory = root.join(new_id(root, manifest.kind, &manifest.name));
        fs::rename(&staging, &directory)
            .with_context(|| format!("cannot write {}", directory.display()))?;
        load(&directory)
    };
    write().inspect_err(|_| {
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
    use crate::files::testing::Temp;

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

    fn reference(library: &Path, source: &Path, name: &str) -> Asset {
        import_reference(library, source, Range::default(), name, "", "").unwrap()
    }

    /// A Qwen3 voice whose files are placeholders.
    fn voice(library: &Path) -> Asset {
        let mut manifest = Manifest::new(AssetKind::Qwen3Voice);
        manifest.name = "Sherry".into();
        let files: Vec<_> = AssetKind::Qwen3Voice
            .files()
            .iter()
            .map(|(_, name)| (Content::Bytes(b"{}".to_vec()), (*name).to_owned()))
            .collect();
        publish(library, &manifest, &files).unwrap()
    }

    #[test]
    fn imports_reference_audio_with_transcript() {
        let temp = Temp::new();
        let library = temp.path("library");
        let source = wav(&temp, "清晨 clip.wav");
        let asset = import_reference(
            &library,
            &source,
            Range::default(),
            "晨读",
            " おはよう ",
            "ja",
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
    fn assets_of_the_same_name_get_their_own_folders() {
        let temp = Temp::new();
        let library = temp.path("library");
        assert_eq!(voice(&library).id, "Sherry");
        assert_eq!(voice(&library).id, "Sherry-2");
    }

    #[test]
    fn a_failed_import_leaves_nothing() {
        let temp = Temp::new();
        let library = temp.path("library");
        let text = temp.write("a.wav", "not audio");
        assert!(import_reference(&library, &text, Range::default(), "", "", "").is_err());
        let mut manifest = Manifest::new(AssetKind::Lora);
        manifest.name = "x".into();
        let missing = [(
            Content::Copy(temp.path("gone")),
            "adapter_model.safetensors".into(),
        )];
        let error = publish(&library, &manifest, &missing).unwrap_err();
        assert_eq!(Problem::from_error(error).code, ProblemCode::MissingFile);
        assert!(publish(&library, &manifest, &[]).is_err());
        assert_eq!(fs::read_dir(&library).unwrap().count(), 0);
    }

    #[test]
    fn lists_assets_and_reports_broken_folders() {
        let temp = Temp::new();
        let library = temp.path("library");
        reference(&library, &wav(&temp, "b.wav"), "b");
        reference(&library, &wav(&temp, "a.wav"), "a");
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
        let reference = reference(&library, &clip, "r");
        let voice = voice(&library);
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
        let asset = reference(&library, &wav(&temp, "a.wav"), "a");
        temp.write("library/plain/file.txt", "keep");
        assert!(delete(&library, "..").is_err());
        assert!(delete(&library, "plain").is_err());
        delete(&library, &asset.id).unwrap();
        assert!(!asset.directory.exists());
        assert!(temp.path("library/plain/file.txt").is_file());
    }
}
