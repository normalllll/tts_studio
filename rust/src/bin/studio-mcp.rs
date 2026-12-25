//! Studio's MCP server over stdio. It talks to the Studio gateway: one that is
//! already running (the app or `studio-server`), or a `studio-server` it
//! starts itself and stops when the session ends. Stdout carries MCP protocol
//! messages only; everything else goes to stderr.

use anyhow::{bail, Context, Result};
use rmcp::{
    handler::server::{router::tool::ToolRouter, wrapper::Parameters},
    model::{
        CallToolResult, ContentBlock, Implementation, ProgressNotificationParam,
        ServerCapabilities, ServerConfig,
    },
    schemars::{self, JsonSchema},
    service::RequestContext,
    tool, tool_handler, tool_router, ErrorData, RoleServer, ServerHandler, ServiceExt,
};
use serde::Deserialize;
use serde_json::{json, Map, Value};
use std::{
    path::{Path, PathBuf},
    process::ExitCode,
    time::{Duration, SystemTime, UNIX_EPOCH},
};
use tts_studio_core::headless;

const USAGE: &str = "Usage: studio-mcp [--studio-dir <dir>]

Runs the TTS Studio MCP server on stdin/stdout. It uses the Studio gateway
that is already running, or starts studio-server from its own folder and stops
it when the session ends. Without --studio-dir the folder is TTS_STUDIO_DIR,
else the program's folder if it holds engines/, else the current directory.
Logs go to stderr.";

const SPAWN_TIMEOUT: Duration = Duration::from_secs(30);
const PROGRESS_INTERVAL: Duration = Duration::from_secs(10);

#[tokio::main]
async fn main() -> ExitCode {
    let mut args = std::env::args().skip(1);
    while let Some(arg) = args.next() {
        match arg.as_str() {
            "--studio-dir" => match args.next() {
                Some(dir) => {
                    let dir = PathBuf::from(dir);
                    if !dir.is_dir() {
                        eprintln!("no such directory: {}", dir.display());
                        return ExitCode::FAILURE;
                    }
                    if let Err(error) = headless::set_studio_dir(dir) {
                        eprintln!("error: {error:#}");
                        return ExitCode::FAILURE;
                    }
                }
                None => return usage_error("--studio-dir needs a directory"),
            },
            "-h" | "--help" => {
                println!("{USAGE}");
                return ExitCode::SUCCESS;
            }
            other => return usage_error(&format!("unknown argument {other}")),
        }
    }
    match run().await {
        Ok(()) => ExitCode::SUCCESS,
        Err(error) => {
            eprintln!("error: {error:#}");
            ExitCode::FAILURE
        }
    }
}

fn usage_error(message: &str) -> ExitCode {
    eprintln!("{message}\n\n{USAGE}");
    ExitCode::from(2)
}

async fn run() -> Result<()> {
    let root = headless::studio_dir();
    let (host, port) = headless::gateway_address()?;
    if port == 0 {
        bail!("the gateway port in user/settings.json is 0 (any free port); studio-mcp needs a fixed port, so set gateway.port to a number such as 9880");
    }
    let host = match host.as_str() {
        "0.0.0.0" => "127.0.0.1".to_owned(),
        "::" => "::1".to_owned(),
        _ if host.contains(':') => format!("[{host}]"),
        _ => host,
    };
    let base = format!("http://{host}:{port}");
    let client = reqwest::Client::builder()
        .no_proxy()
        .connect_timeout(Duration::from_secs(5))
        .build()?;

    let mut spawned = None;
    if gateway_answers(&client, &base).await {
        eprintln!("studio-mcp: using the gateway at {base}");
    } else {
        eprintln!("studio-mcp: no gateway at {base}; starting studio-server");
        spawned = Some(spawn_server(&client, &base, &root).await?);
    }

    let server = Studio {
        client,
        base,
        root,
        tool_router: Studio::tool_router(),
    };
    let result = async {
        let service = server
            .serve(rmcp::transport::stdio())
            .await
            .context("cannot start the MCP session")?;
        service.waiting().await?;
        Ok(())
    }
    .await;
    if let Some(mut child) = spawned {
        eprintln!("studio-mcp: stopping the studio-server it started");
        if !stop_gracefully(&mut child).await {
            eprintln!("studio-mcp: studio-server did not exit in time; killing it");
            let _ = child.start_kill();
            let _ = tokio::time::timeout(Duration::from_secs(10), child.wait()).await;
        }
    }
    result
}

async fn gateway_answers(client: &reqwest::Client, base: &str) -> bool {
    let Ok(response) = client
        .get(format!("{base}/health"))
        .timeout(Duration::from_secs(2))
        .send()
        .await
    else {
        return false;
    };
    response
        .json::<Value>()
        .await
        .is_ok_and(|body| body["status"] == "ok")
}

/// Starts `studio-server` from this program's folder, tied to this process so
/// it cannot outlive it, and waits for its gateway.
async fn spawn_server(
    client: &reqwest::Client,
    base: &str,
    root: &Path,
) -> Result<tokio::process::Child> {
    let program = std::env::current_exe()?
        .parent()
        .map(|dir| {
            dir.join(if cfg!(windows) {
                "studio-server.exe"
            } else {
                "studio-server"
            })
        })
        .context("cannot locate the program folder")?;
    if !program.is_file() {
        bail!(
            "no gateway answers at {base} and {} does not exist; start Studio or studio-server first",
            program.display()
        );
    }
    let mut command = tokio::process::Command::new(&program);
    command
        .arg("--studio-dir")
        .arg(root)
        .stdin(std::process::Stdio::null())
        // The server's console output must not mix into the protocol stream.
        .stdout(std::process::Stdio::null())
        .stderr(std::process::Stdio::inherit())
        .kill_on_drop(true);
    #[cfg(windows)]
    command.creation_flags(0x0800_0200); // CREATE_NO_WINDOW | CREATE_NEW_PROCESS_GROUP
    let mut child = command
        .spawn()
        .with_context(|| format!("cannot start {}", program.display()))?;
    #[cfg(windows)]
    if let Some(pid) = child.id() {
        if let Err(error) = job::assign(pid) {
            eprintln!("studio-mcp: warning: {error:#}");
        }
    }
    let deadline = tokio::time::Instant::now() + SPAWN_TIMEOUT;
    loop {
        if gateway_answers(client, base).await {
            return Ok(child);
        }
        if let Some(status) = child.try_wait()? {
            bail!("studio-server exited before the gateway came up ({status})");
        }
        if tokio::time::Instant::now() >= deadline {
            let _ = child.start_kill();
            bail!(
                "the gateway at {base} did not answer within {} s after starting studio-server",
                SPAWN_TIMEOUT.as_secs()
            );
        }
        tokio::time::sleep(Duration::from_millis(200)).await;
    }
}

#[cfg(windows)]
mod job {
    //! A job object that kills its processes when this process ends.

    use anyhow::{bail, Result};
    use std::sync::OnceLock;
    use windows_sys::Win32::{
        Foundation::{CloseHandle, HANDLE},
        System::{
            JobObjects::{
                AssignProcessToJobObject, CreateJobObjectW, JobObjectExtendedLimitInformation,
                SetInformationJobObject, JOBOBJECT_EXTENDED_LIMIT_INFORMATION,
                JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE,
            },
            Threading::{OpenProcess, PROCESS_SET_QUOTA, PROCESS_TERMINATE},
        },
    };

    struct Job(HANDLE);
    unsafe impl Send for Job {}
    unsafe impl Sync for Job {}

    fn job() -> Option<&'static Job> {
        static JOB: OnceLock<Option<Job>> = OnceLock::new();
        JOB.get_or_init(|| unsafe {
            let handle = CreateJobObjectW(std::ptr::null(), std::ptr::null());
            if handle.is_null() {
                return None;
            }
            let mut info: JOBOBJECT_EXTENDED_LIMIT_INFORMATION = std::mem::zeroed();
            info.BasicLimitInformation.LimitFlags = JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE;
            let ok = SetInformationJobObject(
                handle,
                JobObjectExtendedLimitInformation,
                &info as *const _ as *const _,
                std::mem::size_of::<JOBOBJECT_EXTENDED_LIMIT_INFORMATION>() as u32,
            );
            if ok == 0 {
                CloseHandle(handle);
                return None;
            }
            // Never closed: the OS closes it when this process ends, which
            // terminates the server.
            Some(Job(handle))
        })
        .as_ref()
    }

    /// Sends Ctrl+Break to the console of `pid`, the root of its own process
    /// group, by attaching to that console for the moment.
    pub fn send_ctrl_break(pid: u32) -> bool {
        use windows_sys::Win32::System::Console::{
            AttachConsole, FreeConsole, GenerateConsoleCtrlEvent, SetConsoleCtrlHandler,
            CTRL_BREAK_EVENT,
        };
        unsafe {
            FreeConsole();
            if AttachConsole(pid) == 0 {
                return false;
            }
            // This process must not take the signal itself.
            SetConsoleCtrlHandler(None, 1);
            let sent = GenerateConsoleCtrlEvent(CTRL_BREAK_EVENT, pid) != 0;
            FreeConsole();
            SetConsoleCtrlHandler(None, 0);
            sent
        }
    }

    pub fn assign(pid: u32) -> Result<()> {
        let Some(job) = job() else {
            bail!("cannot create a job object; the server may outlive this process");
        };
        unsafe {
            let process = OpenProcess(PROCESS_SET_QUOTA | PROCESS_TERMINATE, 0, pid);
            if process.is_null() {
                bail!("cannot open process {pid}; the server may outlive this process");
            }
            let ok = AssignProcessToJobObject(job.0, process);
            CloseHandle(process);
            if ok == 0 {
                bail!("cannot assign process {pid} to the job object; the server may outlive this process");
            }
        }
        Ok(())
    }
}

// ------------------------------------------------------------ gateway

/// An error answer from the gateway, or a failure to reach it.
struct Failure {
    status: Option<u16>,
    message: String,
    /// The gateway's `code` for a known problem.
    code: Option<String>,
}

/// Why a tool call failed.
struct ToolError {
    message: String,
    code: Option<String>,
}

impl From<String> for ToolError {
    fn from(message: String) -> Self {
        Self {
            message,
            code: None,
        }
    }
}
impl From<&str> for ToolError {
    fn from(message: &str) -> Self {
        message.to_owned().into()
    }
}
impl From<Failure> for ToolError {
    fn from(failure: Failure) -> Self {
        Self {
            message: failure.message,
            code: failure.code,
        }
    }
}
impl Failure {
    /// The failure with advice that fits the tools instead of HTTP. A known
    /// problem already says what to do.
    fn advise(self, advice: &str) -> ToolError {
        match self.code.as_deref() {
            None | Some("engine_limit_reached") => ToolError {
                message: format!("{}; {advice}", self.message),
                code: self.code,
            },
            Some(_) => self.into(),
        }
    }
}

#[derive(Clone)]
struct Studio {
    client: reqwest::Client,
    base: String,
    root: PathBuf,
    tool_router: ToolRouter<Self>,
}

impl Studio {
    async fn send(&self, request: reqwest::RequestBuilder) -> Result<reqwest::Response, Failure> {
        let response = request.send().await.map_err(|error| Failure {
            status: None,
            code: None,
            message: format!(
                "cannot reach the Studio gateway at {}: {error}; start Studio or studio-server and try again",
                self.base
            ),
        })?;
        if response.status().is_success() {
            return Ok(response);
        }
        let status = response.status().as_u16();
        let body = response.text().await.unwrap_or_default();
        let error = serde_json::from_str::<Value>(&body)
            .map(|value| value["error"].clone())
            .unwrap_or_default();
        // `detail` is the message without the gateway's HTTP advice.
        let message = error["detail"]
            .as_str()
            .or_else(|| error["message"].as_str())
            .map(str::to_owned)
            .unwrap_or_else(|| format!("the gateway answered HTTP {status}: {body}"));
        Err(Failure {
            status: Some(status),
            message,
            code: error["code"].as_str().map(str::to_owned),
        })
    }

    async fn get_json(&self, path: &str, query: &[(&str, &str)]) -> Result<Value, Failure> {
        let response = self
            .send(self.client.get(format!("{}{path}", self.base)).query(query))
            .await?;
        response.json().await.map_err(|error| Failure {
            status: None,
            code: None,
            message: format!("the gateway sent an unreadable answer: {error}"),
        })
    }

    async fn post_json(&self, path: &str) -> Result<Value, Failure> {
        let response = self
            .send(self.client.post(format!("{}{path}", self.base)))
            .await?;
        response.json().await.map_err(|error| Failure {
            status: None,
            code: None,
            message: format!("the gateway sent an unreadable answer: {error}"),
        })
    }

    async fn engines(&self) -> Result<Vec<Value>, Failure> {
        let body = self.get_json("/engines", &[]).await?;
        Ok(body["engines"].as_array().cloned().unwrap_or_default())
    }

    /// Fails with the engine ids to choose from when `id` is not installed.
    async fn check_engine(&self, id: &str) -> Result<(), ToolError> {
        let engines = self.engines().await?;
        if engines.iter().any(|engine| engine["id"] == id) {
            return Ok(());
        }
        Err(format!(
            "engine '{id}' not found; available: {}; call list_engines to see them",
            ids_of(&engines)
        )
        .into())
    }
}

fn ids_of(engines: &[Value]) -> String {
    let ids: Vec<&str> = engines
        .iter()
        .filter_map(|engine| engine["id"].as_str())
        .collect();
    if ids.is_empty() {
        "none installed".to_owned()
    } else {
        ids.join(", ")
    }
}

/// `text` for a label or description: a string, or text keyed by language
/// with `en` first.
fn localized(value: &Value) -> Option<String> {
    match value {
        Value::String(text) => Some(text.clone()),
        Value::Object(map) => map
            .get("en")
            .or_else(|| map.values().next())
            .and_then(Value::as_str)
            .map(str::to_owned),
        _ => None,
    }
}

/// A parameter declaration as `list_engines` presents it.
fn param_entry(param: &Value) -> Value {
    let mut entry = Map::new();
    for key in [
        "key",
        "type",
        "default",
        "min",
        "max",
        "kinds",
        "family",
        "visible_when",
        "omit_when_hidden",
        "nullable",
    ] {
        if let Some(value) = param.get(key).filter(|value| !value.is_null()) {
            entry.insert(key.into(), value.clone());
        }
    }
    if entry.get("nullable") == Some(&json!(false)) {
        entry.remove("nullable");
    }
    entry.insert(
        "required".into(),
        json!(param["required"].as_bool().unwrap_or(false)),
    );
    if let Some(options) = param["options"].as_array() {
        let options: Vec<Value> = options
            .iter()
            .map(|option| {
                let mut item = Map::new();
                item.insert("value".into(), option["value"].clone());
                if let Some(label) = localized(&option["label"]) {
                    item.insert("label".into(), json!(label));
                }
                Value::Object(item)
            })
            .collect();
        entry.insert("options".into(), Value::Array(options));
    }
    if let Some(label) = localized(&param["label"]) {
        entry.insert("label".into(), json!(label));
    }
    if let Some(description) = localized(&param["comment"]) {
        entry.insert("description".into(), json!(description));
    }
    Value::Object(entry)
}

fn text_result(value: &Value) -> CallToolResult {
    CallToolResult::success(vec![ContentBlock::text(
        serde_json::to_string_pretty(value).unwrap_or_default(),
    )])
}

/// The message as text; a known problem also carries its code, for programs.
fn error_result(error: ToolError) -> CallToolResult {
    let mut result = CallToolResult::error(vec![ContentBlock::text(error.message.clone())]);
    if let Some(code) = error.code {
        result.structured_content =
            Some(json!({"error": {"code": code, "message": error.message}}));
    }
    result
}

fn finish(result: Result<Value, ToolError>) -> Result<CallToolResult, ErrorData> {
    Ok(match result {
        Ok(value) => text_result(&value),
        Err(error) => error_result(error),
    })
}

// -------------------------------------------------------------- tools

#[derive(Deserialize, JsonSchema)]
struct ListAssetsRequest {
    /// Keep only assets this engine can use. The engine must be running;
    /// start it with `start_engine` first.
    engine: Option<String>,
    /// Keep only one asset kind: reference, qwen3_lora (a
    /// Qwen3-TTS LoRA), lora (an Irodori-TTS LoRA), speaker_embedding,
    /// gpt_condition or s2mel_lora.
    kind: Option<String>,
}

#[derive(Deserialize, JsonSchema)]
struct EngineRequest {
    /// Engine id, as listed by `list_engines`.
    engine: String,
}

#[derive(Deserialize, JsonSchema)]
struct SynthesizeRequest {
    /// The text to speak.
    text: String,
    /// Engine id. Optional when exactly one engine is running.
    engine: Option<String>,
    /// Engine parameters by key, as declared by `list_engines`. Asset
    /// parameters take an asset's `path` from `list_assets`.
    params: Option<Map<String, Value>>,
    /// Where to write the WAV file. A relative path resolves against the
    /// Studio folder; missing folders are created. Defaults to
    /// user/outputs/mcp/<timestamp>.wav in the Studio folder.
    output_path: Option<String>,
    /// Also save the result to Studio's history.
    record: Option<bool>,
}

#[tool_router]
impl Studio {
    #[tool(
        description = "List the installed TTS engines with their running state and parameters. \
Each entry has id, name, ready and params (key, type, default, min, max, options, required, label, \
description). params is null for an engine that is not running: call start_engine for it to see \
its parameters. Call this first, then start_engine for the engine you want, then synthesize."
    )]
    async fn list_engines(&self) -> Result<CallToolResult, ErrorData> {
        finish(self.do_list_engines().await)
    }

    #[tool(
        description = "List the LoRAs, reference audio, speaker embeddings and other assets in \
the Studio library (id, kind, name, family, base_model, language, path). Pass the path of an asset as the value of an asset parameter \
of synthesize. With engine, only assets that engine can use are returned and the engine must be \
running (start_engine). Renamed since 0.1.0: kind qwen3_voice is now qwen3_lora."
    )]
    async fn list_assets(
        &self,
        Parameters(request): Parameters<ListAssetsRequest>,
    ) -> Result<CallToolResult, ErrorData> {
        finish(self.do_list_assets(request).await)
    }

    #[tool(
        description = "Start an engine and wait until it is ready. Loading a model can take \
minutes. If the limit of running engines is reached, stop another one with stop_engine first. \
Afterwards list_engines shows the engine's parameters and synthesize can use it."
    )]
    async fn start_engine(
        &self,
        Parameters(request): Parameters<EngineRequest>,
        context: RequestContext<RoleServer>,
    ) -> Result<CallToolResult, ErrorData> {
        finish(self.do_start_engine(request, context).await)
    }

    #[tool(
        description = "Stop a running engine to free memory or to stay within the limit of running \
engines. Stopping an engine that is not running does nothing."
    )]
    async fn stop_engine(
        &self,
        Parameters(request): Parameters<EngineRequest>,
    ) -> Result<CallToolResult, ErrorData> {
        finish(self.do_stop_engine(request).await)
    }

    #[tool(
        description = "Synthesize speech into a WAV file and return its path, duration_secs, \
sample_rate, the engine, the validated params and the engine's metadata. Call list_engines and \
start_engine first: the engine must be running, and engine may be omitted only when exactly one \
engine is. Parameters must match the declarations from list_engines; undeclared ones are \
rejected. Use list_assets for LoRAs and reference audio. Renamed since 0.1.0: the Qwen3-TTS \
parameter voice is now lora."
    )]
    async fn synthesize(
        &self,
        Parameters(request): Parameters<SynthesizeRequest>,
    ) -> Result<CallToolResult, ErrorData> {
        finish(self.do_synthesize(request).await)
    }
}

impl Studio {
    async fn do_list_engines(&self) -> Result<Value, ToolError> {
        let engines = self.engines().await?;
        let list: Vec<Value> = engines
            .iter()
            .map(|engine| {
                let ready = engine["ready"] == json!(true);
                let params = engine["describe"]["params"]
                    .as_array()
                    .filter(|_| ready)
                    .map(|params| params.iter().map(param_entry).collect::<Vec<_>>());
                let mut entry = json!({
                    "id": engine["id"],
                    "name": engine["name"],
                    "ready": ready,
                    "params": params,
                });
                if params.is_none() {
                    entry["note"] = json!("call start_engine to load its parameters");
                }
                if let Some(languages) = engine["languages"].as_array() {
                    entry["languages"] = json!(languages);
                }
                if let Some(model) = engine["describe"]["model"].as_str().filter(|_| ready) {
                    entry["model"] = json!(model);
                }
                entry
            })
            .collect();
        Ok(Value::Array(list))
    }

    async fn do_list_assets(&self, request: ListAssetsRequest) -> Result<Value, ToolError> {
        if let Some(engine) = &request.engine {
            self.check_engine(engine).await?;
        }
        let mut query = Vec::new();
        if let Some(engine) = &request.engine {
            query.push(("engine", engine.as_str()));
        }
        if let Some(kind) = &request.kind {
            query.push(("kind", kind.as_str()));
        }
        match self.get_json("/assets", &query).await {
            Ok(body) => Ok(body["assets"].clone()),
            Err(failure) if failure.status == Some(409) => {
                Err(failure.advise("call start_engine for it, or omit engine to list every asset"))
            }
            Err(failure) => Err(failure.into()),
        }
    }

    async fn do_start_engine(
        &self,
        request: EngineRequest,
        context: RequestContext<RoleServer>,
    ) -> Result<Value, ToolError> {
        self.check_engine(&request.engine).await?;
        let path = format!("/engines/{}/start", request.engine);
        let started = tokio::time::Instant::now();
        let token = context.meta.get_progress_token();
        let call = self.post_json(&path);
        tokio::pin!(call);
        let mut ticks = tokio::time::interval(PROGRESS_INTERVAL);
        ticks.tick().await;
        let mut count = 0.0;
        let result = loop {
            tokio::select! {
                result = &mut call => break result,
                _ = ticks.tick() => {
                    count += 1.0;
                    if let Some(token) = &token {
                        let message = format!(
                            "loading engine '{}' ({} s)",
                            request.engine,
                            started.elapsed().as_secs()
                        );
                        let _ = context
                            .peer
                            .notify_progress(
                                ProgressNotificationParam::new(token.clone(), count)
                                    .with_message(message),
                            )
                            .await;
                    }
                }
            }
        };
        match result {
            Ok(body) => Ok(body),
            Err(failure) => Err(match failure.status {
                Some(409) => {
                    failure.advise("stop a running engine with stop_engine, then try again")
                }
                Some(422) => {
                    failure.advise("check the engine's installation, or try start_engine again")
                }
                _ => failure.into(),
            }),
        }
    }

    async fn do_stop_engine(&self, request: EngineRequest) -> Result<Value, ToolError> {
        self.check_engine(&request.engine).await?;
        self.post_json(&format!("/engines/{}/stop", request.engine))
            .await
            .map_err(ToolError::from)
    }

    async fn do_synthesize(&self, request: SynthesizeRequest) -> Result<Value, ToolError> {
        if request.text.trim().is_empty() {
            return Err("text is empty; pass the text to speak".into());
        }
        let engines = self.engines().await?;
        let engine = match request.engine {
            Some(id) => {
                if !engines.iter().any(|engine| engine["id"] == id.as_str()) {
                    return Err(format!(
                        "engine '{id}' not found; available: {}; call list_engines to see them",
                        ids_of(&engines)
                    )
                    .into());
                }
                id
            }
            None => {
                let ready: Vec<&Value> = engines
                    .iter()
                    .filter(|engine| engine["ready"] == json!(true))
                    .collect();
                match ready.as_slice() {
                    [only] => only["id"].as_str().unwrap_or_default().to_owned(),
                    [] => {
                        return Err(format!(
                            "no engine is running; installed engines: {}; call start_engine with one of them, then synthesize again",
                            ids_of(&engines)
                        ).into())
                    }
                    several => {
                        let owned: Vec<Value> = several.iter().map(|e| (*e).clone()).collect();
                        return Err(format!(
                            "several engines are running: {}; pass engine to choose one",
                            ids_of(&owned)
                        ).into());
                    }
                }
            }
        };
        let body = json!({
            "engine": engine,
            "text": request.text,
            "params": request.params.unwrap_or_default(),
            "record": request.record.unwrap_or(false),
        });
        let response = self
            .send(self.client.post(format!("{}/tts", self.base)).json(&body))
            .await
            .map_err(|failure| self.synthesis_error(&engine, failure))?;
        let metadata: Value = response
            .headers()
            .get("x-tts-metadata")
            .and_then(|value| value.to_str().ok())
            .and_then(|text| serde_json::from_str(text).ok())
            .unwrap_or(Value::Null);
        let wav = response
            .bytes()
            .await
            .map_err(|error| format!("cannot read the audio from the gateway: {error}"))?;
        let (sample_rate, duration_secs) = wav_info(&wav)?;
        let path = self.output_path(request.output_path.as_deref())?;
        if let Some(parent) = path.parent() {
            std::fs::create_dir_all(parent).map_err(|error| {
                format!(
                    "cannot create the folder {}: {error}; choose another output_path",
                    parent.display()
                )
            })?;
        }
        std::fs::write(&path, &wav).map_err(|error| {
            format!(
                "cannot write {}: {error}; choose another output_path",
                path.display()
            )
        })?;
        Ok(json!({
            "path": path.to_string_lossy(),
            "duration_secs": duration_secs,
            "sample_rate": sample_rate,
            "engine": engine,
            "params": metadata["params"],
            "metadata": metadata["engine"],
        }))
    }

    fn synthesis_error(&self, engine: &str, failure: Failure) -> ToolError {
        if failure.message.contains("is not running") || failure.message.contains("stopped") {
            failure.advise(&format!("call start_engine for '{engine}' and try again"))
        } else if failure.status == Some(422) {
            failure.advise(
                "check the parameters against list_engines and the assets against list_assets",
            )
        } else {
            failure.into()
        }
    }

    fn output_path(&self, requested: Option<&str>) -> Result<PathBuf, String> {
        match requested {
            Some(path) => resolve_output(&self.root, path),
            None => {
                let millis = SystemTime::now()
                    .duration_since(UNIX_EPOCH)
                    .map_or(0, |elapsed| elapsed.as_millis());
                Ok(self
                    .root
                    .join("user")
                    .join("outputs")
                    .join("mcp")
                    .join(format!("{millis}.wav")))
            }
        }
    }
}

/// Sample rate and length in seconds from a WAV header.
fn wav_info(wav: &[u8]) -> Result<(u32, f64), String> {
    let reader = hound::WavReader::new(std::io::Cursor::new(wav))
        .map_err(|error| format!("the engine returned audio that is not a WAV file: {error}"))?;
    let spec = reader.spec();
    Ok((
        spec.sample_rate,
        f64::from(reader.duration()) / f64::from(spec.sample_rate),
    ))
}

#[tool_handler(router = self.tool_router)]
impl ServerHandler for Studio {
    fn get_info(&self) -> ServerConfig {
        ServerConfig::new(ServerCapabilities::builder().enable_tools().build())
            .with_server_info(Implementation::new("tts-studio", env!("CARGO_PKG_VERSION")))
            .with_instructions(
                "Local text-to-speech. Call list_engines, start_engine for the engine you want, \
then synthesize; list_assets shows the LoRAs, reference audio and speaker embeddings to pass \
as parameters. Interface names changed since 0.1.0 and the old ones are no longer accepted: the \
Qwen3-TTS parameter and metadata key voice is now lora, the asset kind qwen3_voice is now \
qwen3_lora, and the error code voice_mismatch is now base_model_mismatch. Update saved scripts, \
prompts and notes that use the old names.",
            )
    }
}

/// An absolute path as given, or a path relative to the Studio folder. Rooted
/// paths without a drive (`\foo.wav`) and drive-relative paths (`D:foo.wav`)
/// are neither, and joining them would silently drop the Studio folder.
fn resolve_output(root: &Path, requested: &str) -> Result<PathBuf, String> {
    let path: PathBuf = Path::new(requested).components().collect();
    if path.is_absolute() {
        return Ok(path);
    }
    let has_prefix = matches!(
        path.components().next(),
        Some(std::path::Component::Prefix(_))
    );
    if path.has_root() || has_prefix {
        return Err(format!(
            "output_path '{requested}' is neither absolute nor relative; use an absolute path, or a path relative to the Studio folder"
        ));
    }
    Ok(root.join(path))
}

/// Asks the server to stop as it does for Ctrl+Break, so it stops its engines
/// and gateway cleanly, and waits up to 10 s for it to exit.
async fn stop_gracefully(child: &mut tokio::process::Child) -> bool {
    #[cfg(windows)]
    if let Some(pid) = child.id() {
        if !tokio::task::spawn_blocking(move || job::send_ctrl_break(pid))
            .await
            .unwrap_or(false)
        {
            return false;
        }
        return tokio::time::timeout(Duration::from_secs(10), child.wait())
            .await
            .is_ok();
    }
    let _ = child;
    false
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn output_paths_are_absolute_or_relative_to_the_studio_folder() {
        let root = Path::new("studio-root");
        assert_eq!(
            resolve_output(root, "out/a.wav").unwrap(),
            root.join("out").join("a.wav")
        );
        if cfg!(windows) {
            assert!(resolve_output(root, r"C:\out\a.wav").unwrap().is_absolute());
            assert!(resolve_output(root, r"\a.wav").is_err());
            assert!(resolve_output(root, "D:a.wav").is_err());
        } else {
            assert!(resolve_output(root, "/out/a.wav").unwrap().is_absolute());
        }
    }
}
