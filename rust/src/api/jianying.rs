use crate::{api::studio::GatewayPhase, gateway, injector, run, settings};
use anyhow::{ensure, Context, Result};

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum InjectorPhase {
    Offline,
    Starting,
    Online,
    Failed,
    Unresponsive,
}

#[derive(Debug, Clone)]
pub struct InjectorStatus {
    /// False when this build does not contain the injector.
    pub available: bool,
    pub phase: InjectorPhase,
    pub process_id: u32,
    /// Gateway port the injected bridge forwards to.
    pub port: u32,
    pub error: Option<String>,
}

/// Whether this build contains the injector.
#[flutter_rust_bridge::frb(sync)]
pub fn injector_available() -> bool {
    injector::available()
}

pub async fn injector_status() -> Result<InjectorStatus> {
    run(async { tokio::task::spawn_blocking(|| injector::control(None)).await? }).await
}

/// Injects the bridge into the running Jianying process and points it at the
/// gateway. The gateway must listen on an IPv4 local address.
pub async fn start_injector() -> Result<InjectorStatus> {
    run(async {
        ensure!(
            injector::available(),
            "this build does not include the Jianying injector"
        );
        let status = gateway::status();
        ensure!(
            status.phase == GatewayPhase::Running,
            "start the gateway first"
        );
        let host = settings::current().gateway.host;
        ensure!(
            host == "127.0.0.1" || host == "0.0.0.0",
            "Jianying injection needs the gateway to listen on 127.0.0.1 or 0.0.0.0"
        );
        let port = status.port.context("gateway port is unavailable")?;
        tokio::task::spawn_blocking(move || injector::control(Some(port))).await?
    })
    .await
}
