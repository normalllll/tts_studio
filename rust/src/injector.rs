//! Jianying bridge injection through the prebuilt JianyingPluginHost library.
//! The host loads the embedded bridge DLL into the running editor and reports
//! its connection state.

use crate::api::jianying::{InjectorPhase, InjectorStatus};
use anyhow::Result;

#[cfg(jianying_injector)]
mod native {
    use std::ffi::{c_char, CStr};

    #[repr(C)]
    #[derive(Default, Debug)]
    pub struct Snapshot {
        pub pid: u32,
        pub phase: u32,
        pub result: u32,
        pub port: u32,
    }
    unsafe extern "C" {
        fn jtp_control(
            port: u32,
            bytes: *const u8,
            size: usize,
            output: *mut Snapshot,
            error: *mut c_char,
            capacity: usize,
        ) -> u32;
    }
    /// `port: None` only queries; `Some(port)` injects (or retargets) the bridge.
    pub fn control(port: Option<u16>) -> Result<Snapshot, String> {
        static DLL: &[u8] = include_bytes!(env!("JIANYING_PLUGIN_DLL"));
        let mut snapshot = Snapshot::default();
        let mut error = [0 as c_char; 1024];
        let result = unsafe {
            jtp_control(
                port.unwrap_or(0).into(),
                DLL.as_ptr(),
                DLL.len(),
                &mut snapshot,
                error.as_mut_ptr(),
                error.len(),
            )
        };
        if result == 0 {
            Ok(snapshot)
        } else {
            Err(unsafe { CStr::from_ptr(error.as_ptr()) }
                .to_string_lossy()
                .into_owned())
        }
    }
}

#[cfg_attr(not(jianying_injector), allow(dead_code))]
fn initialization_error(result: u32) -> Option<String> {
    (result != 0).then(|| {
        format!("the Jianying plugin failed to start (code {result}); close Jianying and try again")
    })
}

pub fn available() -> bool {
    cfg!(jianying_injector)
}

pub fn control(port: Option<u16>) -> Result<InjectorStatus> {
    #[cfg(jianying_injector)]
    {
        let status = native::control(port).map_err(anyhow::Error::msg)?;
        let phase = match status.phase {
            1 => InjectorPhase::Starting,
            2 => InjectorPhase::Online,
            3 => InjectorPhase::Failed,
            4 => InjectorPhase::Unresponsive,
            _ => InjectorPhase::Offline,
        };
        Ok(InjectorStatus {
            available: true,
            phase,
            process_id: status.pid,
            port: status.port,
            error: initialization_error(status.result),
        })
    }
    #[cfg(not(jianying_injector))]
    {
        let _ = port;
        Ok(InjectorStatus {
            available: false,
            phase: InjectorPhase::Offline,
            process_id: 0,
            port: 0,
            error: Some(
                "this build does not include the Jianying injector (it needs Windows x64 and the JianyingTtsBridge binaries)".into(),
            ),
        })
    }
}
