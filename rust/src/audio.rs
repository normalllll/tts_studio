//! Post-processing applied to engine output before anything else sees it.

use anyhow::{Context, Result};

/// Quiet kept before the first and after the last loud frame, so word onsets
/// and tails survive the cut.
const TRIM_PAD_SECS: f64 = 0.1;
/// Frames below this fraction of the clip's peak count as silence (−40 dB).
const TRIM_THRESHOLD: f32 = 0.01;

enum Samples {
    Int(Vec<i32>, f32),
    Float(Vec<f32>),
}

/// Cuts the quiet lead-in and tail of a WAV, keeping the sample format.
/// A silent clip is returned unchanged.
pub fn trim_silence(wav: &[u8]) -> Result<Vec<u8>> {
    let mut reader = hound::WavReader::new(std::io::Cursor::new(wav)).context("not a valid WAV")?;
    let spec = reader.spec();
    let channels = usize::from(spec.channels.max(1));
    let samples = match spec.sample_format {
        hound::SampleFormat::Float => {
            Samples::Float(reader.samples::<f32>().collect::<Result<_, _>>()?)
        }
        hound::SampleFormat::Int => {
            let scale = (1u64 << (spec.bits_per_sample - 1)) as f32;
            Samples::Int(reader.samples::<i32>().collect::<Result<_, _>>()?, scale)
        }
    };
    let amplitude = |i: usize| match &samples {
        Samples::Int(values, scale) => values[i].unsigned_abs() as f32 / scale,
        Samples::Float(values) => values[i].abs(),
    };
    let len = match &samples {
        Samples::Int(values, _) => values.len(),
        Samples::Float(values) => values.len(),
    };
    let frames = len / channels;
    let level = |frame: usize| {
        (0..channels)
            .map(|c| amplitude(frame * channels + c))
            .fold(0.0, f32::max)
    };
    let peak = (0..frames).map(level).fold(0.0, f32::max);
    let threshold = peak * TRIM_THRESHOLD;
    let (Some(first), Some(last)) = (
        (0..frames).find(|&f| level(f) > threshold),
        (0..frames).rev().find(|&f| level(f) > threshold),
    ) else {
        return Ok(wav.to_vec());
    };
    let pad = (TRIM_PAD_SECS * f64::from(spec.sample_rate)) as usize;
    let range = first.saturating_sub(pad) * channels..(last + 1 + pad).min(frames) * channels;
    let mut buffer = std::io::Cursor::new(Vec::new());
    let mut writer = hound::WavWriter::new(&mut buffer, spec)?;
    match &samples {
        Samples::Int(values, _) => values[range]
            .iter()
            .try_for_each(|&v| writer.write_sample(v))?,
        Samples::Float(values) => values[range]
            .iter()
            .try_for_each(|&v| writer.write_sample(v))?,
    }
    writer.finalize()?;
    Ok(buffer.into_inner())
}

#[cfg(test)]
mod tests {
    use super::*;

    fn wav(samples: &[i16]) -> Vec<u8> {
        let spec = hound::WavSpec {
            channels: 1,
            sample_rate: 1000,
            bits_per_sample: 16,
            sample_format: hound::SampleFormat::Int,
        };
        let mut buffer = std::io::Cursor::new(Vec::new());
        let mut writer = hound::WavWriter::new(&mut buffer, spec).unwrap();
        samples
            .iter()
            .for_each(|&s| writer.write_sample(s).unwrap());
        writer.finalize().unwrap();
        buffer.into_inner()
    }

    fn samples(wav: &[u8]) -> Vec<i16> {
        hound::WavReader::new(std::io::Cursor::new(wav))
            .unwrap()
            .samples()
            .map(Result::unwrap)
            .collect()
    }

    #[test]
    fn trims_quiet_ends_but_keeps_padding() {
        // 1 kHz clip: 500 ms of near-silence, 200 ms of speech, 800 ms tail.
        let mut input = vec![50i16; 500];
        input.extend(std::iter::repeat_n(10_000i16, 200));
        input.extend(std::iter::repeat_n(-30i16, 800));
        let output = samples(&trim_silence(&wav(&input)).unwrap());
        // 100 ms pad (100 samples) on each side of the loud part.
        assert_eq!(output.len(), 100 + 200 + 100);
        assert_eq!(output[100], 10_000);
        assert_eq!(output[99], 50);
    }

    #[test]
    fn leaves_silent_clip_unchanged() {
        let input = wav(&[0; 300]);
        assert_eq!(trim_silence(&input).unwrap(), input);
    }
}
