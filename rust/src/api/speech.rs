use crate::{
    api::{models::blocking, problem::Problem},
    speech,
};
use anyhow::Result;
use std::path::PathBuf;

/// The sound of an audio file as 16-bit little-endian samples, 48 kHz mono.
/// `even_level` brings it to the loudness shared by all segments.
pub async fn speech_samples(path: String, even_level: bool) -> Result<Vec<u8>, Problem> {
    blocking(move || Ok(bytes(&speech::read(&PathBuf::from(path), even_level)?))).await
}

/// `samples` with exactly `frames` samples and their pitch changed by the
/// factor `pitch`, or null when speech would be cut off.
pub async fn fit_speech(
    samples: Vec<u8>,
    frames: u32,
    pitch: f64,
) -> Result<Option<Vec<u8>>, Problem> {
    blocking(move || {
        let samples: Vec<i16> = samples
            .as_chunks()
            .0
            .iter()
            .map(|pair| i16::from_le_bytes(*pair))
            .collect();
        Ok(speech::fit(&samples, frames as usize, pitch)?.map(|fitted| bytes(&fitted)))
    })
    .await
}

fn bytes(samples: &[i16]) -> Vec<u8> {
    samples
        .iter()
        .flat_map(|sample| sample.to_le_bytes())
        .collect()
}
