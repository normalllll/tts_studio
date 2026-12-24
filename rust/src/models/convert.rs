//! Converts original Irodori weights to the model file an engine loads: the
//! configuration in the weights' metadata becomes files inside the model, and
//! `audiocpp_gguf` packs them with the tokenizer and the codec.

use super::{codec, download, set, Catalog, Folders, Model};
use crate::{
    api::{
        models::ModelPhase,
        problem::{Problem, ProblemCode},
    },
    engine::{diagnose::diagnose, process},
    files::{Gguf, Safetensors},
    logs,
};
use anyhow::{bail, ensure, Context, Result};
use serde_json::Value;
use std::{fs, path::Path, process::Stdio, time::Duration};
use tokio::{
    io::{AsyncBufReadExt, BufReader},
    process::Command,
};
use tokio_util::sync::CancellationToken;

/// Metadata of the original weights and the file it becomes.
const SIDECARS: [(&str, &str); 2] = [
    ("config_json", "model_config.json"),
    ("text_encoder_config_json", "text_encoder_config.json"),
];

pub async fn convert(
    folders: &Folders,
    catalog: &Catalog,
    model: &Model,
    cancel: &CancellationToken,
) -> Result<()> {
    let id = model.id.as_str();
    set(id, ModelPhase::Converting, 0, model.installed_size);
    let codec = folders.codec(catalog);
    if !codec.is_file() {
        let (weights, output, token) = (
            folders.codec_weights(catalog),
            codec.clone(),
            cancel.clone(),
        );
        tokio::task::spawn_blocking(move || {
            codec::convert(codec::index(), &weights, &output, &token)
        })
        .await??;
        let _ = fs::remove_file(folders.codec_weights(catalog));
    }

    let originals = folders.originals(model);
    let weights = originals.join("model.safetensors");
    let header = Safetensors::open(&weights)?;
    // Beside the originals, which are packed whole.
    let work = folders.downloads().join(format!("{id}.work"));
    let _ = fs::remove_dir_all(&work);
    fs::create_dir_all(&work)?;
    let output = work.join("model.gguf");
    let result = async {
        let mut command = Command::new(&folders.converter);
        command
            .arg("--family")
            .arg(&model.family)
            .arg("--input")
            .arg(joined("model_weights=", &weights))
            .arg("--input")
            .arg(joined("codec_weights=", &codec))
            .arg("--root")
            .arg(&originals)
            .args(["--type", "orig", "--output"])
            .arg(&output);
        for (key, name) in SIDECARS {
            let Some(text) = header.metadata(key) else {
                continue;
            };
            serde_json::from_str::<Value>(text)
                .map_err(|_| Problem::new(ProblemCode::InvalidConfig, name))?;
            let path = work.join(name);
            fs::write(&path, text)?;
            let mut value = path.into_os_string();
            value.push(format!("={name}"));
            command.arg("--sidecar").arg(value);
        }
        command.current_dir(&work);
        run(command, &output, model, cancel).await?;
        // Every tensor of both inputs is in the file.
        let tensors = Gguf::open(&output)?.tensors;
        let expected = header.tensors().count() + codec::index().tensor_count();
        ensure!(
            tensors == expected,
            Problem::new(
                ProblemCode::ConversionFailed,
                format!("{tensors} of {expected} tensors")
            )
        );
        download::publish(&output, &folders.target(model))
    }
    .await;
    let _ = fs::remove_dir_all(&work);
    result
}

fn joined(prefix: &str, path: &Path) -> std::ffi::OsString {
    let mut value = std::ffi::OsString::from(prefix);
    value.push(path);
    value
}

async fn run(
    mut command: Command,
    output: &Path,
    model: &Model,
    cancel: &CancellationToken,
) -> Result<()> {
    command
        .stdin(Stdio::null())
        .stdout(Stdio::null())
        .stderr(Stdio::piped());
    let mut child =
        process::spawn_hidden(command, super::LOG).context("cannot start the model converter")?;
    let mut lines = BufReader::new(child.stderr.take().context("no converter output")?).lines();
    let mut ticks = tokio::time::interval(Duration::from_millis(500));
    let (mut last, mut reading) = (String::new(), true);
    let status = loop {
        tokio::select! {
            () = cancel.cancelled() => {
                process::terminate(&mut child).await;
                bail!(Problem::new(ProblemCode::Cancelled, ""));
            }
            line = lines.next_line(), if reading => match line {
                Ok(Some(line)) if !line.trim().is_empty() => {
                    logs::push(super::LOG, logs::LogLevel::Output, line.trim_end());
                    last = line.trim().to_owned();
                }
                Ok(Some(_)) => {}
                Ok(None) | Err(_) => reading = false,
            },
            status = child.wait(), if !reading => break status?,
            _ = ticks.tick() => {
                let written = fs::metadata(output).map_or(0, |file| file.len());
                set(&model.id, ModelPhase::Converting, written.min(model.installed_size), model.installed_size);
            }
        }
    };
    if !status.success() {
        if crate::files::free_space(output).is_some_and(|free| free < 64 << 20) {
            bail!(Problem::new(ProblemCode::DiskFull, last));
        }
        // It refuses to run with missing or foreign libraries.
        bail!(diagnose(&last).unwrap_or_else(|| Problem::new(ProblemCode::ConversionFailed, last)));
    }
    Ok(())
}
