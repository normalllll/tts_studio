//! What `GET /engines` reports per engine, the base-model filter of
//! `GET /assets?engine=`, and how an engine's 4xx rejection reaches a client.

mod common;

use common::{
    assert_error_shape, block_on, post_json, setup_with, Cases, EngineDef, FakeOptions, Library,
    Studio,
};
use serde_json::{json, Value};
use std::collections::BTreeSet;

const MATCHING: &str = "model-match";
const OTHER: &str = "model-other";
const SILENT: &str = "model-none";
const STRICT: &str = "strict";

fn ids(body: &Value) -> BTreeSet<String> {
    body["assets"]
        .as_array()
        .unwrap_or_else(|| panic!("no assets array: {body}"))
        .iter()
        .map(|a| a["id"].as_str().unwrap().to_owned())
        .collect()
}

fn set(items: &[&str]) -> BTreeSet<String> {
    items.iter().map(|s| (*s).to_owned()).collect()
}

fn def(id: &'static str) -> EngineDef {
    EngineDef {
        id,
        fail: None,
        start_on_demand: false,
    }
}

/// A `qwen3_voice` asset that records no base model.
fn add_modelless_voice(s: &Studio) {
    let folder = s.asset_dir("voice2");
    std::fs::create_dir_all(&folder).unwrap();
    for name in [
        "adapter_model.safetensors",
        "adapter_config.json",
        "speaker_embedding.safetensors",
        "tts_config.json",
    ] {
        std::fs::write(folder.join(name), "{}").unwrap();
    }
    std::fs::write(
        folder.join("asset.json"),
        json!({
            "format": 1, "kind": "qwen3_voice", "name": "Voice Two", "family": "qwen3_tts",
            "files": {
                "adapter": "adapter_model.safetensors",
                "adapter_config": "adapter_config.json",
                "speaker_embedding": "speaker_embedding.safetensors",
                "tts_config": "tts_config.json"
            }
        })
        .to_string(),
    )
    .unwrap();
}

#[test]
fn engine_listing_asset_filter_and_rejections() {
    block_on(async {
        let studio = setup_with(
            &[def(MATCHING), def(OTHER), def(SILENT), def(STRICT)],
            4,
            0,
            Library::Two,
            &[
                (
                    MATCHING,
                    FakeOptions {
                        model: Some("qwen3-tts-12hz-1.7b-base"),
                        languages: Some(&["zh", "en"]),
                        ..Default::default()
                    },
                ),
                (
                    OTHER,
                    FakeOptions {
                        model: Some("qwen3-tts-12hz-0.6b-base"),
                        ..Default::default()
                    },
                ),
                (
                    STRICT,
                    FakeOptions {
                        reject_synthesis: true,
                        ..Default::default()
                    },
                ),
            ],
        )
        .await;
        add_modelless_voice(&studio);
        let mut cases = Cases::default();

        cases
            .run(
                "engines_list_the_declared_languages_while_stopped",
                &studio,
                |s: Studio| async move {
                    let (status, body) = s.get("/engines").await;
                    assert_eq!(status, 200, "{body}");
                    let list = body["engines"].as_array().unwrap();
                    let find = |id: &str| list.iter().find(|e| e["id"] == id).unwrap();
                    assert_eq!(find(MATCHING)["ready"], false);
                    assert_eq!(find(MATCHING)["languages"], json!(["zh", "en"]));
                    assert!(find(OTHER)["languages"].is_null());
                },
            )
            .await;

        cases
            .run(
                "assets_for_an_engine_exclude_other_base_models",
                &studio,
                |s: Studio| async move {
                    for id in [MATCHING, OTHER, SILENT] {
                        let (status, body) = s.post(&format!("/engines/{id}/start")).await;
                        assert_eq!(status, 200, "{body}");
                    }
                    let (_, body) = s.get(&format!("/assets?engine={MATCHING}")).await;
                    assert_eq!(ids(&body), set(&["voice1", "voice2"]), "{body}");
                    let (_, body) = s.get(&format!("/assets?engine={OTHER}")).await;
                    assert_eq!(ids(&body), set(&["voice2"]), "{body}");
                    let (_, body) = s.get(&format!("/assets?engine={SILENT}")).await;
                    assert_eq!(ids(&body), set(&["voice1", "voice2"]), "{body}");
                    let (_, body) = s.get("/assets").await;
                    assert_eq!(ids(&body), set(&["voice1", "voice2", "lora1"]), "{body}");
                },
            )
            .await;

        cases
            .run(
                "an_engine_rejection_is_reported_without_its_status",
                &studio,
                |s: Studio| async move {
                    let (status, _) = s.post(&format!("/engines/{STRICT}/start")).await;
                    assert_eq!(status, 200);
                    let (status, body) = post_json(
                        &s.url("/tts"),
                        Some(json!({"engine": STRICT, "text": "hello"})),
                    )
                    .await;
                    assert_eq!(status, 422, "{body}");
                    let message = assert_error_shape(&body);
                    assert!(
                        message.contains("the text has no speakable content"),
                        "{message}"
                    );
                    assert!(
                        message.contains("the engine rejected the request"),
                        "{message}"
                    );
                    assert!(!message.contains("400"), "{message}");
                },
            )
            .await;

        studio.teardown().await;
        cases.finish();
    });
}
