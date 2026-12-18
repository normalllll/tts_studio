//! Headless Studio: the gateway and engines without the window.

use std::path::PathBuf;
use std::process::ExitCode;

const USAGE: &str = "Usage: studio-server [--studio-dir <dir>]

Runs the Studio gateway and engines without a window, reading
<dir>/user/settings.json. Without --studio-dir the folder is TTS_STUDIO_DIR,
else the program's folder if it holds engines/, else the current directory.
Press Ctrl+C to stop.";

fn main() -> ExitCode {
    let mut args = std::env::args().skip(1);
    let mut studio_dir: Option<PathBuf> = None;
    while let Some(arg) = args.next() {
        match arg.as_str() {
            "--studio-dir" => match args.next() {
                Some(dir) => studio_dir = Some(dir.into()),
                None => return usage_error("--studio-dir needs a directory"),
            },
            "-h" | "--help" => {
                println!("{USAGE}");
                return ExitCode::SUCCESS;
            }
            other => return usage_error(&format!("unknown argument {other}")),
        }
    }
    if let Some(dir) = studio_dir {
        if !dir.is_dir() {
            eprintln!("no such directory: {}", dir.display());
            return ExitCode::FAILURE;
        }
        if let Err(error) = tts_studio_core::headless::set_studio_dir(dir) {
            eprintln!("error: {error:#}");
            return ExitCode::FAILURE;
        }
    }
    match tts_studio_core::headless::serve() {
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
