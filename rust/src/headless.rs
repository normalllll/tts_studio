//! Studio's services without the window: the gateway, the engines it starts
//! and the history, driven by the same settings file as the app. Nothing here
//! asks the user anything, so whatever the app would confirm in a dialog
//! follows the non-interactive rule instead (a request that would exceed the
//! running-engine limit fails).

use anyhow::{bail, Result};

pub use crate::settings::set_studio_dir;

use crate::api::studio::{GatewayPhase, LogLevel, LogLine};
use crate::{engine, gateway, logs, settings};

/// The Studio folder.
pub fn studio_dir() -> std::path::PathBuf {
    settings::studio_dir()
}

/// Host and port the gateway is configured to listen on, or the settings
/// error that keeps the file from being read.
pub fn gateway_address() -> Result<(String, u16)> {
    if let Some(error) = settings::load_error() {
        bail!("invalid settings file: {error}");
    }
    let gateway = settings::current().gateway;
    Ok((gateway.host, gateway.port))
}

/// Rescans the engines and starts the gateway on the configured host and
/// port (port 0 picks a free one). Returns the gateway's base URL. Engines
/// that start with Studio are not started. Callable from any async context.
pub async fn start_gateway() -> Result<String> {
    crate::run(async {
        engine::rescan();
        let status = gateway::start().await?;
        match (status.phase, status.url) {
            (GatewayPhase::Running, Some(url)) => Ok(url),
            _ => bail!(status
                .error
                .unwrap_or_else(|| "the gateway did not start".into())),
        }
    })
    .await
}

/// Stops every engine, then the gateway.
pub async fn stop_gateway() {
    let _ = crate::run(async {
        engine::stop_all().await;
        gateway::stop().await;
        Ok(())
    })
    .await;
}

/// Runs until Ctrl+C, Ctrl+Break or the console closes, then stops the
/// engines and the gateway.
pub fn serve() -> Result<()> {
    crate::runtime().block_on(async {
        let mut lines = logs::subscribe();
        tokio::spawn(async move {
            loop {
                match lines.recv().await {
                    Ok(line) => print_line(&line),
                    Err(tokio::sync::broadcast::error::RecvError::Lagged(_)) => continue,
                    Err(_) => break,
                }
            }
        });

        println!("Studio folder: {}", settings::studio_dir().display());
        println!("Settings file: {}", settings::settings_path().display());
        // The app keeps running on defaults and lets the user fix the file in
        // its settings page; without a page, running on defaults would only
        // hide the problem.
        if let Some(error) = settings::load_error() {
            bail!("invalid settings file: {error}");
        }
        let url = start_gateway().await?;
        println!("Gateway: {url}");
        engine::start_auto_engines().await;

        wait_for_exit().await;
        println!("Stopping the engines and the gateway...");
        stop_gateway().await;
        Ok(())
    })
}

fn print_line(line: &LogLine) {
    let tag = match line.level {
        LogLevel::Info | LogLevel::Output => "",
        LogLevel::Warning => "warning: ",
        LogLevel::Error => "error: ",
    };
    let text = format!("[{}] {tag}{}", line.source, line.text);
    match line.level {
        LogLevel::Warning | LogLevel::Error => eprintln!("{text}"),
        LogLevel::Info | LogLevel::Output => println!("{text}"),
    }
}

#[cfg(windows)]
async fn wait_for_exit() {
    use tokio::signal::windows;
    let (Ok(mut c), Ok(mut brk), Ok(mut close), Ok(mut shutdown)) = (
        windows::ctrl_c(),
        windows::ctrl_break(),
        windows::ctrl_close(),
        windows::ctrl_shutdown(),
    ) else {
        let _ = tokio::signal::ctrl_c().await;
        return;
    };
    tokio::select! {
        _ = c.recv() => {}
        _ = brk.recv() => {}
        _ = close.recv() => {}
        _ = shutdown.recv() => {}
    }
}

#[cfg(not(windows))]
async fn wait_for_exit() {
    let _ = tokio::signal::ctrl_c().await;
}
