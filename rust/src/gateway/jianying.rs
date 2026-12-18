//! Jianying (CapCut CN) endpoints for the injected bridge.
//!
//! The bridge's menu command registers a task with the selected text and makes
//! sure `/jianying/plugin` is open in Jianying's plugin container. That page
//! stays open for the editor's lifetime: Jianying answers plugin API calls only
//! for the first plugin page of a session, so the page takes tasks one after
//! another from `/jianying/tasks/next`. For each it locks the target text
//! segment, calls `/jianying/speak`, inserts the file at the segment's start in
//! one undoable transaction and reports the outcome back to the task. Speech
//! uses the engine and parameters chosen in the Jianying settings.

use crate::{history, logs, settings};
use anyhow::{ensure, Context, Result};
use axum::{
    body::Bytes,
    extract::{Path, State},
    http::{header, StatusCode},
    response::{IntoResponse, Response},
    routing::{get, post},
    Json, Router,
};
use serde_json::{json, Value};
use std::{
    collections::HashMap,
    path::PathBuf,
    sync::{Arc, Mutex},
    time::Duration,
};
use tokio::sync::{watch, Notify};

const MAX_CHARS: usize = 1000;
/// Bounds the store; finished tasks are only kept for inspection.
const TASK_LIFETIME_MS: i64 = 60 * 60 * 1000;
/// A click nobody picked up within this window is dropped, so it cannot
/// insert audio long after the user moved on.
const CLAIM_WINDOW_MS: i64 = 60 * 1000;
/// Long-poll duration of `/jianying/tasks/next`.
const NEXT_WAIT: Duration = Duration::from_secs(25);
const PLUGIN_PAGE: &str = include_str!("jianying_plugin.html");

/// One menu click. `rank`/`count` place the clicked segment among the
/// segments the menu saw with the same text, ordered by timeline position.
/// `state` moves pending → running (claimed by the page) → done or failed.
#[derive(Clone)]
struct Task {
    text: String,
    rank: Option<u64>,
    count: Option<u64>,
    state: &'static str,
    message: String,
    created_ms: i64,
}

#[derive(Clone)]
pub struct Adapter {
    shutdown: watch::Receiver<bool>,
    tasks: Arc<Mutex<HashMap<String, Task>>>,
    added: Arc<Notify>,
}
impl Adapter {
    pub fn new(shutdown: watch::Receiver<bool>) -> Self {
        Self {
            shutdown,
            tasks: Arc::default(),
            added: Arc::default(),
        }
    }
}

fn reject(operation: &str, status: StatusCode, reason: impl std::fmt::Display) -> Response {
    logs::warn("jianying", format!("{operation} rejected: {reason}"));
    super::failure(status, reason)
}

pub fn router(adapter: Adapter) -> Router {
    Router::new()
        .route("/jianying/speak", post(speak))
        .route("/jianying/settings", get(get_settings).put(put_settings))
        .route("/jianying/tasks", post(create_task))
        .route("/jianying/tasks/next", get(next_task))
        .route("/jianying/tasks/{id}", get(get_task))
        .route("/jianying/tasks/{id}/result", post(finish_task))
        .route("/jianying/plugin", get(plugin_page))
        .with_state(adapter)
}

async fn plugin_page(uri: axum::http::Uri) -> Response {
    logs::info(
        "jianying",
        format!(
            "Jianying opened the plugin page ({})",
            uri.query().unwrap_or_default()
        ),
    );
    (
        [
            (header::CONTENT_TYPE, "text/html; charset=utf-8"),
            (header::CACHE_CONTROL, "no-store"),
        ],
        PLUGIN_PAGE,
    )
        .into_response()
}

fn parse_task(body: &[u8]) -> Result<Task> {
    let request: Value = serde_json::from_slice(body)?;
    let text = parse_text(body)?;
    let rank = request["rank"].as_u64();
    let count = request["count"].as_u64();
    ensure!(
        match (rank, count) {
            (Some(rank), Some(count)) => rank < count,
            (None, None) => true,
            _ => false,
        },
        "rank and count must be given together, with rank < count"
    );
    Ok(Task {
        text,
        rank,
        count,
        state: "pending",
        message: String::new(),
        created_ms: logs::now_ms(),
    })
}

/// `POST /jianying/tasks {"text", "rank"?, "count"?}` → `{"id"}`.
async fn create_task(State(adapter): State<Adapter>, body: Bytes) -> Response {
    let task = match parse_task(&body) {
        Ok(task) => task,
        Err(e) => return reject("dubbing task", StatusCode::BAD_REQUEST, format!("{e:#}")),
    };
    let id = format!("{}-{:08x}", task.created_ms, rand::random::<u32>());
    logs::info(
        "jianying",
        format!(
            "received dubbing task {id} ({} characters)",
            task.text.chars().count()
        ),
    );
    let mut tasks = adapter.tasks.lock().unwrap();
    tasks.retain(|_, t| task.created_ms - t.created_ms < TASK_LIFETIME_MS);
    tasks.insert(id.clone(), task);
    adapter.added.notify_waiters();
    Json(json!({"id": id})).into_response()
}

/// Hands out the oldest pending task and marks it running. Pending tasks
/// older than the claim window fail instead.
fn claim(tasks: &mut HashMap<String, Task>, now_ms: i64) -> Option<(String, Task)> {
    for task in tasks.values_mut() {
        if task.state == "pending" && now_ms - task.created_ms >= CLAIM_WINDOW_MS {
            task.state = "failed";
            task.message =
                "the Jianying plugin page did not pick up the task in time; abandoned".into();
            logs::warn(
                "jianying",
                "a dubbing task timed out before Jianying picked it up",
            );
        }
    }
    let (id, task) = tasks
        .iter_mut()
        .filter(|(_, t)| t.state == "pending")
        .min_by_key(|(_, t)| t.created_ms)?;
    task.state = "running";
    Some((id.clone(), task.clone()))
}

/// `GET /jianying/tasks/next` → `{"id", "text", "rank", "count"}`, or 204
/// when no task arrives within the long-poll window.
async fn next_task(State(adapter): State<Adapter>) -> Response {
    let deadline = tokio::time::Instant::now() + NEXT_WAIT;
    loop {
        // Register interest before looking, so a task added in between wakes us.
        let added = adapter.added.notified();
        if let Some((id, t)) = claim(&mut adapter.tasks.lock().unwrap(), logs::now_ms()) {
            return Json(json!({"id": id, "text": t.text, "rank": t.rank, "count": t.count}))
                .into_response();
        }
        if tokio::time::timeout_at(deadline, added).await.is_err() || *adapter.shutdown.borrow() {
            return StatusCode::NO_CONTENT.into_response();
        }
    }
}

/// `GET /jianying/tasks/{id}` → `{"text", "rank", "count", "state", "message"}`.
async fn get_task(State(adapter): State<Adapter>, Path(id): Path<String>) -> Response {
    match adapter.tasks.lock().unwrap().get(&id) {
        Some(t) => Json(json!({
            "text": t.text, "rank": t.rank, "count": t.count,
            "state": t.state, "message": t.message,
        }))
        .into_response(),
        None => super::failure(StatusCode::NOT_FOUND, "unknown task"),
    }
}

/// `POST /jianying/tasks/{id}/result {"ok": bool, "message": "..."}` from the
/// plugin page. The message is the reason shown to the user on failure.
async fn finish_task(
    State(adapter): State<Adapter>,
    Path(id): Path<String>,
    body: Bytes,
) -> Response {
    let Ok(result) = serde_json::from_slice::<Value>(&body) else {
        return super::failure(StatusCode::BAD_REQUEST, "invalid JSON");
    };
    let ok = result["ok"].as_bool().unwrap_or(false);
    let message: String = result["message"]
        .as_str()
        .unwrap_or_default()
        .chars()
        .take(2000)
        .collect();
    let mut tasks = adapter.tasks.lock().unwrap();
    let Some(task) = tasks.get_mut(&id) else {
        return super::failure(StatusCode::NOT_FOUND, "unknown task");
    };
    task.state = if ok { "done" } else { "failed" };
    task.message = message;
    if ok {
        logs::info(
            "jianying",
            format!("inserted the dubbing: {}", task.message),
        );
    } else {
        logs::warn(
            "jianying",
            format!("failed to insert the dubbing: {}", task.message),
        );
    }
    StatusCode::NO_CONTENT.into_response()
}

fn settings_value() -> Value {
    let settings = settings::current().jianying;
    json!({"engine": settings.engine, "params": settings.params, "save_history": settings.save_history})
}

async fn get_settings() -> Json<Value> {
    Json(settings_value())
}

async fn put_settings(body: Bytes) -> Response {
    let apply = || -> Result<()> {
        let value: Value = serde_json::from_slice(&body)?;
        let engine = value["engine"]
            .as_str()
            .context("engine is required")?
            .to_owned();
        let params = value["params"].as_object().cloned().unwrap_or_default();
        ensure!(
            crate::engine::installed()
                .iter()
                .any(|e| e.manifest.id == engine),
            "unknown engine {engine}"
        );
        if let Some(description) = crate::engine::description(&engine) {
            crate::engine::spec::normalize(&description.params, &params)?;
        }
        settings::update(|s| {
            s.jianying.engine = Some(engine);
            s.jianying.params = params;
            if let Some(save) = value["save_history"].as_bool() {
                s.jianying.save_history = save;
            }
        })?;
        Ok(())
    };
    match apply() {
        Ok(()) => Json(settings_value()).into_response(),
        Err(e) => reject("settings", StatusCode::BAD_REQUEST, format!("{e:#}")),
    }
}

fn parse_text(body: &[u8]) -> Result<String> {
    let request: Value = serde_json::from_slice(body)?;
    let text = request["text"].as_str().context("text is required")?.trim();
    ensure!(
        !text.is_empty() && text.chars().count() <= MAX_CHARS,
        "text must contain 1..{MAX_CHARS} characters"
    );
    Ok(text.to_owned())
}

/// Imported clips keep referring to their file, so clips get their own folder
/// that deleting history records never touches.
fn clip_directory() -> PathBuf {
    settings::resolve(&settings::current().output_dir).join("jianying")
}

fn write_clip(wav: &[u8]) -> Result<PathBuf> {
    let directory = clip_directory();
    std::fs::create_dir_all(&directory)
        .with_context(|| format!("cannot create {}", directory.display()))?;
    let path = directory.join(format!(
        "{}-{:04x}.wav",
        logs::now_ms(),
        rand::random::<u16>()
    ));
    std::fs::write(&path, wav).with_context(|| format!("cannot write {}", path.display()))?;
    Ok(path)
}

/// `POST /jianying/speak {"text": ...}` → `{"path": ..., "duration_ms": ...}`.
async fn speak(State(adapter): State<Adapter>, body: Bytes) -> Response {
    let text = match parse_text(&body) {
        Ok(text) => text,
        Err(e) => return reject("dubbing", StatusCode::BAD_REQUEST, format!("{e:#}")),
    };
    if *adapter.shutdown.borrow() {
        return reject(
            "dubbing",
            StatusCode::SERVICE_UNAVAILABLE,
            "the gateway is shutting down",
        );
    }
    let config = settings::current().jianying;
    let Some(engine) = config.engine else {
        return reject(
            "dubbing",
            StatusCode::CONFLICT,
            "select an engine on the Jianying page in Studio first",
        );
    };
    logs::info(
        "jianying",
        format!(
            "received a dubbing request ({} characters)",
            text.chars().count()
        ),
    );
    // A client that disconnects drops this future, which cancels the request;
    // stopping the gateway does the same.
    let mut shutdown = adapter.shutdown.clone();
    let cancel = tokio_util::sync::CancellationToken::new();
    let result = tokio::select! {
        _ = shutdown.wait_for(|stopped| *stopped) => Err(anyhow::anyhow!("the gateway stopped")),
        result = history::generate("jianying", &engine, &text, &config.params, config.save_history, &cancel) => result,
    };
    let saved = result.and_then(|(synthesis, _)| {
        let path = write_clip(&synthesis.wav)?;
        Ok((path, (synthesis.duration_secs * 1000.0).round() as u64))
    });
    match saved {
        Ok((path, duration_ms)) => {
            logs::info("jianying", "dubbing finished");
            Json(json!({"path": path, "duration_ms": duration_ms})).into_response()
        }
        Err(e) => {
            logs::error("jianying", format!("dubbing failed: {e:#}"));
            super::failure(StatusCode::UNPROCESSABLE_ENTITY, format!("{e:#}"))
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn parses_trimmed_text() {
        assert_eq!(
            parse_text(r#"{"text":"  你好 "}"#.as_bytes()).unwrap(),
            "你好"
        );
        assert!(parse_text(br#"{"text":"   "}"#).is_err());
        assert!(parse_text(br#"{}"#).is_err());
        let long = json!({"text": "字".repeat(MAX_CHARS + 1)}).to_string();
        assert!(parse_text(long.as_bytes()).is_err());
    }

    #[test]
    fn claims_oldest_pending_and_drops_stale_clicks() {
        let task = |created_ms| Task {
            created_ms,
            ..parse_task(br#"{"text":"a"}"#).unwrap()
        };
        let mut tasks = HashMap::from([
            ("stale".to_owned(), task(0)),
            ("old".to_owned(), task(CLAIM_WINDOW_MS)),
            ("new".to_owned(), task(CLAIM_WINDOW_MS + 5)),
        ]);
        let now = CLAIM_WINDOW_MS + 10;
        assert_eq!(claim(&mut tasks, now).unwrap().0, "old");
        assert_eq!(tasks["stale"].state, "failed");
        assert_eq!(tasks["old"].state, "running");
        assert_eq!(claim(&mut tasks, now).unwrap().0, "new");
        assert!(claim(&mut tasks, now).is_none());
    }

    #[test]
    fn task_position_needs_rank_below_count() {
        let task = parse_task(br#"{"text":"a","rank":1,"count":2}"#).unwrap();
        assert_eq!(
            (task.rank, task.count, task.state),
            (Some(1), Some(2), "pending")
        );
        assert!(parse_task(br#"{"text":"a"}"#).unwrap().rank.is_none());
        assert!(parse_task(br#"{"text":"a","rank":2,"count":2}"#).is_err());
        assert!(parse_task(br#"{"text":"a","rank":0}"#).is_err());
        assert!(parse_task(br#"{"rank":0,"count":1}"#).is_err());
    }
}
