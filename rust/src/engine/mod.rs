//! Engine registry: discovery, process/connection lifecycle and the shared
//! synthesis queue used by the UI, the gateway and the Jianying adapter.
//!
//! A request is bound to one run of an engine (its generation) before it
//! queues, and its parameters are validated against that run's description.
//! When the run ends (stop, crash, restart) every request bound to it fails;
//! requests never carry over to a later run. The engine stays occupied until
//! it has actually finished with a request, also after the caller cancelled
//! it, so at most one request per engine is ever in progress.

pub mod diagnose;
pub mod manifest;
pub(crate) mod process;
pub mod spec;

use crate::{
    api::{
        engines::{EnginePhase, EngineSnapshot},
        problem::{Problem, ProblemCode},
    },
    logs, models,
    settings::{self, EngineMode},
};
use anyhow::{bail, ensure, Context, Result};
use bytes::{Bytes, BytesMut};
use manifest::{InstalledEngine, PROTOCOL_VERSION};
use serde::{Deserialize, Serialize};
use serde_json::{json, Map, Value};
use spec::{ParamGroup, ParamSpec};
use std::{
    collections::BTreeMap,
    sync::{
        atomic::{AtomicU32, Ordering},
        Arc, Mutex, OnceLock,
    },
    time::{Duration, Instant},
};
use tokio::sync::{broadcast, oneshot, watch, OwnedSemaphorePermit, Semaphore};
use tokio_util::sync::CancellationToken;

/// Requests waiting behind the one being synthesized, per engine.
const MAX_WAITING: u32 = 16;
const SYNTHESIS_TIMEOUT: Duration = Duration::from_secs(30 * 60);
const MAX_AUDIO_BYTES: usize = 512 * 1024 * 1024;
const RUN_ENDED: &str = "the engine stopped, so the request was aborted";

/// The caller cancelled the request.
#[derive(Debug)]
pub struct Cancelled;
impl std::fmt::Display for Cancelled {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        f.write_str("cancelled")
    }
}
impl std::error::Error for Cancelled {}

pub fn is_cancelled(error: &anyhow::Error) -> bool {
    error.chain().any(|cause| cause.is::<Cancelled>())
}

/// Who asked for an engine to start; only the user may displace other
/// engines to stay within the running limit.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Origin {
    User,
    AutoStart,
    Request,
}

/// Generation and phase of a slot, for tasks that wait on a run.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
struct Run {
    generation: u64,
    phase: EnginePhase,
}

/// `GET /describe` response.
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Description {
    pub protocol: u32,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub name: Option<String>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub version: Option<String>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub max_text_chars: Option<usize>,
    /// The base model the engine has loaded, as assets name it in `model`.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub model: Option<String>,
    /// The precision the weights are loaded in, which the setting can leave
    /// to the engine.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub weight_precision: Option<String>,
    #[serde(default)]
    pub groups: Vec<ParamGroup>,
    pub params: Vec<ParamSpec>,
}

#[derive(Debug)]
pub struct Synthesis {
    pub wav: Bytes,
    pub original: Option<Bytes>,
    pub metadata: Value,
    pub params: Map<String, Value>,
    pub sample_rate: u32,
    pub duration_secs: f64,
    pub elapsed_secs: f64,
}

struct Slot {
    installed: InstalledEngine,
    snapshot: EngineSnapshot,
    description: Option<Arc<Description>>,
    generation: u64,
    kill: Option<oneshot::Sender<()>>,
    exited: Option<watch::Receiver<bool>>,
    gate: Arc<Semaphore>,
    waiting: Arc<AtomicU32>,
    run: watch::Sender<Run>,
    /// The last known problem in the output of the current run.
    printed: Printed,
}

type Printed = Arc<Mutex<diagnose::Printed>>;

#[derive(Default)]
struct Registry {
    slots: BTreeMap<String, Slot>,
    problems: Vec<String>,
}

fn registry() -> &'static Mutex<Registry> {
    static REGISTRY: OnceLock<Mutex<Registry>> = OnceLock::new();
    REGISTRY.get_or_init(Default::default)
}
fn events() -> &'static broadcast::Sender<EngineSnapshot> {
    static EVENTS: OnceLock<broadcast::Sender<EngineSnapshot>> = OnceLock::new();
    EVENTS.get_or_init(|| broadcast::channel(256).0)
}
pub fn subscribe() -> broadcast::Receiver<EngineSnapshot> {
    events().subscribe()
}

pub fn http() -> &'static reqwest::Client {
    static CLIENT: OnceLock<reqwest::Client> = OnceLock::new();
    // Engines are local services; system proxies must never intercept them.
    CLIENT.get_or_init(|| {
        reqwest::Client::builder()
            .no_proxy()
            .build()
            .expect("HTTP client")
    })
}

fn empty_snapshot(id: &str) -> EngineSnapshot {
    EngineSnapshot {
        id: id.to_owned(),
        phase: EnginePhase::Stopped,
        message: None,
        problem: None,
        base_url: None,
        process_id: None,
        busy: false,
        waiting: 0,
        description_json: None,
    }
}

fn publish(slot: &Slot) {
    let run = Run {
        generation: slot.generation,
        phase: slot.snapshot.phase,
    };
    slot.run
        .send_if_modified(|current| std::mem::replace(current, run) != run);
    let _ = events().send(slot.snapshot.clone());
}

fn with_slot<T>(id: &str, change: impl FnOnce(&mut Slot) -> Result<T>) -> Result<T> {
    let mut registry = registry().lock().unwrap();
    let slot = registry
        .slots
        .get_mut(id)
        .with_context(|| format!("unknown engine {id}"))?;
    change(slot)
}

/// Updates a slot only while `generation` still identifies the same run, so a
/// late task from an earlier start cannot overwrite a newer state.
fn update_if_current(id: &str, generation: u64, change: impl FnOnce(&mut Slot)) -> bool {
    let mut registry = registry().lock().unwrap();
    match registry.slots.get_mut(id) {
        Some(slot) if slot.generation == generation => {
            change(slot);
            publish(slot);
            true
        }
        _ => false,
    }
}

/// Rescans engine directories. Running engines keep their state; engines that
/// disappeared are stopped first by the caller.
pub fn rescan() -> Vec<String> {
    let roots: Vec<_> = settings::current()
        .engine_dirs
        .iter()
        .map(|dir| settings::resolve(dir))
        .collect();
    let (found, problems) = manifest::discover(&roots);
    for problem in &problems {
        logs::warn("studio", problem.clone());
    }
    let mut registry = registry().lock().unwrap();
    let mut slots = BTreeMap::new();
    for installed in found {
        let id = installed.manifest.id.clone();
        let slot = match registry.slots.remove(&id) {
            Some(mut slot) => {
                slot.installed = installed;
                slot
            }
            None => Slot {
                snapshot: empty_snapshot(&id),
                installed,
                description: None,
                generation: 0,
                kill: None,
                exited: None,
                gate: Arc::new(Semaphore::new(1)),
                waiting: Arc::new(AtomicU32::new(0)),
                run: watch::channel(Run {
                    generation: 0,
                    phase: EnginePhase::Stopped,
                })
                .0,
                printed: Default::default(),
            },
        };
        slots.insert(id, slot);
    }
    for (id, mut slot) in std::mem::take(&mut registry.slots) {
        // Removed from disk while running: keep it until stopped.
        if slot.snapshot.phase != EnginePhase::Stopped {
            slots.insert(id, slot);
        } else {
            slot.generation += 1;
        }
    }
    registry.slots = slots;
    registry.problems = problems.clone();
    problems
}

pub fn installed() -> Vec<InstalledEngine> {
    registry()
        .lock()
        .unwrap()
        .slots
        .values()
        .map(|slot| slot.installed.clone())
        .collect()
}
pub fn problems() -> Vec<String> {
    registry().lock().unwrap().problems.clone()
}
pub fn snapshots() -> Vec<EngineSnapshot> {
    registry()
        .lock()
        .unwrap()
        .slots
        .values()
        .map(|slot| slot.snapshot.clone())
        .collect()
}
pub fn description(id: &str) -> Option<Arc<Description>> {
    registry()
        .lock()
        .unwrap()
        .slots
        .get(id)
        .and_then(|slot| slot.description.clone())
}

/// A running engine that has to stop before another one can start.
#[derive(Debug, Clone)]
pub struct Displaced {
    pub id: String,
    pub name: String,
    /// Synthesizing or with requests waiting.
    pub busy: bool,
}

/// Engines that starting `id` would stop to stay within
/// `max_running_engines`, idle ones first.
pub fn displaced(id: &str) -> Vec<Displaced> {
    let limit = settings::current().max_running_engines as usize;
    if limit == 0 {
        return Vec::new();
    }
    let registry = registry().lock().unwrap();
    let mut running: Vec<Displaced> = registry
        .slots
        .iter()
        .filter(|(other, slot)| {
            other.as_str() != id
                && matches!(
                    slot.snapshot.phase,
                    EnginePhase::Starting | EnginePhase::Ready
                )
        })
        .map(|(other, slot)| Displaced {
            id: other.clone(),
            name: slot.installed.manifest.name.clone(),
            busy: slot.gate.available_permits() == 0 || slot.waiting.load(Ordering::SeqCst) > 0,
        })
        .collect();
    let excess = (running.len() + 1).saturating_sub(limit);
    running.sort_by_key(|engine| engine.busy);
    running.truncate(excess);
    running
}

/// Starts a run and returns its generation. Over the running limit, a start
/// by the user stops the displaced engines (cancelling their requests); any
/// other start fails instead of interrupting an engine in use.
pub async fn start(id: &str, origin: Origin) -> Result<u64> {
    with_slot(id, |slot| {
        ensure!(
            matches!(
                slot.snapshot.phase,
                EnginePhase::Stopped | EnginePhase::Failed
            ),
            "engine is already running"
        );
        Ok(())
    })?;
    let config = settings::current()
        .engines
        .get(id)
        .cloned()
        .unwrap_or_default();
    // Before anything is stopped for it: an engine without its model would
    // only fail after its process has loaded.
    if config.mode == EngineMode::Managed {
        if let Some(path) = models::missing_model(id) {
            let problem = Problem::new(ProblemCode::ModelNotInstalled, path.display().to_string());
            logs::error(id, format!("not started: {problem}"));
            with_slot(id, |slot| {
                slot.generation += 1;
                slot.description = None;
                slot.snapshot = failed(id, &problem);
                publish(slot);
                Ok(())
            })?;
            return Err(problem.into());
        }
    }
    let displaced = displaced(id);
    if !displaced.is_empty() {
        let names: Vec<_> = displaced
            .iter()
            .map(|engine| engine.name.as_str())
            .collect();
        ensure!(
            origin == Origin::User,
            "{} already running: the limit of concurrently running engines is reached",
            names.join(", ")
        );
        for engine in &displaced {
            logs::info(&engine.id, "stopping to start another engine");
            stop(&engine.id).await?;
        }
    }
    let printed = Printed::default();
    let (installed, generation) = with_slot(id, |slot| {
        ensure!(
            matches!(
                slot.snapshot.phase,
                EnginePhase::Stopped | EnginePhase::Failed
            ),
            "engine is already running"
        );
        slot.generation += 1;
        slot.description = None;
        slot.printed = printed.clone();
        slot.snapshot = EngineSnapshot {
            phase: EnginePhase::Starting,
            message: Some("starting".into()),
            ..empty_snapshot(id)
        };
        publish(slot);
        Ok((slot.installed.clone(), slot.generation))
    })?;
    let fail = |error: anyhow::Error| {
        let message = format!("{error:#}");
        logs::error(id, format!("failed to start: {message}"));
        update_if_current(id, generation, |slot| {
            slot.snapshot.phase = EnginePhase::Failed;
            slot.snapshot.problem = Problem::of(&error).cloned();
            slot.snapshot.message = Some(message.clone());
        });
        error
    };
    let url = match config.mode {
        EngineMode::Managed => {
            let launch = installed
                .manifest
                .launch
                .clone()
                .context("this engine has no launch command; use external service mode")
                .map_err(fail)?;
            let values = spec::normalize(&installed.manifest.settings, &config.settings)
                .context("invalid startup settings")
                .map_err(fail)?;
            let port = process::free_port().map_err(fail)?;
            let child = process::spawn(&installed, &launch, port, &values, {
                let printed = printed.clone();
                move |line| {
                    printed.lock().unwrap().observe(line);
                }
            })
            .map_err(fail)?;
            let pid = child.id();
            let url = format!("http://127.0.0.1:{port}");
            let (kill, kill_signal) = oneshot::channel();
            let (exited_sender, exited) = watch::channel(false);
            update_if_current(id, generation, |slot| {
                slot.kill = Some(kill);
                slot.exited = Some(exited);
                slot.snapshot.process_id = pid;
                slot.snapshot.base_url = Some(url.clone());
                slot.snapshot.message = Some("loading the model".into());
            });
            logs::info(
                id,
                format!(
                    "process started (PID {}) on port {port}",
                    pid.unwrap_or_default()
                ),
            );
            tokio::spawn(monitor(
                id.to_owned(),
                generation,
                child,
                kill_signal,
                exited_sender,
            ));
            url
        }
        EngineMode::External => {
            let url = config.url.trim().trim_end_matches('/').to_owned();
            if url.is_empty() {
                return Err(fail(
                    Problem::new(ProblemCode::EngineUnreachable, "no address is set").into(),
                ));
            }
            update_if_current(id, generation, |slot| {
                slot.snapshot.base_url = Some(url.clone());
                slot.snapshot.message = Some("connecting".into());
            });
            url
        }
    };
    let timeout = Duration::from_secs(installed.manifest.startup_timeout_secs.max(5));
    tokio::spawn(supervise(
        id.to_owned(),
        generation,
        url,
        timeout,
        config.mode,
    ));
    Ok(generation)
}

fn failed(id: &str, problem: &Problem) -> EngineSnapshot {
    EngineSnapshot {
        phase: EnginePhase::Failed,
        message: Some(problem.to_string()),
        problem: Some(problem.clone()),
        ..empty_snapshot(id)
    }
}

/// The known problem behind a failure of a run: what the engine `answered`,
/// or printed, or what is wrong with its model file.
async fn explain(id: &str, generation: u64, answered: &str, exited: bool) -> Option<Problem> {
    // Output arrives through a pipe of its own, possibly after the answer.
    tokio::time::sleep(Duration::from_millis(150)).await;
    let (printed, starting) = with_slot(id, |slot| {
        ensure!(slot.generation == generation, "a later run");
        let printed = slot.printed.lock().unwrap().problem.clone();
        Ok((printed, slot.snapshot.phase == EnginePhase::Starting))
    })
    .ok()?;
    if let Some(mut problem) = diagnose::conclude(answered, printed, exited) {
        if problem.code == ProblemCode::EngineSdkMissing {
            // Python names the module; the user needs to know where it goes.
            let engine = installed().into_iter().find(|e| e.manifest.id == id)?;
            problem.detail = engine.directory.display().to_string();
        }
        return Some(problem);
    }
    // Reads the file, which can be on a slow disk.
    let id = id.to_owned();
    if !starting {
        return None;
    }
    tokio::task::spawn_blocking(move || models::model_problem(&id))
        .await
        .ok()?
}

async fn monitor(
    id: String,
    generation: u64,
    mut child: tokio::process::Child,
    kill: oneshot::Receiver<()>,
    exited: watch::Sender<bool>,
) {
    tokio::select! {
        status = child.wait() => {
            // Windows refuses a program whose libraries are missing, damaged
            // or of another version.
            const DLL_NOT_FOUND: i32 = 0xC000_0135_u32 as i32;
            const ENTRYPOINT_NOT_FOUND: i32 = 0xC000_0139_u32 as i32;
            const INVALID_IMAGE: i32 = 0xC000_007B_u32 as i32;
            let incomplete = matches!(
                &status,
                Ok(status) if matches!(
                    status.code(),
                    Some(DLL_NOT_FOUND | ENTRYPOINT_NOT_FOUND | INVALID_IMAGE)
                )
            );
            let detail = match status {
                Ok(status) => status.code().map_or_else(|| "the process exited".to_owned(), |code| format!("the process exited (code {code})")),
                Err(error) => format!("process status unknown: {error}"),
            };
            let problem = explain(&id, generation, &detail, true).await.unwrap_or_else(|| {
                let code = if incomplete {
                    ProblemCode::EngineMissing
                } else {
                    ProblemCode::EngineExited
                };
                Problem::new(code, detail.clone())
            });
            if update_if_current(&id, generation, |slot| {
                slot.snapshot.phase = EnginePhase::Failed;
                slot.snapshot.message = Some(detail.clone());
                slot.snapshot.problem = Some(problem);
                slot.snapshot.process_id = None;
                slot.description = None;
                slot.kill = None;
            }) {
                logs::error(&id, detail);
            }
        }
        _ = kill => process::terminate(&mut child).await,
    }
    let _ = exited.send(true);
}

#[derive(Deserialize)]
struct Health {
    status: String,
    #[serde(default)]
    message: Option<String>,
}

async fn health(url: &str) -> Result<Health> {
    let response = http()
        .get(format!("{url}/health"))
        .timeout(Duration::from_secs(3))
        .send()
        .await?;
    ensure!(response.status().is_success(), "HTTP {}", response.status());
    Ok(response.json().await?)
}

async fn describe(url: &str) -> Result<Description> {
    let response = http()
        .get(format!("{url}/describe"))
        .timeout(Duration::from_secs(30))
        .send()
        .await?;
    ensure!(response.status().is_success(), "HTTP {}", response.status());
    let description: Description = response.json().await.context("invalid describe response")?;
    ensure!(
        description.protocol == PROTOCOL_VERSION,
        "engine protocol version {} but Studio supports {PROTOCOL_VERSION}",
        description.protocol
    );
    spec::check_specs(&description.params).context("the engine declares invalid parameters")?;
    Ok(description)
}

/// Waits for readiness, then keeps watching external services (managed
/// processes are watched by `monitor`).
async fn supervise(id: String, generation: u64, url: String, timeout: Duration, mode: EngineMode) {
    let deadline = Instant::now() + timeout;
    let mut last_message = None;
    let result: Result<Description> = loop {
        if !is_current(&id, generation) {
            return;
        }
        match health(&url).await {
            Ok(Health { status, message }) => match status.as_str() {
                "ready" => break describe(&url).await,
                "failed" => {
                    break Err(anyhow::anyhow!(
                        message.unwrap_or_else(|| "the engine failed to load".into())
                    ))
                }
                _ => {
                    if message.is_some() && message != last_message {
                        last_message = message.clone();
                        update_if_current(&id, generation, |slot| slot.snapshot.message = message);
                    }
                }
            },
            Err(_) if Instant::now() < deadline => {}
            Err(error) => {
                let detail = format!("{error:#}");
                break Err(match mode {
                    EngineMode::Managed => Problem::new(ProblemCode::EngineTimeout, detail),
                    EngineMode::External => {
                        Problem::new(ProblemCode::EngineUnreachable, format!("{url} ({detail})"))
                    }
                }
                .into());
            }
        }
        if Instant::now() >= deadline {
            break Err(Problem::new(
                ProblemCode::EngineTimeout,
                format!("{} s passed", timeout.as_secs()),
            )
            .into());
        }
        tokio::time::sleep(Duration::from_millis(500)).await;
    };
    match result {
        Ok(description) => {
            let json = serde_json::to_string(&description).ok();
            let description = Arc::new(description);
            if update_if_current(&id, generation, |slot| {
                slot.description = Some(description.clone());
                slot.snapshot.phase = EnginePhase::Ready;
                slot.snapshot.message = None;
                // An engine that picks its device falls back to the CPU.
                slot.snapshot.problem = slot.printed.lock().unwrap().while_ready();
                slot.snapshot.description_json = json;
            }) {
                logs::info(&id, "engine is ready");
            }
        }
        Err(error) => {
            let message = format!("{error:#}");
            let problem = explain(&id, generation, &message, false)
                .await
                .or_else(|| Problem::of(&error).cloned());
            if update_if_current(&id, generation, |slot| {
                slot.snapshot.phase = EnginePhase::Failed;
                slot.snapshot.message = Some(message.clone());
                slot.snapshot.problem = problem;
                if let Some(kill) = slot.kill.take() {
                    let _ = kill.send(());
                }
            }) {
                logs::error(&id, message);
            }
            return;
        }
    }
    if mode == EngineMode::External {
        loop {
            tokio::time::sleep(Duration::from_secs(5)).await;
            if !is_current(&id, generation) {
                return;
            }
            if let Err(error) = health(&url).await {
                let message = format!("lost the connection to the external service: {error:#}");
                if update_if_current(&id, generation, |slot| {
                    slot.snapshot.phase = EnginePhase::Failed;
                    slot.snapshot.message = Some(message.clone());
                    slot.snapshot.problem =
                        Some(Problem::new(ProblemCode::EngineUnreachable, url.clone()));
                    slot.description = None;
                }) {
                    logs::error(&id, message);
                }
                return;
            }
        }
    }
}

fn is_current(id: &str, generation: u64) -> bool {
    registry()
        .lock()
        .unwrap()
        .slots
        .get(id)
        .is_some_and(|slot| slot.generation == generation)
}

/// Re-reads `/describe` from a ready engine, for parameter lists that
/// depend on files the engine scans (for example new checkpoints).
pub async fn refresh(id: &str) -> Result<()> {
    let (url, generation) = with_slot(id, |slot| {
        ensure!(
            slot.snapshot.phase == EnginePhase::Ready,
            "engine is not ready"
        );
        Ok((
            slot.snapshot
                .base_url
                .clone()
                .context("engine address is unavailable")?,
            slot.generation,
        ))
    })?;
    let description = describe(&url).await?;
    let json = serde_json::to_string(&description).ok();
    let description = Arc::new(description);
    update_if_current(id, generation, |slot| {
        slot.description = Some(description.clone());
        slot.snapshot.description_json = json;
    });
    logs::info(id, "parameter list refreshed");
    Ok(())
}

pub async fn stop(id: &str) -> Result<()> {
    let (kill, exited, url, generation) = with_slot(id, |slot| {
        slot.generation += 1;
        slot.description = None;
        slot.snapshot.phase = EnginePhase::Stopping;
        slot.snapshot.message = Some("stopping".into());
        publish(slot);
        Ok((
            slot.kill.take(),
            slot.exited.take(),
            slot.snapshot.base_url.clone(),
            slot.generation,
        ))
    })?;
    if let (Some(kill), Some(url)) = (kill, url) {
        // Give the engine a chance to release GPU memory cleanly.
        let _ = http()
            .post(format!("{url}/shutdown"))
            .timeout(Duration::from_millis(1500))
            .send()
            .await;
        let _ = kill.send(());
        if let Some(mut exited) = exited {
            let _ =
                tokio::time::timeout(Duration::from_secs(10), exited.wait_for(|done| *done)).await;
        }
    }
    update_if_current(id, generation, |slot| {
        slot.snapshot = empty_snapshot(&slot.snapshot.id);
    });
    logs::info(id, "engine stopped");
    Ok(())
}

/// Starts the stopped engines whose settings ask to start with Studio.
pub async fn start_auto_engines() {
    for (id, config) in &settings::current().engines {
        let stopped = snapshots()
            .iter()
            .any(|s| &s.id == id && s.phase == EnginePhase::Stopped);
        if config.auto_start && stopped {
            if let Err(error) = start(id, Origin::AutoStart).await {
                logs::warn(id, format!("not started automatically: {error:#}"));
            }
        }
    }
}

/// Why [`start_and_wait`] did not end with a ready engine.
#[derive(Debug)]
pub enum StartError {
    NotFound,
    /// Refused because the engine is stopping.
    Refused(String),
    /// Refused because the running-engine limit is reached; the message names
    /// the engines that are running.
    LimitReached(String),
    /// The engine was started and failed to come up.
    Failed(Problem),
}

/// Whether `id` is installed.
pub fn is_installed(id: &str) -> bool {
    registry().lock().unwrap().slots.contains_key(id)
}

/// Starts the engine like a request-triggered start and waits until it is
/// ready or failed. An engine that is ready is left alone.
pub async fn start_and_wait(id: &str) -> Result<(), StartError> {
    enum Next {
        Ready,
        Refuse(String),
        Wait(u64, watch::Receiver<Run>),
        Start,
    }
    // Decide and start under one lock, so concurrent starts see each other:
    // the second of two starts of one engine waits for it, and a start that
    // would exceed the running limit is refused.
    static DECIDE: OnceLock<tokio::sync::Mutex<()>> = OnceLock::new();
    let decide = DECIDE.get_or_init(Default::default).lock().await;
    let next = with_slot(id, |slot| {
        Ok(match slot.snapshot.phase {
            EnginePhase::Ready => Next::Ready,
            EnginePhase::Stopping => Next::Refuse("the engine is stopping".into()),
            EnginePhase::Starting => Next::Wait(slot.generation, slot.run.subscribe()),
            EnginePhase::Stopped | EnginePhase::Failed => Next::Start,
        })
    })
    .map_err(|_| StartError::NotFound)?;
    let (generation, mut run) = match next {
        Next::Ready => return Ok(()),
        Next::Refuse(message) => return Err(StartError::Refused(message)),
        Next::Wait(generation, run) => (generation, run),
        Next::Start => {
            let displaced = displaced(id);
            if !displaced.is_empty() {
                let names: Vec<_> = displaced.iter().map(|engine| engine.id.as_str()).collect();
                return Err(StartError::LimitReached(format!(
                    "the limit of concurrently running engines is reached ({} running)",
                    names.join(", ")
                )));
            }
            let generation = start(id, Origin::Request)
                .await
                .map_err(|error| StartError::Failed(Problem::from_error(error)))?;
            let run =
                with_slot(id, |slot| Ok(slot.run.subscribe())).map_err(|_| StartError::NotFound)?;
            (generation, run)
        }
    };
    drop(decide);
    let _ = run
        .wait_for(|run| run.generation != generation || run.phase != EnginePhase::Starting)
        .await;
    with_slot(id, |slot| {
        if slot.generation == generation && slot.snapshot.phase == EnginePhase::Ready {
            return Ok(Ok(()));
        }
        if slot.generation == generation && slot.snapshot.phase == EnginePhase::Failed {
            return Ok(Err(StartError::Failed(failure(slot))));
        }
        Ok(Err(StartError::Failed(Problem::new(
            ProblemCode::Other,
            RUN_ENDED,
        ))))
    })
    .map_err(|_| StartError::NotFound)?
}

/// Why a failed run failed.
fn failure(slot: &Slot) -> Problem {
    slot.snapshot.problem.clone().unwrap_or_else(|| {
        Problem::new(
            ProblemCode::Other,
            slot.snapshot.message.clone().unwrap_or_default(),
        )
    })
}

pub async fn stop_all() {
    let ids: Vec<_> = snapshots()
        .into_iter()
        .filter(|s| s.phase != EnginePhase::Stopped)
        .map(|s| s.id)
        .collect();
    for id in ids {
        let _ = stop(&id).await;
    }
}

/// Holds a queue position; releases it and republishes the counters on drop,
/// including when the caller is cancelled.
struct Ticket {
    id: String,
    waiting: Arc<AtomicU32>,
    holding: bool,
}
impl Ticket {
    fn refresh(&self) {
        let mut registry = registry().lock().unwrap();
        if let Some(slot) = registry.slots.get_mut(&self.id) {
            slot.snapshot.waiting = slot.waiting.load(Ordering::SeqCst);
            slot.snapshot.busy = slot.gate.available_permits() == 0;
            publish(slot);
        }
    }
}
impl Drop for Ticket {
    fn drop(&mut self) {
        if !self.holding {
            self.waiting.fetch_sub(1, Ordering::SeqCst);
        }
        self.refresh();
    }
}

/// A ready run that a request is bound to.
struct Bound {
    generation: u64,
    url: String,
    description: Arc<Description>,
    gate: Arc<Semaphore>,
    waiting: Arc<AtomicU32>,
    run: watch::Receiver<Run>,
}

fn bound(slot: &Slot) -> Option<Bound> {
    if slot.snapshot.phase != EnginePhase::Ready {
        return None;
    }
    Some(Bound {
        generation: slot.generation,
        url: slot.snapshot.base_url.clone()?,
        description: slot.description.clone()?,
        gate: slot.gate.clone(),
        waiting: slot.waiting.clone(),
        run: slot.run.subscribe(),
    })
}

/// Resolves when `generation` is no longer the slot's ready run.
async fn run_ended(mut run: watch::Receiver<Run>, generation: u64) {
    let _ = run
        .wait_for(|run| run.generation != generation || run.phase != EnginePhase::Ready)
        .await;
}

/// Binds a request to the engine's ready run. A run that is still starting
/// is waited for; a stopped engine is started only if it is configured to
/// start on demand.
async fn bind(id: &str, cancel: &CancellationToken) -> Result<Bound> {
    enum Next {
        Ready(Bound),
        Wait(u64, watch::Receiver<Run>),
        Start(String),
    }
    let next = with_slot(id, |slot| {
        let name = &slot.installed.manifest.name;
        Ok(match slot.snapshot.phase {
            EnginePhase::Ready => {
                Next::Ready(bound(slot).context("engine address is unavailable")?)
            }
            EnginePhase::Starting => Next::Wait(slot.generation, slot.run.subscribe()),
            EnginePhase::Stopping => bail!("engine {name} is stopping"),
            EnginePhase::Stopped | EnginePhase::Failed => Next::Start(name.clone()),
        })
    })?;
    let (generation, mut run) = match next {
        Next::Ready(bound) => return Ok(bound),
        Next::Wait(generation, run) => (generation, run),
        Next::Start(name) => {
            let config = settings::current()
                .engines
                .get(id)
                .cloned()
                .unwrap_or_default();
            ensure!(config.start_on_demand, "engine {name} is not running");
            logs::info(id, "starting the engine for a synthesis request");
            let generation = start(id, Origin::Request).await?;
            (generation, with_slot(id, |slot| Ok(slot.run.subscribe()))?)
        }
    };
    tokio::select! {
        _ = cancel.cancelled() => return Err(Cancelled.into()),
        _ = run.wait_for(|run| run.generation != generation || run.phase != EnginePhase::Starting) => {}
    }
    with_slot(id, |slot| {
        if slot.generation == generation {
            if let Some(bound) = bound(slot) {
                return Ok(bound);
            }
            if slot.snapshot.phase == EnginePhase::Failed {
                return Err(
                    anyhow::Error::from(failure(slot)).context("the engine failed to start")
                );
            }
        }
        bail!(RUN_ENDED)
    })
}

/// Synthesizes `text` through the engine's queue. With `declared_only`, a
/// parameter the engine does not declare is an error instead of being left out. Cancelling `cancel`, or
/// dropping the returned future, cancels the request: it leaves the queue,
/// or the engine is asked to stop working on it.
pub async fn synthesize(
    id: &str,
    text: &str,
    params: &Map<String, Value>,
    declared_only: bool,
    project: Option<&Value>,
    cancel: &CancellationToken,
) -> Result<Synthesis> {
    let text = text.trim().to_owned();
    ensure!(!text.is_empty(), "text is empty");
    let guard = cancel.clone().drop_guard();
    let bound = bind(id, cancel).await?;
    if let Some(limit) = bound.description.max_text_chars {
        ensure!(
            text.chars().count() <= limit,
            "text exceeds the engine limit of {limit} characters"
        );
    }
    if declared_only {
        spec::reject_undeclared(&bound.description.params, params)?;
    }
    if id == "qwen3tts" && params.get("semantic_reference") == Some(&Value::Bool(true)) {
        ensure!(
            bound
                .description
                .params
                .iter()
                .any(|spec| spec.key == "semantic_reference"),
            "this Qwen3-TTS engine does not support semantic references with a LoRA"
        );
        ensure!(
            params
                .get("lora")
                .and_then(Value::as_str)
                .is_some_and(|s| !s.trim().is_empty()),
            "semantic reference requires a LoRA"
        );
    }
    let params = spec::normalize(&bound.description.params, params)?;
    if bound.waiting.fetch_add(1, Ordering::SeqCst) >= MAX_WAITING {
        bound.waiting.fetch_sub(1, Ordering::SeqCst);
        bail!("the engine queue is full; try again later");
    }
    let mut ticket = Ticket {
        id: id.to_owned(),
        waiting: bound.waiting.clone(),
        holding: false,
    };
    ticket.refresh();
    let permit = tokio::select! {
        biased;
        _ = cancel.cancelled() => return Err(Cancelled.into()),
        _ = run_ended(bound.run.clone(), bound.generation) => bail!(RUN_ENDED),
        permit = bound.gate.clone().acquire_owned() => permit?,
    };
    bound.waiting.fetch_sub(1, Ordering::SeqCst);
    ticket.holding = true;
    ensure!(
        *bound.run.borrow()
            == Run {
                generation: bound.generation,
                phase: EnginePhase::Ready
            },
        RUN_ENDED
    );
    ticket.refresh();
    // Memory that ran out earlier says nothing about this request.
    with_slot(id, |slot| {
        let mut printed = slot.printed.lock().unwrap();
        if matches!(&printed.problem, Some(problem) if problem.code == ProblemCode::OutOfMemory) {
            printed.problem = None;
        }
        Ok(())
    })?;

    let (reply, result) = oneshot::channel();
    tokio::spawn(exchange(
        Request {
            url: bound.url,
            id: format!("{:032x}", rand::random::<u128>()),
            text,
            params,
            project: project.cloned(),
        },
        permit,
        ticket,
        cancel.clone(),
        bound.run.clone(),
        bound.generation,
        reply,
    ));
    let result = tokio::select! {
        biased;
        _ = cancel.cancelled() => Err(Cancelled.into()),
        _ = run_ended(bound.run, bound.generation) => Err(anyhow::anyhow!(RUN_ENDED)),
        result = result => result.unwrap_or_else(|_| Err(anyhow::anyhow!("the synthesis task ended unexpectedly"))),
    };
    guard.disarm();
    match result {
        Err(error) if !is_cancelled(&error) => Err(explained(id, bound.generation, error).await),
        result => result,
    }
}

/// `error`, or the known problem behind it. The engine's own words stay in
/// the log.
async fn explained(id: &str, generation: u64, error: anyhow::Error) -> anyhow::Error {
    let text = format!("{error:#}");
    let problem = match explain(id, generation, &text, false).await {
        Some(problem) => Some(problem),
        // The engine ended while it was working.
        None => with_slot(id, |slot| {
            Ok(
                (slot.generation == generation && slot.snapshot.phase == EnginePhase::Failed)
                    .then(|| slot.snapshot.problem.clone())
                    .flatten(),
            )
        })
        .ok()
        .flatten(),
    };
    match problem {
        Some(problem) => {
            logs::error(id, text);
            problem.into()
        }
        None => error,
    }
}

struct Request {
    url: String,
    id: String,
    text: String,
    params: Map<String, Value>,
    project: Option<Value>,
}

/// Runs one request against the engine while holding its queue slot. When
/// the caller cancels or the run ends, the engine is asked to cancel, but the
/// slot is only released once the engine has answered.
async fn exchange(
    request: Request,
    permit: OwnedSemaphorePermit,
    ticket: Ticket,
    cancel: CancellationToken,
    run: watch::Receiver<Run>,
    generation: u64,
    reply: oneshot::Sender<Result<Synthesis>>,
) {
    let started = Instant::now();
    let result = {
        let call = call_engine(&request);
        tokio::pin!(call);
        let mut abandoned = false;
        loop {
            tokio::select! {
                result = &mut call => break result,
                _ = cancel.cancelled(), if !abandoned => abandoned = true,
                _ = run_ended(run.clone(), generation), if !abandoned => abandoned = true,
            }
            tokio::spawn(cancel_remote(request.url.clone(), request.id.clone()));
        }
    };
    drop(permit);
    drop(ticket);
    let _ = reply.send(result.and_then(|(wav, metadata)| {
        let mut original = None;
        let wav = if settings::current().trim_silence {
            let trimmed = Bytes::from(crate::audio::trim_silence(&wav)?);
            let before = wav_info(&wav)?.1;
            let after = wav_info(&trimmed)?.1;
            logs::info(
                "studio",
                format!("trimmed leading and trailing silence: {before:.2} s → {after:.2} s"),
            );
            if trimmed != wav {
                original = Some(wav);
            }
            trimmed
        } else {
            wav
        };
        let (sample_rate, duration_secs) = wav_info(&wav)?;
        Ok(Synthesis {
            wav,
            original,
            metadata,
            params: request.params,
            sample_rate,
            duration_secs,
            elapsed_secs: started.elapsed().as_secs_f64(),
        })
    }));
}

async fn call_engine(request: &Request) -> Result<(Bytes, Value)> {
    let mut body =
        json!({"text": request.text, "params": request.params, "request_id": request.id});
    if let Some(project) = &request.project {
        body["project"] = project.clone();
    }
    let mut response = http()
        .post(format!("{}/synthesize", request.url))
        .json(&body)
        .timeout(SYNTHESIS_TIMEOUT)
        .send()
        .await
        .context("cannot connect to the engine")?;
    let status = response.status();
    if !status.is_success() {
        let body = response.text().await.unwrap_or_default();
        let error = serde_json::from_str::<Value>(&body)
            .ok()
            .map(|v| v["error"].clone());
        if error.as_ref().is_some_and(|e| e["code"] == "cancelled") {
            return Err(Cancelled.into());
        }
        let message = error
            .and_then(|e| e["message"].as_str().map(str::to_owned))
            .unwrap_or(body);
        if status.is_client_error() {
            bail!("the engine rejected the request: {message}");
        }
        bail!("the engine returned {status}: {message}");
    }
    let metadata = response
        .headers()
        .get("x-tts-metadata")
        .and_then(|value| value.to_str().ok())
        .and_then(|value| serde_json::from_str(value).ok())
        .unwrap_or_else(|| json!({}));
    ensure!(
        request.project.is_none() || metadata["context_scope"].is_string(),
        "update the Qwen3-TTS engine to enable project continuation"
    );
    ensure!(
        response
            .content_length()
            .is_none_or(|length| length as usize <= MAX_AUDIO_BYTES),
        "audio exceeds 512 MiB"
    );
    let mut wav = BytesMut::new();
    while let Some(chunk) = response.chunk().await.context("failed to read the audio")? {
        ensure!(
            wav.len() + chunk.len() <= MAX_AUDIO_BYTES,
            "audio exceeds 512 MiB"
        );
        wav.extend_from_slice(&chunk);
    }
    Ok((wav.freeze(), metadata))
}

/// Asks the engine to stop working on a request. Engines without
/// `POST /cancel` finish it instead.
async fn cancel_remote(url: String, request_id: String) {
    let _ = http()
        .post(format!("{url}/cancel"))
        .json(&json!({"request_id": request_id}))
        .timeout(Duration::from_secs(3))
        .send()
        .await;
}

pub fn wav_info(wav: &[u8]) -> Result<(u32, f64)> {
    let reader = hound::WavReader::new(std::io::Cursor::new(wav))
        .context("the engine did not return a valid WAV")?;
    let spec = reader.spec();
    ensure!(
        spec.sample_rate > 0 && reader.duration() > 0,
        "the engine returned empty audio"
    );
    Ok((
        spec.sample_rate,
        reader.duration() as f64 / spec.sample_rate as f64,
    ))
}

#[cfg(test)]
mod tests {
    use super::*;
    use axum::{routing::post, Router};
    use std::sync::atomic::AtomicUsize;
    use tokio::sync::Notify;

    /// An engine whose every synthesis takes `work`, or ends early when cancelled.
    struct Fake {
        work: Duration,
        honors_cancel: bool,
        cancel: Notify,
        synthesize_calls: AtomicUsize,
        cancel_calls: AtomicUsize,
    }

    fn wav() -> Vec<u8> {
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

    async fn serve_fake(work: Duration) -> (String, Arc<Fake>) {
        serve_fake_with(work, true).await
    }

    async fn serve_fake_with(work: Duration, honors_cancel: bool) -> (String, Arc<Fake>) {
        let fake = Arc::new(Fake {
            work,
            honors_cancel,
            cancel: Notify::new(),
            synthesize_calls: AtomicUsize::new(0),
            cancel_calls: AtomicUsize::new(0),
        });
        let synthesize = {
            let fake = fake.clone();
            move || async move {
                fake.synthesize_calls.fetch_add(1, Ordering::SeqCst);
                tokio::select! {
                    _ = fake.cancel.notified() => (
                        axum::http::StatusCode::CONFLICT,
                        r#"{"error":{"message":"cancelled","code":"cancelled"}}"#.as_bytes().to_vec(),
                    ),
                    _ = tokio::time::sleep(fake.work) => (axum::http::StatusCode::OK, wav()),
                }
            }
        };
        let cancel = {
            let fake = fake.clone();
            move || async move {
                fake.cancel_calls.fetch_add(1, Ordering::SeqCst);
                if fake.honors_cancel {
                    fake.cancel.notify_one();
                }
                "{}"
            }
        };
        let router = Router::new()
            .route("/synthesize", post(synthesize))
            .route("/cancel", post(cancel));
        let listener = tokio::net::TcpListener::bind("127.0.0.1:0").await.unwrap();
        let url = format!("http://{}", listener.local_addr().unwrap());
        tokio::spawn(async move { axum::serve(listener, router).await.unwrap() });
        (url, fake)
    }

    fn insert_ready(id: &str, url: String) {
        let manifest =
            serde_json::from_value(json!({"protocol": 1, "id": id, "name": id})).unwrap();
        let slot = Slot {
            installed: InstalledEngine {
                manifest,
                directory: Default::default(),
            },
            snapshot: EngineSnapshot {
                phase: EnginePhase::Ready,
                base_url: Some(url),
                ..empty_snapshot(id)
            },
            description: Some(Arc::new(Description {
                protocol: PROTOCOL_VERSION,
                name: None,
                version: None,
                max_text_chars: None,
                model: None,
                weight_precision: None,
                groups: Vec::new(),
                params: Vec::new(),
            })),
            generation: 1,
            kill: None,
            exited: None,
            gate: Arc::new(Semaphore::new(1)),
            waiting: Arc::new(AtomicU32::new(0)),
            run: watch::channel(Run {
                generation: 1,
                phase: EnginePhase::Ready,
            })
            .0,
            printed: Default::default(),
        };
        registry().lock().unwrap().slots.insert(id.to_owned(), slot);
    }

    fn engine_free(id: &str) -> bool {
        registry().lock().unwrap().slots[id]
            .gate
            .available_permits()
            == 1
    }

    async fn eventually(mut condition: impl FnMut() -> bool) -> bool {
        for _ in 0..100 {
            if condition() {
                return true;
            }
            tokio::time::sleep(Duration::from_millis(20)).await;
        }
        false
    }

    fn spawn_request(
        id: &str,
        cancel: &CancellationToken,
    ) -> tokio::task::JoinHandle<Result<Synthesis>> {
        let (id, cancel) = (id.to_owned(), cancel.clone());
        tokio::spawn(
            async move { synthesize(&id, "text", &Map::new(), false, None, &cancel).await },
        )
    }

    #[tokio::test(flavor = "multi_thread")]
    async fn completes_a_request() {
        let (url, _fake) = serve_fake(Duration::from_millis(10)).await;
        insert_ready("fake-complete", url);
        let synthesis = spawn_request("fake-complete", &CancellationToken::new())
            .await
            .unwrap()
            .unwrap();
        assert_eq!(synthesis.sample_rate, 8000);
        assert!(engine_free("fake-complete"));
    }

    #[tokio::test(flavor = "multi_thread")]
    async fn cancelling_a_running_request_cancels_it_in_the_engine() {
        let (url, fake) = serve_fake(Duration::from_secs(30)).await;
        insert_ready("fake-running", url);
        let cancel = CancellationToken::new();
        let request = spawn_request("fake-running", &cancel);
        assert!(eventually(|| fake.synthesize_calls.load(Ordering::SeqCst) == 1).await);
        cancel.cancel();
        let error = tokio::time::timeout(Duration::from_secs(1), request)
            .await
            .unwrap()
            .unwrap()
            .unwrap_err();
        assert!(is_cancelled(&error));
        assert!(eventually(|| fake.cancel_calls.load(Ordering::SeqCst) == 1).await);
        assert!(eventually(|| engine_free("fake-running")).await);
    }

    #[tokio::test(flavor = "multi_thread")]
    async fn engine_stays_occupied_until_it_answers() {
        // An engine that cannot cancel finishes the abandoned request first.
        let (url, fake) = serve_fake_with(Duration::from_millis(600), false).await;
        insert_ready("fake-busy", url);
        let cancel = CancellationToken::new();
        let first = spawn_request("fake-busy", &cancel);
        assert!(eventually(|| fake.synthesize_calls.load(Ordering::SeqCst) == 1).await);
        cancel.cancel();
        assert!(is_cancelled(&first.await.unwrap().unwrap_err()));
        let second = spawn_request("fake-busy", &CancellationToken::new());
        tokio::time::sleep(Duration::from_millis(100)).await;
        assert_eq!(
            fake.synthesize_calls.load(Ordering::SeqCst),
            1,
            "second request must wait"
        );
        second.await.unwrap().unwrap();
    }

    #[tokio::test(flavor = "multi_thread")]
    async fn cancelling_a_queued_request_never_reaches_the_engine() {
        let (url, fake) = serve_fake(Duration::from_millis(300)).await;
        insert_ready("fake-queued", url);
        let first = spawn_request("fake-queued", &CancellationToken::new());
        assert!(eventually(|| fake.synthesize_calls.load(Ordering::SeqCst) == 1).await);
        let cancel = CancellationToken::new();
        let queued = spawn_request("fake-queued", &cancel);
        tokio::time::sleep(Duration::from_millis(50)).await;
        cancel.cancel();
        assert!(is_cancelled(&queued.await.unwrap().unwrap_err()));
        first.await.unwrap().unwrap();
        assert_eq!(fake.synthesize_calls.load(Ordering::SeqCst), 1);
        assert_eq!(fake.cancel_calls.load(Ordering::SeqCst), 0);
    }

    #[tokio::test(flavor = "multi_thread")]
    async fn ending_the_run_fails_bound_requests() {
        let (url, fake) = serve_fake(Duration::from_secs(30)).await;
        insert_ready("fake-ended", url);
        let running = spawn_request("fake-ended", &CancellationToken::new());
        assert!(eventually(|| fake.synthesize_calls.load(Ordering::SeqCst) == 1).await);
        let queued = spawn_request("fake-ended", &CancellationToken::new());
        tokio::time::sleep(Duration::from_millis(50)).await;
        with_slot("fake-ended", |slot| {
            slot.generation += 1;
            slot.snapshot.phase = EnginePhase::Stopping;
            publish(slot);
            Ok(())
        })
        .unwrap();
        for request in [running, queued] {
            let error = tokio::time::timeout(Duration::from_secs(1), request)
                .await
                .unwrap()
                .unwrap()
                .unwrap_err();
            assert_eq!(error.to_string(), RUN_ENDED);
        }
        assert!(eventually(|| fake.cancel_calls.load(Ordering::SeqCst) == 1).await);
        assert_eq!(fake.synthesize_calls.load(Ordering::SeqCst), 1);
    }
}
