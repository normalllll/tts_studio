//! `GET /assets` with an empty library folder.
//!
//! New public items expected from the crate (see `common/mod.rs`):
//!   `pub async fn tts_studio_core::headless::start_gateway() -> anyhow::Result<String>`
//!   `pub async fn tts_studio_core::headless::stop_gateway()`

mod common;

use common::{assert_error_shape, block_on, setup, Cases, EngineDef, Library, Studio};
use serde_json::json;

#[test]
fn gateway_assets_with_an_empty_library() {
    block_on(async {
        let studio = setup(
            &[EngineDef {
                id: "fake-tts",
                fail: None,
                start_on_demand: true,
            }],
            1,
            0,
            Library::Empty,
        )
        .await;
        let (status, _) = common::post_json(
            &studio.url("/tts"),
            Some(json!({"engine": "fake-tts", "text": "hello"})),
        )
        .await;
        assert_eq!(status, 200, "warm-up synthesis failed");

        let mut cases = Cases::default();

        cases
            .run(
                "empty_library_returns_an_empty_list",
                &studio,
                |s: Studio| async move {
                    let (status, body) = s.get("/assets").await;
                    assert_eq!(status, 200);
                    assert_eq!(body, json!({"assets": []}));
                },
            )
            .await;

        cases
            .run(
                "empty_library_filtered_by_engine_and_kind_is_empty",
                &studio,
                |s: Studio| async move {
                    for query in [
                        "engine=fake-tts",
                        "kind=reference",
                        "engine=fake-tts&kind=qwen3_voice",
                    ] {
                        let (status, body) = s.get(&format!("/assets?{query}")).await;
                        assert_eq!(status, 200, "{query}");
                        assert_eq!(body, json!({"assets": []}), "{query}");
                    }
                },
            )
            .await;

        cases
            .run(
                "unknown_engine_is_404_even_with_an_empty_library",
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
