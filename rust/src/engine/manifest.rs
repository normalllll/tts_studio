use super::spec::{check_specs, LocalizedText, ParamGroup, ParamSpec};
use anyhow::{ensure, Context, Result};
use serde::{Deserialize, Serialize};
use std::{
    collections::BTreeMap,
    path::{Path, PathBuf},
};

pub const MANIFEST_FILE: &str = "engine.json";
pub const PROTOCOL_VERSION: u32 = 1;

/// How the host starts a managed engine. Strings may contain placeholders:
/// `${engine_dir}`, `${studio_dir}`, `${port}` and `${setting.<key>}` for any
/// startup setting. `${sdk_dir}` is the engine's folder once it has the SDK.
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Launch {
    pub command: String,
    #[serde(default)]
    pub args: Vec<String>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub cwd: Option<String>,
    #[serde(default)]
    pub env: BTreeMap<String, String>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Manifest {
    pub protocol: u32,
    pub id: String,
    pub name: String,
    #[serde(default)]
    pub version: String,
    /// Lower-case ISO 639-1 codes of the languages the engine speaks.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub languages: Option<Vec<String>>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub description: Option<LocalizedText>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub homepage: Option<String>,
    /// Absent for engines that only run as an external service.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub launch: Option<Launch>,
    #[serde(default = "default_startup_timeout")]
    pub startup_timeout_secs: u64,
    #[serde(default)]
    pub setting_groups: Vec<ParamGroup>,
    /// Startup settings, applied when the engine process starts.
    #[serde(default)]
    pub settings: Vec<ParamSpec>,
}

fn default_startup_timeout() -> u64 {
    600
}

#[derive(Debug, Clone)]
pub struct InstalledEngine {
    pub manifest: Manifest,
    pub directory: PathBuf,
}

pub fn load(directory: &Path) -> Result<InstalledEngine> {
    let path = directory.join(MANIFEST_FILE);
    let bytes = std::fs::read(&path).with_context(|| format!("cannot read {}", path.display()))?;
    let manifest: Manifest =
        serde_json::from_slice(&bytes).with_context(|| format!("invalid {}", path.display()))?;
    ensure!(
        manifest.protocol == PROTOCOL_VERSION,
        "{} uses protocol {}, this Studio supports {PROTOCOL_VERSION}",
        manifest.id,
        manifest.protocol
    );
    ensure!(
        !manifest.id.is_empty()
            && manifest
                .id
                .chars()
                .all(|c| c.is_ascii_alphanumeric() || c == '-' || c == '_'),
        "engine id must use ASCII letters, digits, '-' or '_'"
    );
    check_specs(&manifest.settings).with_context(|| format!("settings of {}", manifest.id))?;
    Ok(InstalledEngine {
        manifest,
        directory: directory.to_owned(),
    })
}

/// Scans each root for `<root>/<engine>/engine.json`. Broken manifests are
/// reported instead of hiding the other engines.
pub fn discover(roots: &[PathBuf]) -> (Vec<InstalledEngine>, Vec<String>) {
    let mut engines: Vec<InstalledEngine> = Vec::new();
    let mut problems = Vec::new();
    for root in roots {
        let Ok(entries) = std::fs::read_dir(root) else {
            continue;
        };
        let mut directories: Vec<_> = entries
            .flatten()
            .map(|entry| entry.path())
            .filter(|path| path.join(MANIFEST_FILE).is_file())
            .collect();
        directories.sort();
        for directory in directories {
            match load(&directory) {
                Ok(engine) if engines.iter().any(|e| e.manifest.id == engine.manifest.id) => {
                    problems.push(format!(
                        "{}: duplicate engine id {}",
                        directory.display(),
                        engine.manifest.id
                    ));
                }
                Ok(engine) => engines.push(engine),
                Err(error) => problems.push(format!("{error:#}")),
            }
        }
    }
    (engines, problems)
}

#[cfg(test)]
mod tests {
    #[test]
    fn bundled_manifests_load() {
        let root = std::path::Path::new(env!("CARGO_MANIFEST_DIR")).join("../engines");
        let (engines, problems) = super::discover(&[root]);
        assert!(problems.is_empty(), "{problems:?}");
        assert!(engines.iter().any(|e| e.manifest.id == "indextts"));
    }
}
