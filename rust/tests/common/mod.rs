//! Shared harness for the integration tests: a temporary Studio folder, fake
//! engines served in process, an asset library, and a sequential case runner.
//!
//! Studio's settings and engine registry are global to a process, so every
//! test file builds exactly one Studio folder and runs its cases against it in
//! order inside a single `#[test]`.
//!
//! Items the crate must provide for these tests (in `tts_studio_core::headless`):
//!
//! ```text
//! /// Rescans engines, starts the gateway on the configured host and port
//! /// (port 0 picks a free one) and returns its base URL, for example
//! /// "http://127.0.0.1:41234". Does not start auto-start engines. Callable
//! /// from any async context.
//! pub async fn start_gateway() -> anyhow::Result<String>;
//!
//! /// Stops every engine, then the gateway.
//! pub async fn stop_gateway();
//! ```
#![allow(dead_code)]

use axum::{
    extract::State, http::StatusCode, response::IntoResponse, routing::get, routing::post, Json,
    Router,
};
use serde_json::{json, Map, Value};
use std::{
    collections::BTreeMap,
    future::Future,
    path::{Path, PathBuf},
    sync::{
        atomic::{AtomicUsize, Ordering},
        Arc, Mutex, OnceLock,
    },
    time::Duration,
};

pub fn runtime() -> &'static tokio::runtime::Runtime {
    static RT: OnceLock<tokio::runtime::Runtime> = OnceLock::new();
    RT.get_or_init(|| {
        tokio::runtime::Builder::new_multi_thread()
            .worker_threads(4)
            .enable_all()
            .build()
            .expect("test runtime")
    })
}

pub fn block_on<F: Future>(future: F) -> F::Output {
    runtime().block_on(future)
}

// ---------------------------------------------------------------- HTTP

fn client() -> &'static reqwest::Client {
    static CLIENT: OnceLock<reqwest::Client> = OnceLock::new();
    CLIENT.get_or_init(|| {
        reqwest::Client::builder()
            .no_proxy()
            .timeout(Duration::from_secs(90))
            .build()
            .expect("HTTP client")
    })
}

/// Status and JSON body (`Null` when the body is empty or not JSON).
pub async fn get_json(url: &str) -> (u16, Value) {
    let response = client().get(url).send().await.expect("GET failed");
    let status = response.status().as_u16();
    let text = response.text().await.unwrap_or_default();
    (status, serde_json::from_str(&text).unwrap_or(Value::Null))
}

pub async fn post_json(url: &str, body: Option<Value>) -> (u16, Value) {
    let mut request = client().post(url);
    if let Some(body) = body {
        request = request.json(&body);
    }
    let response = request.send().await.expect("POST failed");
    let status = response.status().as_u16();
    let text = response.text().await.unwrap_or_default();
    (status, serde_json::from_str(&text).unwrap_or(Value::Null))
}

/// `{"error":{"message":"..."}}` with a non-empty English message.
pub fn assert_error_shape(body: &Value) -> String {
    let message = body["error"]["message"]
        .as_str()
        .unwrap_or_else(|| panic!("not an error body: {body}"));
    assert!(!message.trim().is_empty(), "empty error message: {body}");
    message.to_owned()
}

// --------------------------------------------------------- fake engine

/// An engine speaking the engine HTTP protocol, served in process.
pub struct Fake {
    pub url: String,
    pub describe_calls: AtomicUsize,
    pub shutdown_calls: AtomicUsize,
    pub synthesize_calls: AtomicUsize,
    pub last_params: Mutex<Value>,
    /// The base model `/describe` reports.
    pub model: Option<String>,
    /// `/synthesize` answers 400 with a message.
    pub reject_synthesis: bool,
    /// `/synthesize` answers 500 with this message.
    pub fail_synthesis: Option<&'static str>,
    /// When set, `/health` reports `failed` with this message.
    fail: Option<String>,
}

pub fn wav_bytes() -> Vec<u8> {
    let mut buffer = std::io::Cursor::new(Vec::new());
    let spec = hound::WavSpec {
        channels: 1,
        sample_rate: 8000,
        bits_per_sample: 16,
        sample_format: hound::SampleFormat::Int,
    };
    let mut writer = hound::WavWriter::new(&mut buffer, spec).unwrap();
    for _ in 0..800 {
        writer.write_sample(0i16).unwrap();
    }
    writer.finalize().unwrap();
    buffer.into_inner()
}

/// The synthesis parameters the fake declares: a bounded float, an enum and an
/// asset slot for Qwen3 voices.
pub fn describe_json() -> Value {
    json!({
        "protocol": 1,
        "name": "Fake",
        "params": [
            {"key": "speed", "type": "float", "default": 1.0, "min": 0.5, "max": 2.0,
             "label": {"en": "Speed", "zh": "语速"}},
            {"key": "mode", "type": "enum", "default": "fast",
             "options": [
                {"value": "fast", "label": {"en": "Fast"}},
                {"value": "slow", "label": {"en": "Slow"}}
             ],
             "label": {"en": "Mode"}},
            {"key": "voice", "type": "asset", "kinds": ["qwen3_voice"],
             "family": "qwen3_tts", "default": ""}
        ]
    })
}

/// Behaviour of a fake beyond the defaults.
#[derive(Default, Clone)]
pub struct FakeOptions {
    pub model: Option<&'static str>,
    /// Written to the manifest as `languages`.
    pub languages: Option<&'static [&'static str]>,
    pub reject_synthesis: bool,
    /// `/synthesize` answers 500 with this message.
    pub fail_synthesis: Option<&'static str>,
    /// The engine is a process Studio starts, set to a model file that does
    /// not exist. The process would create the file `started` in its folder.
    pub missing_model: bool,
}

pub async fn spawn_fake(fail: Option<&str>) -> Arc<Fake> {
    spawn_fake_with(fail, &FakeOptions::default()).await
}

pub async fn spawn_fake_with(fail: Option<&str>, options: &FakeOptions) -> Arc<Fake> {
    let listener = tokio::net::TcpListener::bind("127.0.0.1:0").await.unwrap();
    let fake = Arc::new(Fake {
        url: format!("http://{}", listener.local_addr().unwrap()),
        describe_calls: AtomicUsize::new(0),
        shutdown_calls: AtomicUsize::new(0),
        synthesize_calls: AtomicUsize::new(0),
        last_params: Mutex::new(Value::Null),
        model: options.model.map(str::to_owned),
        reject_synthesis: options.reject_synthesis,
        fail_synthesis: options.fail_synthesis,
        fail: fail.map(str::to_owned),
    });
    let router = Router::new()
        .route(
            "/health",
            get(|State(fake): State<Arc<Fake>>| async move {
                match &fake.fail {
                    Some(message) => Json(json!({"status": "failed", "message": message})),
                    None => Json(json!({"status": "ready"})),
                }
            }),
        )
        .route(
            "/describe",
            get(|State(fake): State<Arc<Fake>>| async move {
                fake.describe_calls.fetch_add(1, Ordering::SeqCst);
                let mut description = describe_json();
                if let Some(model) = &fake.model {
                    description["model"] = json!(model);
                }
                Json(description)
            }),
        )
        .route(
            "/synthesize",
            post(
                |State(fake): State<Arc<Fake>>, Json(body): Json<Value>| async move {
                    fake.synthesize_calls.fetch_add(1, Ordering::SeqCst);
                    if fake.reject_synthesis {
                        return (
                            StatusCode::BAD_REQUEST,
                            [("content-type", "application/json")],
                            json!({"error": {"code": "invalid_request", "message": "the text has no speakable content"}})
                                .to_string()
                                .into_bytes(),
                        )
                            .into_response();
                    }
                    if let Some(message) = fake.fail_synthesis {
                        return (
                            StatusCode::INTERNAL_SERVER_ERROR,
                            [("content-type", "application/json")],
                            json!({"error": {"code": "synthesis_failed", "message": message}})
                                .to_string()
                                .into_bytes(),
                        )
                            .into_response();
                    }
                    *fake.last_params.lock().unwrap() = body["params"].clone();
                    (
                        StatusCode::OK,
                        [
                            ("content-type", "audio/wav"),
                            ("x-tts-metadata", r#"{"seed":7}"#),
                        ],
                        wav_bytes(),
                    )
                        .into_response()
                },
            ),
        )
        .route(
            "/cancel",
            post(|| async { Json(json!({"cancelled": false})) }),
        )
        .route(
            "/shutdown",
            post(|State(fake): State<Arc<Fake>>| async move {
                fake.shutdown_calls.fetch_add(1, Ordering::SeqCst);
                Json(json!({}))
            }),
        )
        .with_state(fake.clone());
    tokio::spawn(async move {
        let _ = axum::serve(listener, router).await;
    });
    fake
}

// ------------------------------------------------------------- Studio

pub struct EngineDef {
    pub id: &'static str,
    /// The fake reports a failed load with this message.
    pub fail: Option<&'static str>,
    /// A synthesis request for the stopped engine starts it.
    pub start_on_demand: bool,
}

#[derive(Clone, Copy, PartialEq, Eq)]
pub enum Library {
    /// No library folder at all.
    Missing,
    /// An existing folder with no assets.
    Empty,
    /// `voice1` (qwen3_voice, family qwen3_tts) and `lora1` (lora, family
    /// irodori_tts).
    Two,
}

pub struct StudioInner {
    pub root: PathBuf,
    pub url: String,
    pub fakes: BTreeMap<String, Arc<Fake>>,
}

#[derive(Clone)]
pub struct Studio(Arc<StudioInner>);

impl std::ops::Deref for Studio {
    type Target = StudioInner;
    fn deref(&self) -> &StudioInner {
        &self.0
    }
}

impl Studio {
    pub fn url(&self, path: &str) -> String {
        format!("{}{path}", self.url)
    }
    pub fn fake(&self, id: &str) -> &Arc<Fake> {
        &self.fakes[id]
    }
    pub async fn get(&self, path: &str) -> (u16, Value) {
        get_json(&self.url(path)).await
    }
    pub async fn post(&self, path: &str) -> (u16, Value) {
        post_json(&self.url(path), None).await
    }
    pub async fn engine_ready(&self, id: &str) -> bool {
        let (status, body) = self.get("/engines").await;
        assert_eq!(status, 200, "{body}");
        body["engines"]
            .as_array()
            .and_then(|list| list.iter().find(|e| e["id"] == id))
            .unwrap_or_else(|| panic!("engine {id} is not listed: {body}"))["ready"]
            == json!(true)
    }
    /// The library folder of the asset `id`.
    pub fn asset_dir(&self, id: &str) -> PathBuf {
        self.root.join("library").join(id)
    }

    pub async fn teardown(&self) {
        tts_studio_core::headless::stop_gateway().await;
        for _ in 0..20 {
            if std::fs::remove_dir_all(&self.root).is_ok() || !self.root.exists() {
                return;
            }
            tokio::time::sleep(Duration::from_millis(100)).await;
        }
    }
}

fn strip_verbatim(path: &str) -> &str {
    path.strip_prefix(r"\\?\").unwrap_or(path)
}

/// A path in a comparable form: no verbatim prefix, forward slashes, lower case.
pub fn norm(path: impl AsRef<Path>) -> String {
    let text = path.as_ref().to_string_lossy().into_owned();
    strip_verbatim(&text)
        .replace('\\', "/")
        .trim_end_matches('/')
        .to_lowercase()
}

fn write(path: &Path, content: impl AsRef<[u8]>) {
    std::fs::create_dir_all(path.parent().unwrap()).unwrap();
    std::fs::write(path, content).unwrap();
}

fn write_library(root: &Path) {
    let library = root.join("library");
    std::fs::create_dir_all(&library).unwrap();
    let voice = library.join("voice1");
    for name in [
        "adapter_model.safetensors",
        "adapter_config.json",
        "speaker_embedding.safetensors",
        "tts_config.json",
    ] {
        write(&voice.join(name), "{}");
    }
    write(
        &voice.join("asset.json"),
        json!({
            "format": 1, "kind": "qwen3_voice", "name": "Voice One", "family": "qwen3_tts",
            "model": "qwen3-tts-12hz-1.7b-base", "language": "zh",
            "files": {
                "adapter": "adapter_model.safetensors",
                "adapter_config": "adapter_config.json",
                "speaker_embedding": "speaker_embedding.safetensors",
                "tts_config": "tts_config.json"
            }
        })
        .to_string(),
    );
    let lora = library.join("lora1");
    for name in ["adapter_model.safetensors", "adapter_config.json"] {
        write(&lora.join(name), "{}");
    }
    write(
        &lora.join("asset.json"),
        json!({
            "format": 1, "kind": "lora", "name": "Lora One", "family": "irodori_tts",
            "model": "irodori-v4.1-small",
            "files": {
                "adapter": "adapter_model.safetensors",
                "adapter_config": "adapter_config.json"
            }
        })
        .to_string(),
    );
}

/// A free local port, for settings that must name the gateway port up front.
pub fn free_port() -> u16 {
    std::net::TcpListener::bind("127.0.0.1:0")
        .unwrap()
        .local_addr()
        .unwrap()
        .port()
}

/// Builds the Studio folder (engines, settings, library), points the crate at
/// it and starts the gateway. Call once per process.
pub async fn setup(
    defs: &[EngineDef],
    max_running_engines: u32,
    gateway_port: u16,
    library: Library,
) -> Studio {
    setup_with(defs, max_running_engines, gateway_port, library, &[]).await
}

/// [`setup`] with per-engine fake behaviour, keyed by engine id.
pub async fn setup_with(
    defs: &[EngineDef],
    max_running_engines: u32,
    gateway_port: u16,
    library: Library,
    options: &[(&str, FakeOptions)],
) -> Studio {
    let root = std::env::temp_dir().join(format!("tts-studio-it-{:016x}", rand::random::<u64>()));
    std::fs::create_dir_all(&root).unwrap();
    let root = PathBuf::from(strip_verbatim(
        &std::fs::canonicalize(&root).unwrap().to_string_lossy(),
    ));

    let mut fakes = BTreeMap::new();
    let mut engines = Map::new();
    for def in defs {
        let extra = options
            .iter()
            .find(|(id, _)| *id == def.id)
            .map(|(_, extra)| extra.clone())
            .unwrap_or_default();
        let fake = spawn_fake_with(def.fail, &extra).await;
        let mut manifest = json!({"protocol": 1, "id": def.id,
                                  "name": format!("Fake {}", def.id), "version": "0.0.1"});
        if let Some(languages) = extra.languages {
            manifest["languages"] = json!(languages);
        }
        if extra.missing_model {
            manifest["settings"] = json!([{"key": "model", "type": "file",
                "extensions": ["gguf"], "default": "models/absent.gguf"}]);
            manifest["launch"] = json!({"command": "cmd.exe", "args": ["/c", "echo 1> started"]});
        }
        write(
            &root.join("engines").join(def.id).join("engine.json"),
            manifest.to_string(),
        );
        let mode = if extra.missing_model {
            "managed"
        } else {
            "external"
        };
        engines.insert(
            def.id.to_owned(),
            json!({"mode": mode, "url": fake.url, "start_on_demand": def.start_on_demand}),
        );
        fakes.insert(def.id.to_owned(), fake);
    }
    match library {
        Library::Missing => {}
        Library::Empty => std::fs::create_dir_all(root.join("library")).unwrap(),
        Library::Two => write_library(&root),
    }
    write(
        &root.join("user").join("settings.json"),
        json!({
            "gateway": {"host": "127.0.0.1", "port": gateway_port, "auto_start": false},
            "max_running_engines": max_running_engines,
            "engines": engines,
        })
        .to_string(),
    );

    tts_studio_core::headless::set_studio_dir(root.clone()).expect("set the Studio folder");
    let url = tts_studio_core::headless::start_gateway()
        .await
        .expect("start the gateway");
    Studio(Arc::new(StudioInner { root, url, fakes }))
}

// -------------------------------------------------------------- cases

/// Runs named cases one after another against the same Studio. A failing case
/// does not stop the later ones; [`Cases::finish`] fails the test and names
/// every case that failed.
#[derive(Default)]
pub struct Cases {
    failed: Vec<String>,
}

impl Cases {
    pub async fn run<F, Fut>(&mut self, name: &str, studio: &Studio, case: F)
    where
        F: FnOnce(Studio) -> Fut,
        Fut: Future<Output = ()> + Send + 'static,
    {
        let task = tokio::spawn(tokio::time::timeout(
            Duration::from_secs(120),
            case(studio.clone()),
        ));
        match task.await {
            Ok(Ok(())) => println!("case {name}: ok"),
            Ok(Err(_)) => {
                println!("case {name}: timed out");
                self.failed.push(format!("{name} (timed out)"));
            }
            Err(error) => {
                println!("case {name}: panicked ({error})");
                self.failed.push(name.to_owned());
            }
        }
    }

    pub fn finish(self) {
        assert!(
            self.failed.is_empty(),
            "failed cases: {}",
            self.failed.join(", ")
        );
    }
}
