pub mod api;
mod assets;
mod audio;
mod bases;
mod engine;
mod files;
mod frb_generated;
mod gateway;
pub mod headless;
mod history;
mod injector;
mod logs;
mod models;
mod quality;
mod recording;
mod settings;
mod speech;
mod training;

use std::sync::OnceLock;

/// Runtime that owns the gateway, engine supervisors and stream forwarders, so
/// they outlive individual bridge calls.
pub(crate) fn runtime() -> &'static tokio::runtime::Runtime {
    static RUNTIME: OnceLock<tokio::runtime::Runtime> = OnceLock::new();
    RUNTIME.get_or_init(|| {
        tokio::runtime::Builder::new_multi_thread()
            .enable_all()
            .thread_name("tts-studio")
            .build()
            .expect("Tokio runtime")
    })
}

/// Runs `future` on the Studio runtime and returns its result to the caller.
pub(crate) async fn run<T: Send + 'static>(
    future: impl std::future::Future<Output = anyhow::Result<T>> + Send + 'static,
) -> anyhow::Result<T> {
    runtime().spawn(future).await?
}
