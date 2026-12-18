//! Concurrent `POST /engines/{id}/start` requests: two starts of one engine
//! both succeed, and two starts that cannot both fit the running-engine limit
//! end in one success and one 409.

mod common;

use common::{block_on, setup, Cases, EngineDef, Library, Studio};

const ALPHA: &str = "alpha-tts";
const BETA: &str = "beta-tts";

#[test]
fn concurrent_starts_are_serialized() {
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
            ],
            1,
            0,
            Library::Empty,
        )
        .await;
        let mut cases = Cases::default();

        cases
            .run(
                "two_starts_of_one_engine_both_succeed",
                &studio,
                |s: Studio| async move {
                    for _ in 0..5 {
                        let path = format!("/engines/{ALPHA}/start");
                        let (a, b) = tokio::join!(s.post(&path), s.post(&path));
                        assert_eq!(a.0, 200, "{}", a.1);
                        assert_eq!(b.0, 200, "{}", b.1);
                        assert!(s.engine_ready(ALPHA).await);
                        let (status, _) = s.post(&format!("/engines/{ALPHA}/stop")).await;
                        assert_eq!(status, 200);
                    }
                },
            )
            .await;

        cases
            .run(
                "two_starts_over_the_limit_give_one_409",
                &studio,
                |s: Studio| async move {
                    for _ in 0..5 {
                        let pa = format!("/engines/{ALPHA}/start");
                        let pb = format!("/engines/{BETA}/start");
                        let (a, b) = tokio::join!(s.post(&pa), s.post(&pb));
                        let mut statuses = [a.0, b.0];
                        statuses.sort();
                        assert_eq!(statuses, [200, 409], "{} / {}", a.1, b.1);
                        for id in [ALPHA, BETA] {
                            let (status, _) = s.post(&format!("/engines/{id}/stop")).await;
                            assert_eq!(status, 200);
                        }
                    }
                },
            )
            .await;

        studio.teardown().await;
        cases.finish();
    });
}
