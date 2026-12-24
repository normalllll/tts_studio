//! Launching managed engine processes. Every child joins one Windows job object
//! that kills the whole process tree when Studio exits, so launcher chains such
//! as `uv run python ...` never outlive the host.

use super::manifest::{InstalledEngine, Launch};
use crate::{
    api::problem::{Problem, ProblemCode},
    logs, settings,
};
use anyhow::{bail, Context, Result};
use serde_json::{Map, Value};
use std::{path::Path, process::Stdio};
use tokio::{
    io::{AsyncBufReadExt, AsyncRead, BufReader},
    process::{Child, Command},
};

pub fn free_port() -> Result<u16> {
    let listener = std::net::TcpListener::bind(("127.0.0.1", 0)).context("no free local port")?;
    Ok(listener.local_addr()?.port())
}

/// The SDK file that engines written in Python import. Studio does not have it.
const SDK_FILE: &str = "tts_studio_engine.py";

/// The folder with the SDK file, which an engine brings along in its own.
fn sdk(engine: &InstalledEngine) -> Result<&Path> {
    let directory = &engine.directory;
    anyhow::ensure!(
        directory.join(SDK_FILE).is_file(),
        Problem::new(
            ProblemCode::EngineSdkMissing,
            directory.display().to_string()
        )
    );
    Ok(directory)
}

fn substitute(
    template: &str,
    engine: &InstalledEngine,
    port: u16,
    values: &Map<String, Value>,
) -> Result<String> {
    let mut output = String::new();
    let mut rest = template;
    while let Some(start) = rest.find("${") {
        output.push_str(&rest[..start]);
        let end = rest[start..]
            .find('}')
            .with_context(|| format!("unclosed placeholder in {template}"))?;
        let name = &rest[start + 2..start + end];
        let value = match name {
            "engine_dir" => engine.directory.display().to_string(),
            "studio_dir" => settings::studio_dir().display().to_string(),
            "sdk_dir" => sdk(engine)?.display().to_string(),
            "port" => port.to_string(),
            _ => match name.strip_prefix("setting.") {
                Some(key) => match values.get(key) {
                    Some(Value::String(text)) => text.clone(),
                    Some(Value::Null) | None => String::new(),
                    Some(other) => other.to_string(),
                },
                None => bail!("unknown placeholder ${{{name}}}"),
            },
        };
        output.push_str(&value);
        rest = &rest[start + end + 1..];
    }
    output.push_str(rest);
    Ok(output)
}

/// Starts an engine. Its output goes to the log, and line by line to
/// `observe`.
pub fn spawn(
    engine: &InstalledEngine,
    launch: &Launch,
    port: u16,
    values: &Map<String, Value>,
    observe: impl Fn(&str) + Clone + Send + 'static,
) -> Result<Child> {
    let render = |text: &str| substitute(text, engine, port, values);
    let program = render(&launch.command)?;
    let mut command = Command::new(&program);
    for argument in &launch.args {
        command.arg(render(argument)?);
    }
    let cwd = match &launch.cwd {
        Some(cwd) => settings::resolve(&render(cwd)?),
        None => engine.directory.clone(),
    };
    anyhow::ensure!(
        cwd.is_dir(),
        "working directory does not exist: {}",
        cwd.display()
    );
    command.current_dir(&cwd);
    command
        .env("TTS_STUDIO_PORT", port.to_string())
        .env("TTS_STUDIO_SETTINGS", serde_json::to_string(values)?)
        .env("TTS_STUDIO_ENGINE_DIR", &engine.directory)
        .env("TTS_STUDIO_PARENT_PID", std::process::id().to_string())
        .env("PYTHONUNBUFFERED", "1")
        .env("PYTHONIOENCODING", "utf-8");
    // Python looks beside the script it runs, which may lie elsewhere.
    if let Ok(directory) = sdk(engine) {
        let existing = std::env::var_os("PYTHONPATH").unwrap_or_default();
        let paths = [directory.to_owned()]
            .into_iter()
            .chain(std::env::split_paths(&existing));
        command.env("PYTHONPATH", std::env::join_paths(paths)?);
    }
    for (key, value) in &launch.env {
        command.env(key, render(value)?);
    }
    command
        .stdin(Stdio::null())
        .stdout(Stdio::piped())
        .stderr(Stdio::piped());
    let id = engine.manifest.id.clone();
    let mut child = spawn_hidden(command, &id).map_err(|error| {
        logs::error(&id, format!("cannot start {program}: {error}"));
        Problem::new(ProblemCode::EngineMissing, program)
    })?;
    if let Some(stdout) = child.stdout.take() {
        tokio::spawn(forward(id.clone(), stdout, observe.clone()));
    }
    if let Some(stderr) = child.stderr.take() {
        tokio::spawn(forward(id, stderr, observe));
    }
    Ok(child)
}

/// Starts a process without a console window. It ends with Studio, and with
/// the returned handle. `source` names it in the log.
pub fn spawn_hidden(mut command: Command, source: &str) -> std::io::Result<Child> {
    command.kill_on_drop(true);
    #[cfg(windows)]
    command.creation_flags(0x0800_0000); // CREATE_NO_WINDOW
    let child = command.spawn()?;
    #[cfg(windows)]
    if let Some(pid) = child.id() {
        if let Err(error) = job::assign(pid) {
            logs::warn(source, format!("process tree guard unavailable: {error:#}"));
        }
    }
    Ok(child)
}

async fn forward(source: String, stream: impl AsyncRead + Unpin, observe: impl Fn(&str)) {
    let mut reader = BufReader::new(stream);
    let mut buffer = Vec::new();
    loop {
        buffer.clear();
        match reader.read_until(b'\n', &mut buffer).await {
            Ok(0) | Err(_) => break,
            Ok(_) => {
                let text = String::from_utf8_lossy(&buffer);
                // Progress bars rewrite one line with carriage returns; keep the latest state.
                let text = text
                    .trim_end()
                    .rsplit('\r')
                    .next()
                    .unwrap_or_default()
                    .trim_end();
                if !text.is_empty() {
                    observe(text);
                    logs::push(&source, logs::LogLevel::Output, text);
                }
            }
        }
    }
}

#[cfg(windows)]
mod job {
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
            // Intentionally never closed: the OS closes it when Studio exits,
            // which terminates every engine process tree.
            Some(Job(handle))
        })
        .as_ref()
    }

    pub fn assign(pid: u32) -> Result<()> {
        let Some(job) = job() else {
            bail!("cannot create job object");
        };
        unsafe {
            let process = OpenProcess(PROCESS_SET_QUOTA | PROCESS_TERMINATE, 0, pid);
            if process.is_null() {
                bail!("cannot open process {pid}");
            }
            let ok = AssignProcessToJobObject(job.0, process);
            CloseHandle(process);
            if ok == 0 {
                bail!("cannot assign process {pid} to job object");
            }
        }
        Ok(())
    }

    /// Terminates a process together with everything it started.
    pub fn kill_tree(pid: u32) {
        let _ = std::process::Command::new("taskkill")
            .args(["/PID", &pid.to_string(), "/T", "/F"])
            .stdout(std::process::Stdio::null())
            .stderr(std::process::Stdio::null())
            .creation_flags_no_window()
            .status();
    }

    trait NoWindow {
        fn creation_flags_no_window(&mut self) -> &mut Self;
    }
    impl NoWindow for std::process::Command {
        fn creation_flags_no_window(&mut self) -> &mut Self {
            use std::os::windows::process::CommandExt;
            self.creation_flags(0x0800_0000)
        }
    }
}

/// Stops a child and, on Windows, every process it spawned.
pub async fn terminate(child: &mut Child) {
    #[cfg(windows)]
    if let Some(pid) = child.id() {
        tokio::task::spawn_blocking(move || job::kill_tree(pid))
            .await
            .ok();
    }
    let _ = child.kill().await;
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::files::testing::Temp;
    use serde_json::json;

    #[test]
    fn the_sdk_file_is_taken_from_the_folder_of_the_engine() {
        let temp = Temp::new();
        let engine = InstalledEngine {
            manifest: serde_json::from_value(json!({"protocol": 1, "id": "a", "name": "A"}))
                .unwrap(),
            directory: temp.path("engine"),
        };
        let folder = engine.directory.display().to_string();
        let render = |text: &str| substitute(text, &engine, 7, &Map::new());
        let problem = Problem::from_error(render("${sdk_dir};x").unwrap_err());
        assert_eq!(problem.code, ProblemCode::EngineSdkMissing);
        assert_eq!(problem.detail, folder);
        // Engines that do not ask for it are not concerned.
        assert_eq!(
            render("${engine_dir}:${port}").unwrap(),
            format!("{folder}:7")
        );
        temp.write("engine/tts_studio_engine.py", "");
        assert_eq!(render("${sdk_dir};x").unwrap(), format!("{folder};x"));
    }
}
