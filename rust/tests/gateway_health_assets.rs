//! `GET /health` and `GET /assets` against a running gateway with one ready
//! fake engine and a two-asset library.
//!
//! New public items expected from the crate (see `common/mod.rs`):
//!   `pub async fn tts_studio_core::headless::start_gateway() -> anyhow::Result<String>`
//!   `pub async fn tts_studio_core::headless::stop_gateway()`

mod common;

use common::{assert_error_shape, block_on, norm, setup, Cases, EngineDef, Library, Studio};
use serde_json::{json, Value};
use std::collections::BTreeSet;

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

fn find<'a>(body: &'a Value, id: &str) -> &'a Value {
    body["assets"]
        .as_array()
        .unwrap()
        .iter()
        .find(|a| a["id"] == id)
        .unwrap_or_else(|| panic!("asset {id} missing: {body}"))
}

fn absent_or_null(value: &Value, key: &str) {
    assert!(
        value.get(key).is_none_or(Value::is_null),
        "{key} should be omitted or null: {value}"
    );
}

#[test]
fn gateway_health_and_assets() {
    block_on(async {
        let studio = setup(
            &[EngineDef {
                id: "fake-tts",
                fail: None,
                start_on_demand: true,
            }],
            1,
            0,
            Library::Two,
        )
        .await;
        // A synthesis request starts the engine on demand, so the engine is
        // ready (and its parameter declaration known) before the cases run.
        let (status, _) = common::post_json(
            &studio.url("/tts"),
            Some(json!({"engine": "fake-tts", "text": "hello"})),
        )
        .await;
        assert_eq!(status, 200, "warm-up synthesis failed");

        let mut cases = Cases::default();

        cases
            .run(
                "health_reports_status_and_crate_version",
                &studio,
                |s: Studio| async move {
                    let (status, body) = s.get("/health").await;
                    assert_eq!(status, 200);
                    assert_eq!(
                        body,
                        json!({"status": "ok", "version": env!("CARGO_PKG_VERSION")})
                    );
                },
            )
            .await;

        cases
            .run(
                "engines_endpoint_still_lists_the_engine",
                &studio,
                |s: Studio| async move {
                    let (status, body) = s.get("/engines").await;
                    assert_eq!(status, 200);
                    let engine = &body["engines"][0];
                    assert_eq!(engine["id"], "fake-tts");
                    assert_eq!(engine["ready"], true);
                    assert!(engine["describe"]["params"].is_array());
                },
            )
            .await;

        cases
            .run(
                "assets_unfiltered_lists_every_asset",
                &studio,
                |s: Studio| async move {
                    let (status, body) = s.get("/assets").await;
                    assert_eq!(status, 200);
                    assert_eq!(ids(&body), set(&["voice1", "lora1"]));
                    assert_eq!(body["assets"].as_array().unwrap().len(), 2);
                },
            )
            .await;

        cases
            .run(
                "asset_entries_carry_manifest_fields_and_absolute_path",
                &studio,
                |s: Studio| async move {
                    let (_, body) = s.get("/assets").await;
                    let voice = find(&body, "voice1");
                    assert_eq!(voice["kind"], "qwen3_voice");
                    assert_eq!(voice["name"], "Voice One");
                    assert_eq!(voice["family"], "qwen3_tts");
                    assert_eq!(voice["base_model"], "qwen3-tts-12hz-1.7b-base");
                    assert_eq!(voice["language"], "zh");
                    absent_or_null(voice, "description");
                    let path = voice["path"].as_str().expect("path");
                    assert!(std::path::Path::new(path).is_absolute(), "{path}");
                    assert_eq!(norm(path), norm(s.asset_dir("voice1")));
                    assert!(std::path::Path::new(path).join("asset.json").is_file());

                    let lora = find(&body, "lora1");
                    assert_eq!(lora["kind"], "lora");
                    assert_eq!(lora["family"], "irodori_tts");
                    assert_eq!(lora["base_model"], "irodori-v4.1-small");
                    absent_or_null(lora, "language");
                    absent_or_null(lora, "description");
                    assert_eq!(
                        norm(lora["path"].as_str().unwrap()),
                        norm(s.asset_dir("lora1"))
                    );
                },
            )
            .await;

        cases
            .run(
                "assets_for_an_engine_keep_only_compatible_ones",
                &studio,
                |s: Studio| async move {
                    let (status, body) = s.get("/assets?engine=fake-tts").await;
                    assert_eq!(status, 200);
                    assert_eq!(ids(&body), set(&["voice1"]));
                },
            )
            .await;

        cases
            .run("assets_filtered_by_kind", &studio, |s: Studio| async move {
                for (kind, expected) in [
                    ("lora", set(&["lora1"])),
                    ("qwen3_voice", set(&["voice1"])),
                    ("reference", set(&[])),
                ] {
                    let (status, body) = s.get(&format!("/assets?kind={kind}")).await;
                    assert_eq!(status, 200, "{kind}");
                    assert_eq!(ids(&body), expected, "{kind}");
                }
            })
            .await;

        cases
            .run(
                "engine_and_kind_filters_combine",
                &studio,
                |s: Studio| async move {
                    let (_, body) = s.get("/assets?engine=fake-tts&kind=qwen3_voice").await;
                    assert_eq!(ids(&body), set(&["voice1"]));
                    let (status, body) = s.get("/assets?engine=fake-tts&kind=lora").await;
                    assert_eq!(status, 200);
                    assert_eq!(body, json!({"assets": []}));
                },
            )
            .await;

        cases
            .run(
                "assets_for_an_unknown_engine_is_404",
                &studio,
                |s: Studio| async move {
                    let (status, body) = s.get("/assets?engine=no-such-engine").await;
                    assert_eq!(status, 404);
                    assert_error_shape(&body);
                },
            )
            .await;

        studio.teardown().await;
        cases.finish();
    });
}
