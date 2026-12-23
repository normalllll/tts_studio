//! Local HTTP gateway: a unified `/tts` endpoint over every engine plus the
//! Jianying endpoints used by the injected bridge.

pub mod jianying;

use crate::{
    api::{
        engines::EnginePhase,
        problem::{Problem, ProblemCode},
        studio::{GatewayPhase, GatewayStatus},
    },
    assets::{self, AssetKind},
    engine::{spec::ParamKind, StartError},
    history, logs, settings,
};
use axum::{
    body::Bytes,
    extract::{Path, Query},
    http::{header, StatusCode},
    response::{IntoResponse, Response},
    routing::{get, post},
    Json, Router,
};
use serde_json::{json, Value};
use std::{
    collections::HashMap,
    net::{IpAddr, SocketAddr},
    sync::{Mutex, OnceLock},
};
use tokio::sync::{broadcast, watch};

struct Running {
    shutdown: watch::Sender<bool>,
    task: tokio::task::JoinHandle<()>,
}

struct Gateway {
    status: GatewayStatus,
    running: Option<Running>,
}

fn gateway() -> &'static Mutex<Gateway> {
    static GATEWAY: OnceLock<Mutex<Gateway>> = OnceLock::new();
    GATEWAY.get_or_init(|| {
        Mutex::new(Gateway {
            status: GatewayStatus {
                phase: GatewayPhase::Stopped,
                url: None,
                port: None,
                error: None,
                problem: None,
            },
            running: None,
        })
    })
}
fn events() -> &'static broadcast::Sender<GatewayStatus> {
    static EVENTS: OnceLock<broadcast::Sender<GatewayStatus>> = OnceLock::new();
    EVENTS.get_or_init(|| broadcast::channel(32).0)
}
pub fn subscribe() -> broadcast::Receiver<GatewayStatus> {
    events().subscribe()
}
pub fn status() -> GatewayStatus {
    gateway().lock().unwrap().status.clone()
}
fn set_status(state: &mut Gateway, status: GatewayStatus) {
    state.status = status.clone();
    let _ = events().send(status);
}

pub async fn start() -> anyhow::Result<GatewayStatus> {
    stop().await;
    let config = settings::current().gateway;
    let ip: IpAddr = config.host.parse()?;
    let address = SocketAddr::new(ip, config.port);
    let listener = match tokio::net::TcpListener::bind(address).await {
        Ok(listener) => listener,
        Err(error) => {
            logs::error("studio", format!("cannot listen on {address}: {error}"));
            // Windows denies access to ports it has reserved.
            let problem = matches!(
                error.kind(),
                std::io::ErrorKind::AddrInUse | std::io::ErrorKind::PermissionDenied
            )
            .then(|| Problem::new(ProblemCode::PortInUse, address.to_string()));
            let error = match &problem {
                Some(problem) => anyhow::Error::from(problem.clone()),
                None => anyhow::anyhow!("cannot listen on {address}: {error}"),
            };
            let mut state = gateway().lock().unwrap();
            set_status(
                &mut state,
                GatewayStatus {
                    phase: GatewayPhase::Failed,
                    url: None,
                    port: None,
                    error: Some(error.to_string()),
                    problem,
                },
            );
            return Err(error);
        }
    };
    let bound = listener.local_addr()?;
    let reachable = if bound.ip().is_unspecified() {
        SocketAddr::new(
            if bound.is_ipv4() {
                "127.0.0.1".parse().unwrap()
            } else {
                "::1".parse().unwrap()
            },
            bound.port(),
        )
    } else {
        bound
    };
    let url = format!("http://{reachable}");
    let (shutdown, signal) = watch::channel(false);
    let router = Router::new()
        .route("/health", get(health))
        .route("/assets", get(assets))
        .route("/engines/{id}/start", post(start_engine))
        .route("/engines/{id}/stop", post(stop_engine))
        .route("/engines", get(engines))
        .route("/tts", post(tts))
        .merge(jianying::router(jianying::Adapter::new(signal.clone())));
    let mut stop_signal = signal;
    let task = tokio::spawn(async move {
        let server = axum::serve(listener, router).with_graceful_shutdown(async move {
            let _ = stop_signal.wait_for(|stopped| *stopped).await;
        });
        if let Err(error) = server.await {
            logs::error(
                "studio",
                format!("the gateway exited unexpectedly: {error}"),
            );
            let mut state = gateway().lock().unwrap();
            set_status(
                &mut state,
                GatewayStatus {
                    phase: GatewayPhase::Failed,
                    url: None,
                    port: None,
                    error: Some(error.to_string()),
                    problem: None,
                },
            );
        }
    });
    logs::info("studio", format!("gateway started: {url}"));
    let status = GatewayStatus {
        phase: GatewayPhase::Running,
        url: Some(url),
        port: Some(bound.port()),
        error: None,
        problem: None,
    };
    let mut state = gateway().lock().unwrap();
    state.running = Some(Running { shutdown, task });
    set_status(&mut state, status.clone());
    Ok(status)
}

pub async fn stop() {
    let running = gateway().lock().unwrap().running.take();
    if let Some(running) = running {
        let _ = running.shutdown.send(true);
        let _ = tokio::time::timeout(std::time::Duration::from_secs(5), running.task).await;
        logs::info("studio", "gateway stopped");
    }
    let mut state = gateway().lock().unwrap();
    set_status(
        &mut state,
        GatewayStatus {
            phase: GatewayPhase::Stopped,
            url: None,
            port: None,
            error: None,
            problem: None,
        },
    );
}

async fn engines() -> Json<Value> {
    let snapshots = crate::engine::snapshots();
    let list: Vec<Value> = crate::engine::installed()
        .into_iter()
        .map(|engine| {
            let snapshot = snapshots.iter().find(|s| s.id == engine.manifest.id);
            json!({
                "id": engine.manifest.id,
                "name": engine.manifest.name,
                "version": engine.manifest.version,
                "languages": engine.manifest.languages,
                "ready": snapshot.is_some_and(|s| s.phase == crate::api::engines::EnginePhase::Ready),
                "describe": crate::engine::description(&engine.manifest.id).map(|d| serde_json::to_value(&*d).unwrap_or_default()),
            })
        })
        .collect();
    Json(json!({"engines": list}))
}

async fn health() -> Json<Value> {
    Json(json!({"status": "ok", "version": env!("CARGO_PKG_VERSION")}))
}

/// `GET /assets?engine=<id>&kind=<kind>`: the asset library, optionally only
/// what a running engine can use and only one kind.
async fn assets(Query(query): Query<HashMap<String, String>>) -> Response {
    let kind = match query.get("kind") {
        Some(kind) => match AssetKind::parse(kind) {
            Ok(kind) => Some(kind),
            Err(_) => {
                let valid: Vec<_> = AssetKind::ALL.iter().map(|kind| kind.id()).collect();
                return failure(
                    StatusCode::BAD_REQUEST,
                    format!(
                        "unknown asset kind '{kind}'; valid kinds: {}",
                        valid.join(", ")
                    ),
                );
            }
        },
        None => None,
    };
    let accepted = match query.get("engine") {
        Some(id) => {
            if !crate::engine::is_installed(id) {
                return failure(StatusCode::NOT_FOUND, unknown_engine(id));
            }
            match crate::engine::description(id) {
                Some(description) => Some(description),
                None => {
                    return failure(
                        StatusCode::CONFLICT,
                        format!("engine '{id}' is not running; start it with POST /engines/{id}/start to filter assets by it"),
                    )
                }
            }
        }
        None => None,
    };
    let (assets, problems) = assets::list(&assets::root());
    for problem in problems {
        logs::warn("studio", problem);
    }
    let list: Vec<Value> = assets
        .iter()
        .filter(|asset| kind.is_none_or(|kind| asset.manifest.kind == kind))
        .filter(|asset| {
            accepted.as_ref().is_none_or(|description| {
                let model_fits = match (&description.model, &asset.manifest.model) {
                    (Some(running), Some(trained)) => running == trained,
                    _ => true,
                };
                model_fits
                    && description.params.iter().any(|param| match &param.kind {
                        ParamKind::Asset { kinds, family } => {
                            assets::accepts(&asset.manifest, kinds, family.as_deref())
                        }
                        _ => false,
                    })
            })
        })
        .map(|asset| {
            let manifest = &asset.manifest;
            json!({
                "id": asset.id,
                "kind": manifest.kind.id(),
                "name": manifest.name,
                "family": manifest.family,
                "base_model": manifest.model,
                "language": manifest.language,
                "path": asset.directory.to_string_lossy(),
            })
        })
        .collect();
    Json(json!({"assets": list})).into_response()
}

fn unknown_engine(id: &str) -> String {
    let available: Vec<_> = crate::engine::installed()
        .into_iter()
        .map(|engine| engine.manifest.id)
        .collect();
    format!(
        "engine '{id}' not found; available: {}",
        available.join(", ")
    )
}

/// `POST /engines/{id}/start`: waits until the engine is ready or failed.
async fn start_engine(Path(id): Path<String>) -> Response {
    match crate::engine::start_and_wait(&id).await {
        Ok(()) => Json(json!({"engine": id, "ready": true})).into_response(),
        Err(StartError::NotFound) => failure(StatusCode::NOT_FOUND, unknown_engine(&id)),
        Err(StartError::Refused(message)) => failure(StatusCode::CONFLICT, message),
        Err(StartError::LimitReached(message)) => (
            StatusCode::CONFLICT,
            Json(json!({"error": {
                "message": format!("{message}; stop one with POST /engines/<id>/stop first"),
                "code": "engine_limit_reached",
                "detail": message,
            }})),
        )
            .into_response(),
        Err(StartError::Failed(problem)) => coded(
            StatusCode::UNPROCESSABLE_ENTITY,
            &problem,
            problem.code.id(),
        ),
    }
}

/// `POST /engines/{id}/stop`; stopping an engine that is not running is fine.
async fn stop_engine(Path(id): Path<String>) -> Response {
    if !crate::engine::is_installed(&id) {
        return failure(StatusCode::NOT_FOUND, unknown_engine(&id));
    }
    let running = crate::engine::snapshots()
        .iter()
        .any(|s| s.id == id && s.phase != EnginePhase::Stopped);
    if running {
        if let Err(error) = crate::engine::stop(&id).await {
            return failure(StatusCode::INTERNAL_SERVER_ERROR, format!("{error:#}"));
        }
    }
    Json(json!({"engine": id, "ready": false})).into_response()
}

fn failure(status: StatusCode, message: impl std::fmt::Display) -> Response {
    coded(status, message, None)
}

/// An error answer; `code` tells programs which known problem it is.
fn coded(status: StatusCode, message: impl std::fmt::Display, code: Option<String>) -> Response {
    let mut error = json!({"message": message.to_string()});
    if let Some(code) = code {
        error["code"] = code.into();
    }
    (status, Json(json!({"error": error}))).into_response()
}

/// `POST /tts {"engine": id, "text": ..., "params": {...}, "record": bool}` → WAV.
async fn tts(body: Bytes) -> Response {
    let request: Value = match serde_json::from_slice(&body) {
        Ok(value) => value,
        Err(error) => return failure(StatusCode::BAD_REQUEST, error),
    };
    let Some(engine) = request["engine"].as_str() else {
        return failure(StatusCode::BAD_REQUEST, "engine is required");
    };
    let Some(text) = request["text"].as_str() else {
        return failure(StatusCode::BAD_REQUEST, "text is required");
    };
    let params = request["params"].as_object().cloned().unwrap_or_default();
    let record = request["record"].as_bool().unwrap_or(false);
    // A client that disconnects drops this future, which cancels the request.
    match history::generate(
        "gateway",
        engine,
        text,
        &params,
        record,
        &Default::default(),
    )
    .await
    {
        Ok((synthesis, _)) => {
            let metadata = json!({"params": synthesis.params, "engine": synthesis.metadata,
                "duration_secs": synthesis.duration_secs, "elapsed_secs": synthesis.elapsed_secs});
            let mut response = synthesis.wav.into_response();
            let headers = response.headers_mut();
            headers.insert(header::CONTENT_TYPE, "audio/wav".parse().unwrap());
            if let Ok(value) = ascii_json(&metadata).parse() {
                headers.insert("x-tts-metadata", value);
            }
            response
        }
        Err(error) => coded(
            StatusCode::UNPROCESSABLE_ENTITY,
            format!("{error:#}"),
            Problem::of(&error).and_then(|problem| problem.code.id()),
        ),
    }
}

/// JSON with non-ASCII characters escaped, so it is a valid header value.
fn ascii_json(value: &Value) -> String {
    let mut output = String::new();
    for c in value.to_string().chars() {
        if c.is_ascii() {
            output.push(c);
        } else {
            let mut buffer = [0u16; 2];
            for unit in c.encode_utf16(&mut buffer) {
                output.push_str(&format!("\\u{unit:04x}"));
            }
        }
    }
    output
}
