//! The `studio-mcp` binary driven over stdio (newline-delimited JSON-RPC)
//! against an in-process gateway, so the binary attaches to a running server
//! and never spawns one.
//!
//! New public items expected from the crate (see `common/mod.rs`):
//!   `pub async fn tts_studio_core::headless::start_gateway() -> anyhow::Result<String>`
//!   `pub async fn tts_studio_core::headless::stop_gateway()`
//! and a `studio-mcp` binary target.

mod common;

use common::{block_on, free_port, get_json, norm, setup, Cases, EngineDef, Library, Studio};
use serde_json::{json, Value};
use std::{
    collections::BTreeSet,
    path::Path,
    process::Stdio,
    sync::Arc,
    time::{Duration, Instant},
};
use tokio::{
    io::{AsyncBufReadExt, AsyncWriteExt, BufReader, Lines},
    process::{Child, ChildStdin, ChildStdout, Command},
    sync::Mutex,
};

const A: &str = "fake-a";
const B: &str = "fake-b";

struct Mcp {
    child: Child,
    stdin: Option<ChildStdin>,
    out: Lines<BufReader<ChildStdout>>,
    next_id: u64,
}

struct ToolOutput {
    is_error: bool,
    text: String,
}

impl ToolOutput {
    fn json(&self) -> Value {
        assert!(!self.is_error, "tool failed: {}", self.text);
        serde_json::from_str(&self.text)
            .unwrap_or_else(|e| panic!("tool text is not JSON ({e}): {}", self.text))
    }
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
        let stdin = child.stdin.take();
        let out = BufReader::new(child.stdout.take().unwrap()).lines();
        Self {
            child,
            stdin,
            out,
            next_id: 1,
        }
    }

    async fn send(&mut self, message: &Value) {
        let mut line = message.to_string();
        line.push('\n');
        let stdin = self.stdin.as_mut().expect("stdin is closed");
        stdin.write_all(line.as_bytes()).await.expect("write");
        stdin.flush().await.expect("flush");
    }

    async fn notify(&mut self, method: &str) {
        self.send(&json!({"jsonrpc": "2.0", "method": method}))
            .await;
    }

    /// Sends a request and returns its `result`. Messages from the server
    /// that are not the response are skipped; a stdout line that is not
    /// JSON-RPC fails the test.
    async fn request(&mut self, method: &str, params: Value) -> Value {
        let id = self.next_id;
        self.next_id += 1;
        self.send(&json!({"jsonrpc": "2.0", "id": id, "method": method, "params": params}))
            .await;
        loop {
            let line = tokio::time::timeout(Duration::from_secs(60), self.out.next_line())
                .await
                .unwrap_or_else(|_| panic!("no response to {method} within 60 s"))
                .expect("read")
                .unwrap_or_else(|| panic!("studio-mcp closed stdout while waiting for {method}"));
            let message: Value = serde_json::from_str(&line)
                .unwrap_or_else(|e| panic!("stdout carries non-protocol output ({e}): {line:?}"));
            assert_eq!(message["jsonrpc"], "2.0", "{line}");
            if message.get("method").is_some() {
                continue;
            }
            if message["id"] == json!(id) {
                if let Some(error) = message.get("error") {
                    panic!("{method} returned a protocol error: {error}");
                }
                return message["result"].clone();
            }
        }
    }

    async fn call(&mut self, tool: &str, arguments: Value) -> ToolOutput {
        let result = self
            .request("tools/call", json!({"name": tool, "arguments": arguments}))
            .await;
        let text = result["content"]
            .as_array()
            .unwrap_or_else(|| panic!("no content in {result}"))
            .iter()
            .filter(|item| item["type"] == "text")
            .map(|item| item["text"].as_str().unwrap_or_default())
            .collect::<Vec<_>>()
            .join("\n");
        ToolOutput {
            is_error: result["isError"] == json!(true),
            text,
        }
    }

    /// Closes stdin and waits for the process to end.
    async fn finish(&mut self) -> std::process::ExitStatus {
        self.stdin = None;
        match tokio::time::timeout(Duration::from_secs(20), self.child.wait()).await {
            Ok(status) => status.expect("wait"),
            Err(_) => {
                let _ = self.child.kill().await;
                panic!("studio-mcp did not exit after stdin closed");
            }
        }
    }
}

macro_rules! case {
    ($cases:ident, $name:expr, $studio:expr, $mcp:expr, |$s:ident, $m:ident| $body:block) => {{
        let mcp = $mcp.clone();
        $cases
            .run($name, &$studio, move |$s: Studio| async move {
                let mut guard = mcp.lock().await;
                let $m: &mut Mcp = &mut guard;
                $body
            })
            .await;
    }};
}

fn names(value: &Value, key: &str) -> BTreeSet<String> {
    value
        .as_array()
        .unwrap_or_else(|| panic!("not an array: {value}"))
        .iter()
        .map(|item| item[key].as_str().unwrap_or_default().to_owned())
        .collect()
}

fn set(items: &[&str]) -> BTreeSet<String> {
    items.iter().map(|s| (*s).to_owned()).collect()
}

fn required(tool: &Value) -> BTreeSet<String> {
    tool["inputSchema"]["required"]
        .as_array()
        .map(|list| {
            list.iter()
                .map(|v| v.as_str().unwrap().to_owned())
                .collect()
        })
        .unwrap_or_default()
}

fn properties(tool: &Value) -> BTreeSet<String> {
    tool["inputSchema"]["properties"]
        .as_object()
        .map(|map| map.keys().cloned().collect())
        .unwrap_or_default()
}

fn assert_wav_file(path: &str) {
    let bytes = std::fs::read(path).unwrap_or_else(|e| panic!("cannot read {path}: {e}"));
    assert!(bytes.len() > 44, "{path} is too short");
    assert_eq!(&bytes[0..4], b"RIFF", "{path}");
    assert_eq!(&bytes[8..12], b"WAVE", "{path}");
}

/// Checks the fields of a synthesize result and returns it.
fn check_result(result: &Value, engine: &str) {
    let path = result["path"].as_str().expect("path");
    assert!(Path::new(path).is_absolute(), "{path}");
    assert_wav_file(path);
    let duration = result["duration_secs"].as_f64().expect("duration_secs");
    assert!((duration - 0.1).abs() < 0.01, "duration {duration}");
    assert_eq!(result["sample_rate"], 8000);
    assert_eq!(result["engine"], engine);
    assert!(result["params"].is_object(), "{result}");
    assert!(result["metadata"].is_object(), "{result}");
    assert!(
        result["metadata"].to_string().contains("seed"),
        "metadata should carry the engine's X-TTS-Metadata: {result}"
    );
}

#[test]
fn studio_mcp_over_stdio() {
    block_on(async {
        let studio = setup(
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
            ],
            0,
            free_port(),
            Library::Two,
        )
        .await;
        let mcp = Arc::new(Mutex::new(Mcp::launch(&studio.root).await));
        let mut cases = Cases::default();

        case!(
            cases,
            "initialize_identifies_the_server",
            studio,
            mcp,
            |s, m| {
                let result = m
                    .request(
                        "initialize",
                        json!({
                            "protocolVersion": "2025-06-18",
                            "capabilities": {},
                            "clientInfo": {"name": "studio-tests", "version": "0"}
                        }),
                    )
                    .await;
                assert_eq!(result["serverInfo"]["name"], "tts-studio");
                assert_eq!(result["serverInfo"]["version"], env!("CARGO_PKG_VERSION"));
                assert!(result["protocolVersion"].is_string(), "{result}");
                assert!(result["capabilities"]["tools"].is_object(), "{result}");
                m.notify("notifications/initialized").await;
                let _ = s;
            }
        );

        case!(
            cases,
            "tools_list_has_the_five_tools_and_their_required_fields",
            studio,
            mcp,
            |s, m| {
                let result = m.request("tools/list", json!({})).await;
                let tools = result["tools"].as_array().expect("tools").clone();
                assert_eq!(
                    names(&result["tools"], "name"),
                    set(&[
                        "list_engines",
                        "list_assets",
                        "start_engine",
                        "stop_engine",
                        "synthesize"
                    ])
                );
                assert_eq!(tools.len(), 5);
                let tool = |name: &str| tools.iter().find(|t| t["name"] == name).unwrap().clone();
                for t in &tools {
                    assert!(
                        t["description"].as_str().is_some_and(|d| !d.is_empty()),
                        "{t}"
                    );
                    assert_eq!(t["inputSchema"]["type"], "object", "{t}");
                }
                assert!(required(&tool("list_engines")).is_empty());
                assert!(required(&tool("list_assets")).is_empty());
                assert_eq!(required(&tool("start_engine")), set(&["engine"]));
                assert_eq!(required(&tool("stop_engine")), set(&["engine"]));
                assert_eq!(required(&tool("synthesize")), set(&["text"]));
                assert!(properties(&tool("list_assets")).is_superset(&set(&["engine", "kind"])));
                assert!(properties(&tool("synthesize")).is_superset(&set(&[
                    "text",
                    "engine",
                    "params",
                    "output_path",
                    "record"
                ])));
                let _ = s;
            }
        );

        case!(
            cases,
            "list_engines_shows_installed_engines_not_ready",
            studio,
            mcp,
            |s, m| {
                let list = m.call("list_engines", json!({})).await.json();
                assert_eq!(names(&list, "id"), set(&[A, B]));
                for engine in list.as_array().unwrap() {
                    assert_eq!(engine["ready"], false, "{engine}");
                    assert!(
                        engine["name"].as_str().is_some_and(|n| !n.is_empty()),
                        "{engine}"
                    );
                    assert!(
                        engine["params"].is_null() || engine["params"].is_array(),
                        "{engine}"
                    );
                }
                let _ = s;
            }
        );

        case!(
            cases,
            "synthesize_without_engine_when_none_ready_names_engines_and_start_engine",
            studio,
            mcp,
            |s, m| {
                let out = m.call("synthesize", json!({"text": "hello"})).await;
                assert!(out.is_error, "expected a tool error: {}", out.text);
                assert!(out.text.contains(A), "{}", out.text);
                assert!(out.text.contains(B), "{}", out.text);
                assert!(out.text.contains("start_engine"), "{}", out.text);
                assert_eq!(
                    s.fake(A)
                        .synthesize_calls
                        .load(std::sync::atomic::Ordering::SeqCst),
                    0
                );
            }
        );

        case!(cases, "start_engine_reports_ready", studio, mcp, |s, m| {
            let out = m.call("start_engine", json!({"engine": A})).await.json();
            assert_eq!(out["engine"], A);
            assert_eq!(out["ready"], true);
            assert!(s.engine_ready(A).await);
        });

        case!(
            cases,
            "list_engines_shows_declared_params_of_a_ready_engine",
            studio,
            mcp,
            |s, m| {
                let list = m.call("list_engines", json!({})).await.json();
                let a = list
                    .as_array()
                    .unwrap()
                    .iter()
                    .find(|e| e["id"] == A)
                    .unwrap();
                let b = list
                    .as_array()
                    .unwrap()
                    .iter()
                    .find(|e| e["id"] == B)
                    .unwrap();
                assert_eq!(a["ready"], true);
                assert_eq!(b["ready"], false);
                let params = a["params"].as_array().expect("params of a ready engine");
                assert_eq!(names(&a["params"], "key"), set(&["speed", "mode", "lora"]));
                let param = |key: &str| params.iter().find(|p| p["key"] == key).unwrap();
                let speed = param("speed");
                assert_eq!(speed["type"], "float");
                assert_eq!(speed["default"], json!(1.0));
                assert_eq!(speed["min"], json!(0.5));
                assert_eq!(speed["max"], json!(2.0));
                let mode = param("mode");
                assert_eq!(mode["type"], "enum");
                assert_eq!(mode["default"], "fast");
                let options: BTreeSet<String> = mode["options"]
                    .as_array()
                    .expect("options")
                    .iter()
                    .map(|o| o.get("value").unwrap_or(o).as_str().unwrap().to_owned())
                    .collect();
                assert_eq!(options, set(&["fast", "slow"]));
                let _ = s;
            }
        );

        case!(
            cases,
            "synthesize_with_the_only_ready_engine_writes_to_the_default_folder",
            studio,
            mcp,
            |s, m| {
                let result = m.call("synthesize", json!({"text": "hello"})).await.json();
                check_result(&result, A);
                let path = result["path"].as_str().unwrap();
                let folder = norm(s.root.join("user").join("outputs").join("mcp"));
                assert!(norm(path).starts_with(&format!("{folder}/")), "{path}");
                assert!(path.ends_with(".wav"), "{path}");
            }
        );

        case!(
            cases,
            "synthesize_with_an_undeclared_parameter_lists_the_declared_ones",
            studio,
            mcp,
            |_s, m| {
                let result = m
                    .call(
                        "synthesize",
                        json!({"text": "hello", "params": {"loar": "x"}}),
                    )
                    .await;
                assert!(result.is_error, "{}", result.text);
                for word in ["'loar'", "speed, mode, lora"] {
                    assert!(result.text.contains(word), "{}", result.text);
                }
            }
        );

        case!(
            cases,
            "synthesize_into_an_absolute_output_path_creates_parent_folders",
            studio,
            mcp,
            |s, m| {
                let target = s.root.join("absolute-out").join("nested").join("clip.wav");
                let result = m
                    .call(
                        "synthesize",
                        json!({
                            "text": "hello",
                            "engine": A,
                            "output_path": target.to_string_lossy(),
                            "params": {"speed": 1.5, "mode": "slow"}
                        }),
                    )
                    .await
                    .json();
                check_result(&result, A);
                assert_eq!(norm(result["path"].as_str().unwrap()), norm(&target));
                assert!(target.is_file());
                assert_eq!(result["params"]["speed"], json!(1.5));
                assert_eq!(result["params"]["mode"], "slow");
                let sent = s.fake(A).last_params.lock().unwrap().clone();
                assert_eq!(sent["speed"], json!(1.5));
                assert_eq!(sent["mode"], "slow");
            }
        );

        case!(
            cases,
            "synthesize_resolves_a_relative_output_path_against_the_studio_folder",
            studio,
            mcp,
            |s, m| {
                let result = m
                    .call(
                        "synthesize",
                        json!({"text": "hello", "output_path": "relative-out/deeper/clip.wav"}),
                    )
                    .await
                    .json();
                check_result(&result, A);
                let expected = s.root.join("relative-out").join("deeper").join("clip.wav");
                assert_eq!(norm(result["path"].as_str().unwrap()), norm(&expected));
                assert!(expected.is_file());
            }
        );

        case!(
            cases,
            "synthesize_rejects_out_of_range_params_as_a_tool_error",
            studio,
            mcp,
            |s, m| {
                let out = m
                    .call(
                        "synthesize",
                        json!({"text": "hello", "params": {"speed": 9}}),
                    )
                    .await;
                assert!(out.is_error, "{}", out.text);
                assert!(out.text.to_lowercase().contains("speed"), "{}", out.text);
                let _ = s;
            }
        );

        case!(
            cases,
            "synthesize_with_an_unknown_engine_is_a_tool_error",
            studio,
            mcp,
            |s, m| {
                let out = m
                    .call(
                        "synthesize",
                        json!({"text": "hello", "engine": "no-such-engine"}),
                    )
                    .await;
                assert!(out.is_error, "{}", out.text);
                assert!(out.text.contains("no-such-engine"), "{}", out.text);
                let _ = s;
            }
        );

        case!(
            cases,
            "list_assets_returns_the_gateway_assets_array",
            studio,
            mcp,
            |s, m| {
                let all = m.call("list_assets", json!({})).await.json();
                assert_eq!(names(&all, "id"), set(&["qwen1", "lora1"]));
                let qwen = all
                    .as_array()
                    .unwrap()
                    .iter()
                    .find(|a| a["id"] == "qwen1")
                    .unwrap();
                assert_eq!(qwen["kind"], "qwen3_lora");
                assert_eq!(
                    norm(qwen["path"].as_str().unwrap()),
                    norm(s.asset_dir("qwen1"))
                );
                let kind = m.call("list_assets", json!({"kind": "lora"})).await.json();
                assert_eq!(names(&kind, "id"), set(&["lora1"]));
            }
        );

        case!(
            cases,
            "list_assets_filtered_by_engine_keeps_compatible_assets",
            studio,
            mcp,
            |s, m| {
                let list = m.call("list_assets", json!({"engine": A})).await.json();
                assert_eq!(names(&list, "id"), set(&["qwen1"]));
                let unknown = m
                    .call("list_assets", json!({"engine": "no-such-engine"}))
                    .await;
                assert!(unknown.is_error, "{}", unknown.text);
                let _ = s;
            }
        );

        case!(
            cases,
            "synthesize_without_engine_when_several_are_ready_lists_them",
            studio,
            mcp,
            |s, m| {
                let started = m.call("start_engine", json!({"engine": B})).await.json();
                assert_eq!(started, json!({"engine": B, "ready": true}));
                let out = m.call("synthesize", json!({"text": "hello"})).await;
                assert!(out.is_error, "{}", out.text);
                assert!(out.text.contains(A), "{}", out.text);
                assert!(out.text.contains(B), "{}", out.text);
                let _ = s;
            }
        );

        case!(
            cases,
            "synthesize_with_a_named_engine_works_while_several_are_ready",
            studio,
            mcp,
            |s, m| {
                let result = m
                    .call("synthesize", json!({"text": "hello", "engine": B}))
                    .await
                    .json();
                check_result(&result, B);
                assert_eq!(
                    s.fake(B)
                        .synthesize_calls
                        .load(std::sync::atomic::Ordering::SeqCst),
                    1
                );
            }
        );

        case!(
            cases,
            "stop_engine_reports_not_ready",
            studio,
            mcp,
            |s, m| {
                for id in [A, B] {
                    let out = m.call("stop_engine", json!({"engine": id})).await.json();
                    assert_eq!(out, json!({"engine": id, "ready": false}));
                    assert!(!s.engine_ready(id).await);
                }
            }
        );

        case!(
            cases,
            "start_and_stop_with_an_unknown_engine_are_tool_errors",
            studio,
            mcp,
            |s, m| {
                for tool in ["start_engine", "stop_engine"] {
                    let out = m.call(tool, json!({"engine": "no-such-engine"})).await;
                    assert!(out.is_error, "{tool}: {}", out.text);
                    assert!(out.text.contains("no-such-engine"), "{tool}: {}", out.text);
                }
                let _ = s;
            }
        );

        // Ending the session closes the process, and a gateway the binary
        // did not start itself stays up.
        {
            let mut guard = mcp.lock().await;
            let started = Instant::now();
            let status = guard.finish().await;
            println!(
                "studio-mcp exited with {status} after {:?}",
                started.elapsed()
            );
        }
        cases
            .run(
                "gateway_it_attached_to_stays_running_after_the_session",
                &studio,
                |s: Studio| async move {
                    let (status, body) = get_json(&s.url("/health")).await;
                    assert_eq!(status, 200, "{body}");
                    assert_eq!(body["status"], "ok");
                },
            )
            .await;

        studio.teardown().await;
        cases.finish();
    });
}
