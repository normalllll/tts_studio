//! Studio settings live in `<Studio root>/user/settings.json`. Relative paths
//! inside them resolve against the Studio root, see [`studio_dir`].

use anyhow::{ensure, Context, Result};
use serde::{Deserialize, Serialize};
use serde_json::{Map, Value};
use std::{
    collections::BTreeMap,
    ffi::OsString,
    net::IpAddr,
    path::{Path, PathBuf},
    sync::{OnceLock, RwLock},
};

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(default)]
pub struct GatewaySettings {
    pub host: String,
    pub port: u16,
    pub auto_start: bool,
}
impl Default for GatewaySettings {
    fn default() -> Self {
        Self {
            host: "127.0.0.1".into(),
            port: 9880,
            auto_start: true,
        }
    }
}

#[derive(Debug, Clone, Copy, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum EngineMode {
    #[default]
    Managed,
    External,
}

#[derive(Debug, Clone, Default, Serialize, Deserialize)]
#[serde(default)]
pub struct EngineConfig {
    pub mode: EngineMode,
    /// Base URL of an already running engine, used in external mode.
    pub url: String,
    pub auto_start: bool,
    /// A request for this engine while it is stopped starts it and waits for
    /// it to become ready.
    pub start_on_demand: bool,
    /// Startup setting values keyed by the manifest's setting keys.
    pub settings: Map<String, Value>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Preset {
    pub name: String,
    pub params: Map<String, Value>,
}

#[derive(Debug, Clone, Default, Serialize, Deserialize)]
#[serde(default)]
pub struct JianyingSettings {
    pub engine: Option<String>,
    pub params: Map<String, Value>,
    pub save_history: bool,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(default)]
pub struct StudioSettings {
    pub gateway: GatewaySettings,
    pub engine_dirs: Vec<String>,
    /// Engines allowed to run at once; 0 means no limit. Engines share one
    /// GPU, so the default is one.
    pub max_running_engines: u32,
    pub output_dir: String,
    /// Root of the asset library.
    pub asset_dir: String,
    pub engines: BTreeMap<String, EngineConfig>,
    pub presets: BTreeMap<String, Vec<Preset>>,
    pub jianying: JianyingSettings,
    /// Cut quiet lead-in and tail from every synthesis result.
    pub trim_silence: bool,
    /// Download source tried first; empty lets Studio choose.
    pub model_source: String,
}
impl Default for StudioSettings {
    fn default() -> Self {
        Self {
            gateway: GatewaySettings::default(),
            engine_dirs: vec!["engines".into()],
            max_running_engines: 1,
            output_dir: "user/outputs".into(),
            asset_dir: "library".into(),
            engines: BTreeMap::new(),
            presets: BTreeMap::new(),
            jianying: JianyingSettings {
                save_history: true,
                ..Default::default()
            },
            trim_silence: false,
            model_source: String::new(),
        }
    }
}

impl StudioSettings {
    pub fn validate(&self) -> Result<()> {
        self.gateway
            .host
            .parse::<IpAddr>()
            .context("gateway host must be an IP address")?;
        ensure!(
            !self.output_dir.trim().is_empty(),
            "output directory is empty"
        );
        ensure!(
            !self.asset_dir.trim().is_empty(),
            "asset directory is empty"
        );
        for (id, config) in &self.engines {
            if config.mode == EngineMode::External && !config.url.trim().is_empty() {
                ensure!(
                    config.url.starts_with("http://") || config.url.starts_with("https://"),
                    "{id}: external URL must start with http:// or https://"
                );
            }
        }
        Ok(())
    }
}

static STUDIO_DIR: OnceLock<PathBuf> = OnceLock::new();

/// The Studio root, decided once per process. The first of these wins: the
/// folder given to [`set_studio_dir`], the `TTS_STUDIO_DIR` variable, the
/// executable's folder if it holds `engines/`, and the current directory. A
/// packaged build matches on its executable; a development build, whose
/// executable lies elsewhere, falls back to the current directory.
pub fn studio_dir() -> PathBuf {
    STUDIO_DIR.get_or_init(|| find_studio_dir(None)).clone()
}

/// Overrides the Studio root. It must be called before anything asks for it.
pub fn set_studio_dir(dir: PathBuf) -> Result<()> {
    ensure!(
        STUDIO_DIR.set(find_studio_dir(Some(dir))).is_ok(),
        "the Studio folder is already in use"
    );
    Ok(())
}

fn find_studio_dir(explicit: Option<PathBuf>) -> PathBuf {
    choose_studio_dir(
        explicit,
        std::env::var_os("TTS_STUDIO_DIR"),
        std::env::current_exe().ok().as_deref(),
        &std::env::current_dir().unwrap_or_else(|_| PathBuf::from(".")),
    )
}

fn choose_studio_dir(
    explicit: Option<PathBuf>,
    variable: Option<OsString>,
    executable: Option<&Path>,
    current: &Path,
) -> PathBuf {
    let given = explicit.or_else(|| {
        variable
            .filter(|value| !value.is_empty())
            .map(PathBuf::from)
    });
    if let Some(dir) = given {
        return current.join(dir).components().collect();
    }
    executable
        .and_then(Path::parent)
        .filter(|dir| dir.join("engines").is_dir())
        .unwrap_or(current)
        .to_path_buf()
}
/// Settings paths may use `/`; rebuilding them from their components gives
/// native separators, which Explorer and other Windows tools require.
pub fn resolve(value: &str) -> PathBuf {
    let path: PathBuf = Path::new(value).components().collect();
    if path.is_absolute() {
        path
    } else {
        studio_dir().join(path)
    }
}
pub fn settings_path() -> PathBuf {
    studio_dir().join("user").join("settings.json")
}
/// An engine program that Studio also runs by itself.
pub fn engine_program(name: &str) -> PathBuf {
    let file = format!("{name}{}", std::env::consts::EXE_SUFFIX);
    studio_dir().join("bin").join("engines").join(file)
}
pub fn sdk_dir() -> PathBuf {
    studio_dir().join("sdk").join("python")
}

struct Store {
    settings: StudioSettings,
    load_error: Option<String>,
}
fn store() -> &'static RwLock<Store> {
    static STORE: OnceLock<RwLock<Store>> = OnceLock::new();
    STORE.get_or_init(|| {
        let path = settings_path();
        let (settings, load_error) = match std::fs::read(&path) {
            Ok(bytes) => match serde_json::from_slice::<StudioSettings>(&bytes) {
                Ok(settings) => (settings, None),
                Err(error) => (
                    StudioSettings::default(),
                    Some(format!("{}: {error}", path.display())),
                ),
            },
            Err(error) if error.kind() == std::io::ErrorKind::NotFound => {
                (StudioSettings::default(), None)
            }
            Err(error) => (
                StudioSettings::default(),
                Some(format!("{}: {error}", path.display())),
            ),
        };
        RwLock::new(Store {
            settings,
            load_error,
        })
    })
}

pub fn current() -> StudioSettings {
    store().read().unwrap().settings.clone()
}
pub fn load_error() -> Option<String> {
    store().read().unwrap().load_error.clone()
}

/// Validates and atomically persists the full settings document. A broken
/// file is only replaced by an explicit save.
pub fn save(settings: StudioSettings) -> Result<()> {
    let mut guard = store().write().unwrap();
    write(&mut guard, settings)
}

/// Applies `change` to the latest settings under the store lock, so
/// concurrent partial updates cannot drop each other's changes.
pub fn update(change: impl FnOnce(&mut StudioSettings)) -> Result<StudioSettings> {
    let mut guard = store().write().unwrap();
    let mut settings = guard.settings.clone();
    change(&mut settings);
    write(&mut guard, settings.clone())?;
    Ok(settings)
}

fn write(guard: &mut Store, settings: StudioSettings) -> Result<()> {
    settings.validate()?;
    let path = settings_path();
    std::fs::create_dir_all(path.parent().unwrap()).context("cannot create user directory")?;
    let temp = path.with_extension("json.tmp");
    std::fs::write(&temp, serde_json::to_vec_pretty(&settings)?)
        .with_context(|| format!("cannot write {}", temp.display()))?;
    std::fs::rename(&temp, &path).with_context(|| format!("cannot replace {}", path.display()))?;
    guard.settings = settings;
    guard.load_error = None;
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn resolve_uses_native_separators() {
        let path = resolve("user/outputs");
        assert!(path.is_absolute());
        assert!(path.ends_with(Path::new("user").join("outputs")));
        #[cfg(windows)]
        assert!(!path.to_string_lossy().contains('/'));
    }

    #[test]
    fn studio_dir_follows_the_resolution_order() {
        let root = std::env::temp_dir().join(format!("tts-root-{:016x}", rand::random::<u64>()));
        let packaged = root.join("packaged");
        let bare = root.join("target").join("debug");
        let current = root.join("current");
        std::fs::create_dir_all(packaged.join("engines")).unwrap();
        std::fs::create_dir_all(&bare).unwrap();
        let exe = packaged.join("studio.exe");
        let flag = root.join("flag");
        let variable = root.join("variable");
        let choose = |explicit: Option<&PathBuf>, variable: Option<&Path>, exe: Option<&Path>| {
            choose_studio_dir(
                explicit.cloned(),
                variable.map(|value| value.as_os_str().to_owned()),
                exe,
                &current,
            )
        };

        assert_eq!(choose(Some(&flag), Some(&variable), Some(&exe)), flag);
        assert_eq!(choose(None, Some(&variable), Some(&exe)), variable);
        assert_eq!(choose(None, Some(Path::new("")), Some(&exe)), packaged);
        assert_eq!(choose(None, None, Some(&exe)), packaged);
        assert_eq!(choose(None, None, Some(&bare.join("studio.exe"))), current);
        assert_eq!(choose(None, None, None), current);
        assert_eq!(
            choose(Some(&PathBuf::from("flag")), None, None),
            current.join("flag")
        );
        std::fs::remove_dir_all(root).unwrap();
    }
}
