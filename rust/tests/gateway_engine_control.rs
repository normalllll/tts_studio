//! `POST /engines/{id}/start` and `POST /engines/{id}/stop`. Three fake
//! engines share a running-engine limit of one; the cases run in order and
//! each leaves every engine stopped.
//!
//! New public items expected from the crate (see `common/mod.rs`):
//!   `pub async fn tts_studio_core::headless::start_gateway() -> anyhow::Result<String>`
//!   `pub async fn tts_studio_core::headless::stop_gateway()`

mod common;

use common::{assert_error_shape, block_on, setup, Cases, EngineDef, Library, Studio};
use serde_json::json;
use std::sync::atomic::Ordering;

const ALPHA: &str = "alpha-tts";
const BETA: &str = "beta-tts";
const BROKEN: &str = "broken-tts";

async fn stop_everything(s: &Studio) {
    for id in [ALPHA, BETA, BROKEN] {
        let (status, _) = s.post(&format!("/engines/{id}/stop")).await;
        assert_eq!(status, 200, "cleanup stop of {id}");
    }
}

#[test]
fn gateway_engine_start_and_stop() {
    block_on(async {
        let studio = setup(
            &[
                EngineDef {
                    id: ALPHA,
                    fail: None,
                    start_on_demand: false,
                },
                EngineDef {
                    id: BETA,
                    fail: None,
                    start_on_demand: false,
                },
                EngineDef {
                    id: BROKEN,
                    fail: Some("model exploded"),
                    start_on_demand: false,
                },
            ],
            1,
            0,
            Library::Empty,
        )
        .await;

        let mut cases = Cases::default();

        cases
            .run(
                "start_unknown_engine_is_404",
                &studio,
                |s: Studio| async move {
                    let (status, body) = s.post("/engines/no-such-engine/start").await;
                    assert_eq!(status, 404);
                    assert_error_shape(&body);
                },
            )
            .await;

        cases
            .run(
                "stop_unknown_engine_is_404",
                &studio,
                |s: Studio| async move {
                    let (status, body) = s.post("/engines/no-such-engine/stop").await;
                    assert_eq!(status, 404);
                    assert_error_shape(&body);
                },
            )
            .await;

        cases
            .run(
                "stop_engine_that_is_not_running_is_200",
                &studio,
                |s: Studio| async move {
                    assert!(!s.engine_ready(ALPHA).await);
                    let (status, body) = s.post(&format!("/engines/{ALPHA}/stop")).await;
                    assert_eq!(status, 200);
                    assert_eq!(body, json!({"engine": ALPHA, "ready": false}));
                    assert!(!s.engine_ready(ALPHA).await);
                },
            )
            .await;

        cases
            .run(
                "start_waits_until_the_engine_is_ready",
                &studio,
                |s: Studio| async move {
                    let (status, body) = s.post(&format!("/engines/{ALPHA}/start")).await;
                    assert_eq!(status, 200, "{body}");
                    assert_eq!(body, json!({"engine": ALPHA, "ready": true}));
                    assert!(s.engine_ready(ALPHA).await);
                    assert!(s.fake(ALPHA).describe_calls.load(Ordering::SeqCst) >= 1);
                },
            )
            .await;

        cases
            .run(
                "start_when_already_ready_returns_200_without_restarting",
                &studio,
                |s: Studio| async move {
                    // The previous case left the engine running.
                    assert!(s.engine_ready(ALPHA).await);
                    let describes = s.fake(ALPHA).describe_calls.load(Ordering::SeqCst);
                    let (status, body) = s.post(&format!("/engines/{ALPHA}/start")).await;
                    assert_eq!(status, 200, "{body}");
                    assert_eq!(body, json!({"engine": ALPHA, "ready": true}));
                    assert!(s.engine_ready(ALPHA).await);
                    assert_eq!(
                        s.fake(ALPHA).describe_calls.load(Ordering::SeqCst),
                        describes,
                        "an engine that is ready must not be started again"
                    );
                },
            )
            .await;

        cases
            .run(
                "start_over_the_running_limit_is_409_and_stops_nothing",
                &studio,
                |s: Studio| async move {
                    assert!(s.engine_ready(ALPHA).await);
                    let (status, body) = s.post(&format!("/engines/{BETA}/start")).await;
                    assert_eq!(status, 409, "{body}");
                    assert_error_shape(&body);
                    assert!(
                        s.engine_ready(ALPHA).await,
                        "the running engine must stay up"
                    );
                    assert!(!s.engine_ready(BETA).await);
                    assert_eq!(s.fake(ALPHA).shutdown_calls.load(Ordering::SeqCst), 0);
                    assert_eq!(s.fake(BETA).describe_calls.load(Ordering::SeqCst), 0);
                },
            )
            .await;

        cases
            .run(
                "stop_running_engine_reports_not_ready",
                &studio,
                |s: Studio| async move {
                    let (status, body) = s.post(&format!("/engines/{ALPHA}/stop")).await;
                    assert_eq!(status, 200, "{body}");
                    assert_eq!(body, json!({"engine": ALPHA, "ready": false}));
                    assert!(!s.engine_ready(ALPHA).await);
                },
            )
            .await;

        cases
            .run(
                "start_succeeds_once_the_limit_is_free",
                &studio,
                |s: Studio| async move {
                    let (status, body) = s.post(&format!("/engines/{BETA}/start")).await;
                    assert_eq!(status, 200, "{body}");
                    assert_eq!(body, json!({"engine": BETA, "ready": true}));
                    assert!(s.engine_ready(BETA).await);
                    assert!(!s.engine_ready(ALPHA).await);
                    stop_everything(&s).await;
                },
            )
            .await;

        cases
            .run(
                "start_failure_is_422_with_the_engine_message",
                &studio,
                |s: Studio| async move {
                    assert!(!s.engine_ready(BETA).await);
                    let (status, body) = s.post(&format!("/engines/{BROKEN}/start")).await;
                    assert_eq!(status, 422, "{body}");
                    let message = assert_error_shape(&body);
                    assert!(message.contains("model exploded"), "{message}");
                    assert!(!s.engine_ready(BROKEN).await);
                    stop_everything(&s).await;
                },
            )
            .await;

        studio.teardown().await;
        cases.finish();
    });
}
