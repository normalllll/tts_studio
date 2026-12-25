//! Known failures carry a `code` in the gateway's error answers, so programs
//! need not read the message.

mod common;

use common::{assert_error_shape, block_on, post_json, setup_with, Cases, EngineDef};
use common::{FakeOptions, Library, Studio};
use serde_json::json;

const ABSENT: &str = "absent-model";
const OLD_GPU: &str = "old-gpu";
const FULL: &str = "full-gpu";
const MISMATCH: &str = "other-model";
const PLAIN: &str = "plain-failure";

fn def(id: &'static str, fail: Option<&'static str>) -> EngineDef {
    EngineDef {
        id,
        fail,
        start_on_demand: true,
    }
}

fn failing(message: &'static str) -> FakeOptions {
    FakeOptions {
        fail_synthesis: Some(message),
        ..Default::default()
    }
}

#[test]
fn known_failures_have_codes() {
    block_on(async {
        let studio = setup_with(
            &[
                def(ABSENT, None),
                def(
                    OLD_GPU,
                    Some("This GPU does not support BF16 or TF32 (an RTX 30 series GPU or newer is needed)."),
                ),
                def(FULL, None),
                def(MISMATCH, None),
                def(PLAIN, Some("model exploded")),
            ],
            0,
            0,
            Library::Empty,
            &[
                (
                    ABSENT,
                    FakeOptions {
                        missing_model: true,
                        ..Default::default()
                    },
                ),
                (FULL, failing("CUDA error: out of memory")),
                (
                    MISMATCH,
                    failing("asset \"A\" was trained for qwen3-tts-12hz-0.6b-base, but the base model is qwen3-tts-12hz-1.7b-base"),
                ),
            ],
        )
        .await;
        let mut cases = Cases::default();

        cases
            .run(
                "a_missing_model_is_reported_without_starting_the_process",
                &studio,
                |s: Studio| async move {
                    let (status, body) = s.post(&format!("/engines/{ABSENT}/start")).await;
                    assert_eq!(status, 422, "{body}");
                    assert_eq!(body["error"]["code"], "model_not_installed");
                    assert!(assert_error_shape(&body).contains("absent.gguf"));
                    // A request that would start the engine says the same.
                    let request = json!({"engine": ABSENT, "text": "hello"});
                    let (status, body) = post_json(&s.url("/tts"), Some(request)).await;
                    assert_eq!(status, 422, "{body}");
                    assert_eq!(body["error"]["code"], "model_not_installed");
                    tokio::time::sleep(std::time::Duration::from_millis(500)).await;
                    assert!(!s.root.join("engines").join(ABSENT).join("started").exists());
                },
            )
            .await;

        cases
            .run(
                "a_failed_start_is_recognized",
                &studio,
                |s: Studio| async move {
                    let (status, body) = s.post(&format!("/engines/{OLD_GPU}/start")).await;
                    assert_eq!(status, 422, "{body}");
                    assert_eq!(body["error"]["code"], "precision_unsupported");
                },
            )
            .await;

        cases
            .run(
                "an_unknown_failure_has_no_code",
                &studio,
                |s: Studio| async move {
                    let (status, body) = s.post(&format!("/engines/{PLAIN}/start")).await;
                    assert_eq!(status, 422, "{body}");
                    assert_eq!(
                        body,
                        json!({"error": {"message": "model exploded"}}),
                        "{body}"
                    );
                },
            )
            .await;

        cases
            .run(
                "a_failed_synthesis_is_recognized",
                &studio,
                |s: Studio| async move {
                    for (engine, code, text) in [
                        (FULL, "out_of_memory", "out of memory"),
                        (MISMATCH, "base_model_mismatch", "Qwen3-TTS 0.6B"),
                    ] {
                        let request = json!({"engine": engine, "text": "hello"});
                        let (status, body) = post_json(&s.url("/tts"), Some(request)).await;
                        assert_eq!(status, 422, "{body}");
                        assert_eq!(body["error"]["code"], code);
                        assert!(assert_error_shape(&body).contains(text), "{body}");
                    }
                },
            )
            .await;

        studio.teardown().await;
        cases.finish();
    });
}
