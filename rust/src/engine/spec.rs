//! Parameter declarations shared by engine manifests (startup settings) and
//! `GET /describe` (synthesis parameters). The JSON shape is the plugin
//! contract documented in docs/engine-protocol.md; the UI renders forms from it
//! and the host validates every value set against it before an engine sees it.

use crate::assets::{self, AssetKind};
use anyhow::{bail, ensure, Context, Result};
use serde::{Deserialize, Serialize};
use serde_json::{Map, Value};
use std::collections::BTreeMap;

/// Plain text, or text keyed by language tag (`zh`, `en`, `ja`, ...).
#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(untagged)]
pub enum LocalizedText {
    Plain(String),
    Localized(BTreeMap<String, String>),
}

impl LocalizedText {
    pub fn text(&self) -> String {
        match self {
            Self::Plain(text) => text.clone(),
            Self::Localized(map) => ["en", "zh"]
                .iter()
                .find_map(|tag| map.get(*tag))
                .or_else(|| map.values().next())
                .cloned()
                .unwrap_or_default(),
        }
    }
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Choice {
    pub value: Value,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub label: Option<LocalizedText>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub comment: Option<LocalizedText>,
    /// Local audio file the UI can play as a preview of this option.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub audio: Option<String>,
    /// The option is offered only while these conditions hold, with the same
    /// rules as a parameter's `visible_when`.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub visible_when: Option<BTreeMap<String, Value>>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(tag = "type", rename_all = "snake_case")]
pub enum ParamKind {
    Int {
        #[serde(default, skip_serializing_if = "Option::is_none")]
        min: Option<i64>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        max: Option<i64>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        step: Option<i64>,
    },
    Float {
        #[serde(default, skip_serializing_if = "Option::is_none")]
        min: Option<f64>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        max: Option<f64>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        step: Option<f64>,
    },
    Bool,
    String {
        #[serde(default)]
        multiline: bool,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        max_length: Option<usize>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        placeholder: Option<LocalizedText>,
        /// Values offered as one-click insertions (for example voice-design tags).
        #[serde(default, skip_serializing_if = "Vec::is_empty")]
        suggestions: Vec<Choice>,
    },
    Enum {
        options: Vec<Choice>,
    },
    /// A local file path. `kind: "audio"` lets the UI offer playback.
    File {
        #[serde(default, skip_serializing_if = "Vec::is_empty")]
        extensions: Vec<String>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        kind: Option<String>,
    },
    Directory,
    /// A folder of the asset library, or a WAV file where reference audio is
    /// accepted.
    Asset {
        kinds: Vec<String>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        family: Option<String>,
    },
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ParamSpec {
    pub key: String,
    #[serde(flatten)]
    pub kind: ParamKind,
    #[serde(default)]
    pub default: Value,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub label: Option<LocalizedText>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub comment: Option<LocalizedText>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub group: Option<String>,
    #[serde(default)]
    pub advanced: bool,
    /// `null` is a valid value meaning "let the engine decide".
    #[serde(default)]
    pub nullable: bool,
    #[serde(default)]
    pub required: bool,
    /// Omit inactive conditional inputs from requests and history. Opt-in for
    /// compatibility with engines that still read hidden values.
    #[serde(default, skip_serializing_if = "is_false")]
    pub omit_when_hidden: bool,
    /// Show the field only while every listed key holds one of the given values.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub visible_when: Option<BTreeMap<String, Value>>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ParamGroup {
    pub key: String,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub label: Option<LocalizedText>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub comment: Option<LocalizedText>,
}

pub fn check_specs(specs: &[ParamSpec]) -> Result<()> {
    let mut keys = std::collections::HashSet::new();
    for spec in specs {
        ensure!(!spec.key.is_empty(), "parameter key is empty");
        ensure!(
            keys.insert(&spec.key),
            "duplicate parameter key {}",
            spec.key
        );
        if let ParamKind::Enum { options } = &spec.kind {
            ensure!(!options.is_empty(), "enum {} has no options", spec.key);
        }
        if let ParamKind::Asset { kinds, .. } = &spec.kind {
            ensure!(!kinds.is_empty(), "asset {} accepts no kinds", spec.key);
            for kind in kinds {
                AssetKind::parse(kind).with_context(|| format!("asset {}", spec.key))?;
            }
        }
        if !spec.default.is_null() || !spec.nullable && !spec.required {
            check_value(spec, &spec.default)
                .map(|_| ())
                .with_context(|| format!("default of {} is invalid", spec.key))?;
        }
    }
    Ok(())
}

fn visible(spec: &ParamSpec, values: &Map<String, Value>) -> bool {
    conditions_hold(spec.visible_when.as_ref(), values)
}

fn conditions_hold(
    conditions: Option<&BTreeMap<String, Value>>,
    values: &Map<String, Value>,
) -> bool {
    conditions.is_none_or(|conditions| {
        conditions
            .iter()
            .all(|(key, expected)| condition_matches(key, expected, values))
    })
}

fn condition_matches(key: &str, expected: &Value, values: &Map<String, Value>) -> bool {
    if key == "$or" {
        return expected.as_array().is_some_and(|choices| {
            choices.iter().any(|choice| {
                choice.as_object().is_some_and(|group| {
                    group
                        .iter()
                        .all(|(key, value)| condition_matches(key, value, values))
                })
            })
        });
    }
    let actual = values.get(key).unwrap_or(&Value::Null);
    match expected {
        Value::Array(options) => options.contains(actual),
        Value::Object(map) if map.contains_key("not") => !actual.is_null() && actual != &map["not"],
        other => other == actual,
    }
}

fn is_false(value: &bool) -> bool {
    !*value
}

/// Rejects parameters the engine does not declare, naming those it does.
pub fn reject_undeclared(specs: &[ParamSpec], input: &Map<String, Value>) -> Result<()> {
    if let Some(key) = input
        .keys()
        .find(|key| !specs.iter().any(|spec| spec.key == **key))
    {
        let declared: Vec<_> = specs.iter().map(|spec| spec.key.as_str()).collect();
        bail!(
            "unknown parameter '{key}'; available: {}",
            declared.join(", ")
        );
    }
    Ok(())
}

/// Fills defaults, drops unknown keys and rejects values outside the declared
/// type or range. Hidden fields keep their value but are not required.
pub fn normalize(specs: &[ParamSpec], input: &Map<String, Value>) -> Result<Map<String, Value>> {
    let mut values = Map::new();
    for spec in specs {
        let value = input
            .get(&spec.key)
            .cloned()
            .unwrap_or_else(|| spec.default.clone());
        values.insert(spec.key.clone(), value);
    }
    let mut omitted = Vec::new();
    for spec in specs {
        let shown = visible(spec, &values);
        if !shown && spec.omit_when_hidden {
            omitted.push(&spec.key);
            continue;
        }
        let value = &values[&spec.key];
        if value.is_null() {
            ensure!(
                spec.nullable || !spec.required || !shown,
                "{} is required",
                display_name(spec)
            );
            continue;
        }
        let checked = check_value(spec, value).with_context(|| display_name(spec))?;
        if let (true, ParamKind::Enum { options }) = (shown, &spec.kind) {
            let option = options.iter().find(|o| o.value == checked);
            ensure!(
                option.is_some_and(|o| conditions_hold(o.visible_when.as_ref(), &values)),
                "{}: this option is not available under the current settings",
                display_name(spec)
            );
        }
        let blank = checked.as_str().is_some_and(|s| s.trim().is_empty());
        if spec.required && shown && blank {
            bail!("{} is required", display_name(spec));
        }
        if let (true, false, ParamKind::Asset { kinds, family }, Some(path)) =
            (shown, blank, &spec.kind, checked.as_str())
        {
            assets::check_value(path, kinds, family.as_deref())
                .with_context(|| display_name(spec))?;
        }
        values.insert(spec.key.clone(), checked);
    }
    for key in omitted {
        values.remove(key);
    }
    Ok(values)
}

fn display_name(spec: &ParamSpec) -> String {
    spec.label
        .as_ref()
        .map(LocalizedText::text)
        .unwrap_or_else(|| spec.key.clone())
}

/// Returns the value in canonical form (integral floats become integers).
fn check_value(spec: &ParamSpec, value: &Value) -> Result<Value> {
    if value.is_null() {
        ensure!(spec.nullable || !spec.required, "must not be empty");
        return Ok(Value::Null);
    }
    match &spec.kind {
        ParamKind::Int { min, max, .. } => {
            let number = value
                .as_i64()
                .or_else(|| {
                    value
                        .as_f64()
                        .filter(|f| f.fract() == 0.0)
                        .map(|f| f as i64)
                })
                .context("expected an integer")?;
            ensure!(
                min.is_none_or(|m| number >= m),
                "must be at least {}",
                min.unwrap()
            );
            ensure!(
                max.is_none_or(|m| number <= m),
                "must be at most {}",
                max.unwrap()
            );
            return Ok(Value::from(number));
        }
        ParamKind::Float { min, max, .. } => {
            let number = value.as_f64().context("expected a number")?;
            ensure!(number.is_finite(), "expected a finite number");
            ensure!(
                min.is_none_or(|m| number >= m),
                "must be at least {}",
                min.unwrap()
            );
            ensure!(
                max.is_none_or(|m| number <= m),
                "must be at most {}",
                max.unwrap()
            );
        }
        ParamKind::Bool => {
            ensure!(value.is_boolean(), "expected a boolean");
        }
        ParamKind::String { max_length, .. } => {
            let text = value.as_str().context("expected text")?;
            ensure!(
                max_length.is_none_or(|m| text.chars().count() <= m),
                "longer than {} characters",
                max_length.unwrap()
            );
        }
        ParamKind::Enum { options } => {
            ensure!(
                options.iter().any(|option| &option.value == value),
                "{value} is not one of the options"
            );
        }
        ParamKind::File { .. } | ParamKind::Directory | ParamKind::Asset { .. } => {
            ensure!(value.is_string(), "expected a path");
        }
    }
    Ok(value.clone())
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;

    fn specs() -> Vec<ParamSpec> {
        serde_json::from_value(json!([
            {"key":"mode","type":"enum","default":"clone","options":[{"value":"clone"},{"value":"design"}]},
            {"key":"ref_audio","type":"file","kind":"audio","default":"","required":true,"visible_when":{"mode":"clone"}},
            {"key":"steps","type":"int","default":32,"min":1,"max":64},
            {"key":"speed","type":"float","default":null,"nullable":true,"min":0.5,"max":2.0}
        ]))
        .unwrap()
    }

    #[test]
    fn semantic_reference_is_explicit_and_hidden_values_are_omitted() {
        let specs: Vec<ParamSpec> = serde_json::from_value(json!([
            {"key":"lora","type":"string","default":""},
            {"key":"semantic_reference","type":"bool","default":false,
             "visible_when":{"lora":{"not":""}}, "omit_when_hidden":true},
            {"key":"reference","type":"string","required":true,"default":"",
             "visible_when":{"$or":[{"lora":""},{"semantic_reference":true}]},"omit_when_hidden":true}
        ])).unwrap();
        let run = |input: Value| normalize(&specs, input.as_object().unwrap());
        assert!(run(json!({})).is_err());
        assert!(run(json!({"lora":"x","semantic_reference":true})).is_err());
        assert_eq!(
            run(json!({"lora":"x","reference":"old"}))
                .unwrap()
                .get("reference"),
            None
        );
        assert_eq!(
            run(json!({"lora":"x","semantic_reference":true,"reference":"a"})).unwrap()
                ["reference"],
            "a"
        );
        assert_eq!(
            run(json!({"reference":"b"}))
                .unwrap()
                .get("semantic_reference"),
            None
        );
    }

    #[test]
    fn fills_defaults_and_drops_unknown_keys() {
        let specs = specs();
        check_specs(&specs).unwrap();
        let values = normalize(
            &specs,
            json!({"mode":"design","unknown":1}).as_object().unwrap(),
        )
        .unwrap();
        assert_eq!(values["steps"], 32);
        assert!(values["speed"].is_null());
        assert!(!values.contains_key("unknown"));
    }

    #[test]
    fn requires_visible_fields_only() {
        let specs = specs();
        let error = normalize(&specs, &Map::new()).unwrap_err();
        assert!(format!("{error:#}").contains("ref_audio"));
        normalize(&specs, json!({"mode":"design"}).as_object().unwrap()).unwrap();
    }

    #[test]
    fn rejects_out_of_range_and_wrong_types() {
        let specs = specs();
        let base = json!({"mode":"design"});
        for (key, value) in [
            ("steps", json!(65)),
            ("steps", json!("x")),
            ("speed", json!(3.0)),
            ("mode", json!("other")),
        ] {
            let mut input = base.as_object().unwrap().clone();
            input.insert(key.into(), value);
            assert!(
                normalize(&specs, &input).is_err(),
                "{key} should be rejected"
            );
        }
    }

    #[test]
    fn enforces_option_conditions() {
        let specs: Vec<ParamSpec> = serde_json::from_value(json!([
            {"key":"speaker","type":"enum","default":"a","options":[{"value":"a"},{"value":"b"}]},
            {"key":"clip","type":"enum","default":"auto","options":[
                {"value":"auto"},
                {"value":"a1","visible_when":{"speaker":"a"}},
                {"value":"b1","visible_when":{"speaker":["b"]}}
            ]}
        ]))
        .unwrap();
        check_specs(&specs).unwrap();
        normalize(
            &specs,
            json!({"speaker":"a","clip":"a1"}).as_object().unwrap(),
        )
        .unwrap();
        normalize(
            &specs,
            json!({"speaker":"b","clip":"auto"}).as_object().unwrap(),
        )
        .unwrap();
        assert!(normalize(
            &specs,
            json!({"speaker":"b","clip":"a1"}).as_object().unwrap()
        )
        .is_err());
    }

    #[test]
    fn validates_shown_asset_values() {
        let specs: Vec<ParamSpec> = serde_json::from_value(json!([
            {"key":"lora","type":"asset","kinds":["qwen3_lora"],"family":"qwen3_tts","default":""},
            {"key":"reference","type":"asset","kinds":["reference"],"default":"","required":true,
             "visible_when":{"lora":""}}
        ]))
        .unwrap();
        check_specs(&specs).unwrap();
        let missing = std::env::temp_dir().join("tts-studio-no-such-asset");
        let missing = missing.to_str().unwrap();
        let error = normalize(&specs, &Map::new()).unwrap_err();
        assert!(format!("{error:#}").contains("reference"));
        let error =
            normalize(&specs, json!({"reference": missing}).as_object().unwrap()).unwrap_err();
        assert!(format!("{error:#}").contains("asset not found"));
        // A hidden asset field is not checked against the disk.
        let wav = std::env::temp_dir().join("tts-studio-spec-reference.wav");
        std::fs::write(&wav, "RIFF").unwrap();
        let values = normalize(
            &specs,
            json!({"reference": wav.to_str().unwrap()})
                .as_object()
                .unwrap(),
        );
        std::fs::remove_file(&wav).unwrap();
        values.unwrap();
        let unknown: Vec<ParamSpec> = serde_json::from_value(json!([
            {"key":"lora","type":"asset","kinds":["checkpoint"],"default":""}
        ]))
        .unwrap();
        assert!(check_specs(&unknown).is_err());
    }

    #[test]
    fn bundled_parameter_files_parse() {
        let engines = std::path::Path::new(env!("CARGO_MANIFEST_DIR")).join("../engines");
        for engine in ["qwen3tts", "irodori", "irodori-v5", "indextts"] {
            let path = engines.join(engine).join("params.json");
            let description: Value = serde_json::from_slice(&std::fs::read(path).unwrap()).unwrap();
            let mut specs: Vec<ParamSpec> =
                serde_json::from_value(description["params"].clone()).unwrap();
            // Some option lists are filled in by the engine from its model.
            specs.retain(|s| !matches!(&s.kind, ParamKind::Enum { options } if options.is_empty()));
            check_specs(&specs).unwrap();
        }
    }

    #[test]
    fn accepts_integral_floats_for_int() {
        let specs = specs();
        let values = normalize(
            &specs,
            json!({"mode":"design","steps":16.0}).as_object().unwrap(),
        )
        .unwrap();
        assert_eq!(values["steps"], json!(16));
    }
}
