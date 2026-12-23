//! `studio-mcp` engine listings and error texts, driven over stdio against an
//! in-process gateway.

mod common;

use common::{block_on, free_port, setup_with, Cases, EngineDef, FakeOptions, Library};
use serde_json::{json, Value};
use std::{path::Path, process::Stdio, time::Duration};
use tokio::{
    io::{AsyncBufReadExt, AsyncWriteExt, BufReader, Lines},
    process::{Child, ChildStdin, ChildStdout, Command},
};

const A: &str = "mcp-a";
const B: &str = "mcp-b";
const ABSENT: &str = "mcp-absent";

struct Mcp {
    _child: Child,
    stdin: ChildStdin,
    out: Lines<BufReader<ChildStdout>>,
    next_id: u64,
}

impl Mcp {
    async fn launch(root: &Path) -> Self {
        let mut child = Command::new(env!("CARGO_BIN_EXE_studio-mcp"))
            .arg("--studio-dir")
            .arg(root)
            .env("TTS_STUDIO_DIR", root)
            .stdin(Stdio::piped())
            .stdout(Stdio::piped())
            .stderr(Stdio::inherit())
            .kill_on_drop(true)
            .spawn()
            .expect("cannot start studio-mcp");
        let stdin = child.stdin.take().unwrap();
        let out = BufReader::new(child.stdout.take().unwrap()).lines();
        let mut mcp = Self {
            _child: child,
            stdin,
            out,
            next_id: 1,
        };
        mcp.request(
            "initialize",
            json!({"protocolVersion": "2025-06-18", "capabilities": {},
                   "clientInfo": {"name": "test", "version": "0"}}),
        )
        .await;
        mcp.send(&json!({"jsonrpc": "2.0", "method": "notifications/initialized"}))
            .await;
        mcp
    }

    async fn send(&mut self, message: &Value) {
        let mut line = message.to_string();
        line.push('\n');
        self.stdin.write_all(line.as_bytes()).await.unwrap();
        self.stdin.flush().await.unwrap();
    }

    async fn request(&mut self, method: &str, params: Value) -> Value {
        let id = self.next_id;
        self.next_id += 1;
        self.send(&json!({"jsonrpc": "2.0", "id": id, "method": method, "params": params}))
            .await;
        loop {
            let line = tokio::time::timeout(Duration::from_secs(60), self.out.next_line())
                .await
                .unwrap_or_else(|_| panic!("no response to {method} within 60 s"))
                .unwrap()
                .unwrap_or_else(|| panic!("studio-mcp closed stdout during {method}"));
            let message: Value = serde_json::from_str(&line).unwrap();
            if message["id"] == json!(id) {
                return message["result"].clone();
            }
        }
    }

    /// The text of a tool result and whether it is an error.
    async fn call(&mut self, tool: &str, arguments: Value) -> (bool, String) {
        let result = self
            .request("tools/call", json!({"name": tool, "arguments": arguments}))
            .await;
        let text = result["content"]
            .as_array()
            .unwrap()
            .iter()
            .filter_map(|item| item["text"].as_str())
            .collect::<Vec<_>>()
            .join("\n");
        (result["isError"] == json!(true), text)
    }
}

#[test]
fn engine_listing_and_error_texts() {
    block_on(async {
        let studio = setup_with(
            &[
                EngineDef {
                    id: A,
                    fail: None,
                    start_on_demand: false,
                },
                EngineDef {
                    id: B,
                    fail: None,
                    start_on_demand: false,
                },
                EngineDef {
                    id: ABSENT,
                    fail: None,
                    start_on_demand: false,
                },
            ],
            1,
            free_port(),
            Library::Empty,
            &[
                (
                    A,
                    FakeOptions {
                        model: Some("fake-model"),
                        languages: Some(&["ja"]),
                        reject_synthesis: true,
                        ..Default::default()
                    },
                ),
                (B, FakeOptions::default()),
                (
                    ABSENT,
                    FakeOptions {
                        missing_model: true,
                        ..Default::default()
                    },
                ),
            ],
        )
        .await;
        let mcp = std::sync::Arc::new(tokio::sync::Mutex::new(Mcp::launch(&studio.root).await));
        let mut cases = Cases::default();

        let m = mcp.clone();
        cases
            .run(
                "a_known_failure_carries_its_code",
                &studio,
                |_| async move {
                    let result = m
                        .lock()
                        .await
                        .request(
                            "tools/call",
                            json!({"name": "start_engine", "arguments": {"engine": ABSENT}}),
                        )
                        .await;
                    assert_eq!(result["isError"], json!(true), "{result}");
                    let error = &result["structuredContent"]["error"];
                    assert_eq!(error["code"], "model_not_installed", "{result}");
                    assert_eq!(error["message"], result["content"][0]["text"]);
                },
            )
            .await;

        let m = mcp.clone();
        cases
            .run(
                "list_engines_returns_languages_for_a_stopped_engine",
                &studio,
                |_| async move {
                    let (error, text) = m.lock().await.call("list_engines", json!({})).await;
                    assert!(!error, "{text}");
                    let list: Value = serde_json::from_str(&text).unwrap();
                    let find = |id: &str| {
                        list.as_array()
                            .unwrap()
                            .iter()
                            .find(|e| e["id"] == id)
                            .unwrap()
                            .clone()
                    };
                    assert_eq!(find(A)["languages"], json!(["ja"]));
                    assert!(find(B).get("languages").is_none(), "{list}");
                },
            )
            .await;

        let m = mcp.clone();
        cases
            .run(
                "running_engine_limit_error_gives_only_mcp_advice",
                &studio,
                |_| async move {
                    let mut m = m.lock().await;
                    let (error, text) = m.call("start_engine", json!({"engine": A})).await;
                    assert!(!error, "{text}");
                    let (error, text) = m.call("start_engine", json!({"engine": B})).await;
                    assert!(error, "{text}");
                    assert!(text.contains("stop_engine"), "{text}");
                    assert!(!text.contains("POST"), "{text}");
                    assert!(!text.contains("/engines/"), "{text}");
                },
            )
            .await;

        let m = mcp.clone();
        cases
            .run(
                "list_engines_returns_model_and_rejection_has_no_status",
                &studio,
                |_| async move {
                    let mut m = m.lock().await;
                    let (_, text) = m.call("list_engines", json!({})).await;
                    let list: Value = serde_json::from_str(&text).unwrap();
                    let a = list
                        .as_array()
                        .unwrap()
                        .iter()
                        .find(|e| e["id"] == A)
                        .unwrap();
                    assert_eq!(a["model"], "fake-model");
                    let (error, text) = m
                        .call("synthesize", json!({"engine": A, "text": "hello"}))
                        .await;
                    assert!(error, "{text}");
                    assert!(text.contains("the text has no speakable content"), "{text}");
                    assert!(!text.contains("400"), "{text}");
                    assert!(text.contains("list_assets"), "{text}");
                },
            )
            .await;

        drop(mcp);
        studio.teardown().await;
        cases.finish();
    });
}
