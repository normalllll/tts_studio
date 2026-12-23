//! A gateway port another program holds is named in the error.

mod common;

use common::block_on;
use serde_json::json;

#[test]
fn a_taken_port_is_reported() {
    let taken = std::net::TcpListener::bind("127.0.0.1:0").unwrap();
    let address = taken.local_addr().unwrap().to_string();
    let root = std::env::temp_dir().join(format!("tts-studio-it-{:016x}", rand::random::<u64>()));
    std::fs::create_dir_all(root.join("user")).unwrap();
    std::fs::write(
        root.join("user").join("settings.json"),
        json!({"gateway": {"port": taken.local_addr().unwrap().port()}}).to_string(),
    )
    .unwrap();
    tts_studio_core::headless::set_studio_dir(root.clone()).unwrap();
    let error = block_on(tts_studio_core::headless::start_gateway()).unwrap_err();
    let _ = std::fs::remove_dir_all(&root);
    assert_eq!(
        error.to_string(),
        format!("cannot listen on {address}: the port is in use or reserved by another program")
    );
}
