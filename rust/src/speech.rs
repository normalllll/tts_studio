//! Processing of dubbing speech: 48 kHz mono samples, level, tempo and pitch.

use crate::{api::problem::Problem, api::problem::ProblemCode, files::file_name, recording};
use anyhow::{anyhow, ensure, Context, Result};
use audioadapter_buffers::direct::InterleavedSlice;
use ebur128::{EbuR128, Mode};
use libsonic::SonicStream;
use rubato::{Fft, FixedSync, Resampler};
use std::path::Path;

/// Sample rate of everything the dubbing page renders.
pub const RATE: u32 = 48_000;
/// Integrated loudness an even level aims at, in LUFS.
const LOUDNESS: f64 = -18.0;
/// Highest true peak an even level leaves, -2 dBTP.
const TRUE_PEAK: f32 = 0.794_328_2;
/// Highest sample peak after a change of tempo or pitch.
const PEAK: f32 = 0.97;
/// Samples this quiet do not count as speech, of 32768.
const QUIET: i32 = 8;

fn milliseconds(count: usize) -> usize {
    count * RATE as usize / 1000
}

/// The sound of a recording as 48 kHz mono. With `even_level` its loudness is
/// brought to [`LOUDNESS`].
pub fn read(path: &Path, even_level: bool) -> Result<Vec<i16>> {
    let mut mono = read_mono(path, RATE)?;
    if even_level {
        level(&mut mono)?;
    }
    Ok(to_i16(&mono))
}

/// The sound of a recording as mono samples at `target` Hz.
pub fn read_mono(path: &Path, target: u32) -> Result<Vec<f32>> {
    let mut mono = Vec::new();
    let mut rate = target;
    recording::read(path, |samples, current, channels| {
        rate = current;
        mono.extend(
            samples
                .chunks_exact(channels)
                .map(|frame| frame.iter().sum::<f32>() / channels as f32),
        );
        Ok(true)
    })?;
    ensure!(
        !mono.is_empty(),
        Problem::new(ProblemCode::AudioUnreadable, file_name(path))
    );
    if rate != target {
        mono = resampled(&mono, rate, target)?;
    }
    Ok(mono)
}

/// `samples` at another rate, as long as before.
pub fn resampled(samples: &[f32], from: u32, to: u32) -> Result<Vec<f32>> {
    let frames = samples.len() as f64 * f64::from(to) / f64::from(from);
    let mut output = resample(samples, from, to)?;
    output.resize(frames.round() as usize, 0.0);
    Ok(output)
}

/// Changes the length of `speech` to exactly `frames` samples without changing
/// its pitch, then its pitch by the factor `pitch`. None when it cannot be done
/// without cutting speech off.
pub fn fit(speech: &[i16], frames: usize, pitch: f64) -> Result<Option<Vec<i16>>> {
    if speech.len() == frames && pitch == 1.0 {
        return Ok(Some(speech.to_vec()));
    }
    ensure!(
        !speech.is_empty() && frames > 0 && (0.1..=10.0).contains(&pitch),
        "nothing to fit"
    );
    let mut source: Vec<f32> = speech.iter().map(|&s| f32::from(s) / 32768.0).collect();
    // The change of tempo works in whole pitch periods, so the last one may end
    // past the target. Silence after the speech shows by how much.
    source.resize(source.len() + milliseconds(100), 0.0);
    if pitch != 1.0 {
        source = resample(&source, (f64::from(RATE) * pitch).round() as u32, RATE)?;
    }
    let mut tempo = speech.len() as f64 / frames as f64 / pitch;
    for _ in 0..12 {
        let mut fitted = stretch(&source, tempo)?;
        let peaks: Vec<f32> = fitted.iter().map(|sample| sample.abs()).collect();
        limit(&mut fitted, &peaks, PEAK, milliseconds(5), milliseconds(50));
        let mut fitted = to_i16(&fitted);
        let end = fitted
            .iter()
            .rposition(|&sample| i32::from(sample).abs() > QUIET)
            .map_or(0, |last| last + 1);
        if end <= frames {
            fitted.resize(frames, 0);
            return Ok(Some(fitted));
        }
        // Only the rounding to pitch periods is made up for, not a target that
        // is too short.
        if end - frames > milliseconds(50) {
            break;
        }
        tempo *= (end + 48) as f64 / frames as f64;
    }
    Ok(None)
}

fn to_i16(samples: &[f32]) -> Vec<i16> {
    // A float to integer cast saturates.
    samples
        .iter()
        .map(|s| (s * 32768.0).round() as i16)
        .collect()
}

fn resample(samples: &[f32], from: u32, to: u32) -> Result<Vec<f32>> {
    let mut resampler = Fft::<f32>::new(from as usize, to as usize, 1024, 1, FixedSync::Both)
        .context("resampler")?;
    let input = InterleavedSlice::new(samples, 1, samples.len())?;
    Ok(resampler
        .process_all(&input, samples.len(), None)
        .context("resampler")?
        .take_data())
}

fn stretch(samples: &[f32], tempo: f64) -> Result<Vec<f32>> {
    // Beyond this the library would quietly use another tempo.
    ensure!((0.05..=20.0).contains(&tempo), "tempo {tempo:.2}");
    let mut stream = SonicStream::new(RATE, 1).map_err(|error| anyhow!("{error:?}"))?;
    stream.set_speed(tempo as f32);
    stream.write_f32(samples);
    stream.flush();
    let frames = stream.available_frames();
    Ok(stream.read_f32(frames))
}

/// One gain for the whole recording, so the level inside it stays as spoken.
fn level(samples: &mut [f32]) -> Result<()> {
    // Peaks between samples, found at four times the rate.
    let fine = resample(samples, RATE, RATE * 4)?;
    let peaks: Vec<f32> = (0..samples.len())
        .map(|i| {
            let near = fine.get(i * 4..(i * 4 + 4).min(fine.len())).unwrap_or(&[]);
            near.iter()
                .fold(samples[i].abs(), |peak, s| peak.max(s.abs()))
        })
        .collect();
    let peak = peaks.iter().copied().fold(0.0, f32::max);
    let mut meter = EbuR128::new(1, RATE, Mode::I)?;
    meter.add_frames_f32(samples)?;
    let loudness = meter.loudness_global()?;
    let mut gain = 10f64.powf((LOUDNESS - loudness) / 20.0) as f32;
    // A short clip has too little sound for a reliable loudness, or none at
    // all: its peak bounds the gain.
    if samples.len() < milliseconds(3000) {
        gain = gain.min(TRUE_PEAK / peak);
    }
    if peak == 0.0 || !gain.is_finite() {
        return Ok(());
    }
    samples.iter_mut().for_each(|sample| *sample *= gain);
    let peaks: Vec<f32> = peaks.iter().map(|peak| peak * gain).collect();
    limit(
        samples,
        &peaks,
        TRUE_PEAK,
        milliseconds(10),
        milliseconds(100),
    );
    Ok(())
}

/// Turns the level down smoothly around every one of `peaks` above `ceiling`,
/// starting `attack` samples ahead of it and recovering over about `release`.
fn limit(samples: &mut [f32], peaks: &[f32], ceiling: f32, attack: usize, release: usize) {
    if peaks.iter().all(|&peak| peak <= ceiling) {
        return;
    }
    let recovery = 1.0 - (-1.0 / release as f32).exp();
    let mut held = 1.0f32;
    // The gain every sample needs, held and released after a peak.
    let needed: Vec<f32> = peaks
        .iter()
        .map(|&peak| {
            held = (held + (1.0 - held) * recovery).min(ceiling / peak.max(ceiling));
            held
        })
        .collect();
    // The least of the next `attack` samples, averaged over the last `attack`:
    // a ramp that is all the way down when the peak arrives.
    let mut lowest = std::collections::VecDeque::<usize>::new();
    let mut ahead = vec![1.0f32; samples.len() + attack - 1];
    for (at, slot) in ahead.iter_mut().enumerate() {
        if let Some(&next) = needed.get(at) {
            while lowest.back().is_some_and(|&i| needed[i] >= next) {
                lowest.pop_back();
            }
            lowest.push_back(at);
        }
        while lowest.front().is_some_and(|&i| i + attack <= at) {
            lowest.pop_front();
        }
        *slot = lowest.front().map_or(1.0, |&i| needed[i]);
    }
    let mut sum: f64 = ahead[..attack].iter().map(|&gain| f64::from(gain)).sum();
    for (i, sample) in samples.iter_mut().enumerate() {
        *sample *= (sum / attack as f64) as f32;
        if let Some(&next) = ahead.get(i + attack) {
            sum += f64::from(next) - f64::from(ahead[i]);
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::files::testing::Temp;
    use std::f64::consts::TAU;

    /// A voice-like sound: harmonics of `pitch` Hz in syllables with pauses.
    fn voice(seconds: f64, pitch: f64, peak: f64) -> Vec<i16> {
        (0..(seconds * f64::from(RATE)) as usize)
            .map(|i| {
                let t = i as f64 / f64::from(RATE);
                let tone: f64 = (1..6)
                    .map(|n| (TAU * pitch * f64::from(n) * t).sin() / f64::from(n))
                    .sum();
                let syllable = (TAU * 2.0 * t).sin().max(0.0);
                (tone * syllable * peak / 1.7 * 32767.0) as i16
            })
            .collect()
    }

    fn wav(temp: &Temp, rate: u32, channels: u16, samples: &[i16]) -> std::path::PathBuf {
        let path = temp.path(&format!("{rate}-{channels}.wav"));
        let mut writer = hound::WavWriter::create(
            &path,
            hound::WavSpec {
                channels,
                sample_rate: rate,
                bits_per_sample: 16,
                sample_format: hound::SampleFormat::Int,
            },
        )
        .unwrap();
        for sample in samples {
            for _ in 0..channels {
                writer.write_sample(*sample).unwrap();
            }
        }
        writer.finalize().unwrap();
        path
    }

    /// The strongest period between 80 and 500 Hz, as a frequency.
    fn pitch_of(samples: &[i16]) -> f64 {
        let loudest = samples
            .chunks(9600)
            .max_by(|a, b| power(a).total_cmp(&power(b)));
        let middle = loudest.unwrap();
        let score = |lag: usize| -> f64 {
            let pairs = middle.iter().zip(&middle[lag..]);
            let (sum, energy) = pairs.fold((0.0, 1.0), |(sum, energy), (&a, &b)| {
                let (a, b) = (f64::from(a), f64::from(b));
                (sum + a * b, energy + (a * a + b * b) / 2.0)
            });
            sum / energy
        };
        let best = (96..600).max_by(|&a, &b| score(a).total_cmp(&score(b)));
        f64::from(RATE) / best.unwrap() as f64
    }

    fn loudness(samples: &[i16]) -> f64 {
        let mut meter = EbuR128::new(1, RATE, Mode::I).unwrap();
        meter.add_frames_i16(samples).unwrap();
        meter.loudness_global().unwrap()
    }

    fn power(samples: &[i16]) -> f64 {
        let sum: f64 = samples.iter().map(|&s| f64::from(s).powi(2)).sum();
        sum / samples.len() as f64
    }

    fn peak(samples: &[i16]) -> f64 {
        samples
            .iter()
            .map(|s| f64::from(*s).abs())
            .fold(0.0, f64::max)
            / 32768.0
    }

    #[test]
    fn samples_at_the_working_rate_are_kept() {
        let temp = Temp::new();
        let source = voice(0.5, 200.0, 0.5);
        for channels in [1, 2] {
            let path = wav(&temp, RATE, channels, &source);
            assert_eq!(read(&path, false).unwrap(), source);
        }
    }

    #[test]
    fn other_rates_keep_length_and_pitch() {
        let temp = Temp::new();
        for rate in [8000u32, 16000, 22050, 24000, 44100, 96000] {
            let frames = rate as usize + 7;
            let source: Vec<i16> = (0..frames)
                .map(|i| ((TAU * 250.0 * i as f64 / f64::from(rate)).sin() * 9000.0) as i16)
                .collect();
            let read = read(&wav(&temp, rate, 1, &source), false).unwrap();
            let expected = (frames as f64 * f64::from(RATE) / f64::from(rate)).round();
            assert_eq!(read.len(), expected as usize, "{rate}");
            let rises = read.windows(2).filter(|w| w[0] < 0 && w[1] >= 0).count();
            assert!((248..=251).contains(&rises), "{rate}: {rises}");
            let middle = peak(&read[4000..read.len() - 4000]);
            assert!(
                (middle - 9000.0 / 32768.0).abs() < 0.003,
                "{rate}: {middle}"
            );
        }
    }

    #[test]
    fn length_and_pitch_change_independently_and_exactly() {
        let source = voice(1.5, 200.0, 0.5);
        for tempo in [0.25, 0.5, 0.7, 0.93, 1.0, 1.07, 1.4, 2.0, 4.0] {
            for semitones in [-6.0, 0.0, 6.0] {
                let pitch = 2f64.powf(semitones / 12.0);
                let frames = (source.len() as f64 / tempo).round() as usize;
                let fitted = fit(&source, frames, pitch).unwrap().expect("fits");
                assert_eq!(fitted.len(), frames, "{tempo} {semitones}");
                let heard = pitch_of(&fitted) / 200.0 / pitch;
                assert!((heard - 1.0).abs() < 0.03, "{tempo} {semitones}: {heard}");
                let level = 10.0 * (power(&fitted) / power(&source)).log10();
                assert!(level.abs() < 1.0, "{tempo} {semitones}: {level} dB");
            }
        }
    }

    #[test]
    fn an_unchanged_clip_stays_as_it_is() {
        let source = voice(0.3, 180.0, 0.9);
        assert_eq!(fit(&source, source.len(), 1.0).unwrap(), Some(source));
    }

    #[test]
    fn short_and_silent_clips_get_their_length() {
        for source in [
            voice(0.001, 200.0, 0.5),
            vec![0; 4800],
            voice(0.02, 90.0, 1.0),
        ] {
            for frames in [source.len() / 4, source.len() * 3 / 4, source.len() * 5 / 4] {
                if let Some(fitted) = fit(&source, frames.max(48), 1.0).unwrap() {
                    assert_eq!(fitted.len(), frames.max(48));
                }
            }
        }
    }

    #[test]
    fn an_impossible_tempo_is_refused() {
        assert!(fit(&voice(2.0, 200.0, 0.5), 480, 1.0).is_err());
    }

    #[test]
    fn speech_up_to_the_last_sample_still_fits() {
        for pitch in [90.0, 210.0, 390.0] {
            let speech: Vec<i16> = (0..60_000)
                .map(|i| ((TAU * pitch * f64::from(i) / 48e3).sin() * 9000.0) as i16)
                .collect();
            for length in [40_011, 52_123, 60_000] {
                for tempo in [0.7, 0.9, 1.1, 1.4] {
                    let frames = (length as f64 / tempo).round() as usize;
                    let fitted = fit(&speech[..length], frames, 1.0).unwrap();
                    assert!(fitted.is_some(), "{pitch} {length} {tempo}");
                }
            }
        }
    }

    #[test]
    fn a_change_of_tempo_does_not_clip() {
        let fitted = fit(&voice(1.0, 200.0, 1.0), RATE as usize * 11 / 10, 1.3);
        let fitted = fitted.unwrap().unwrap();
        assert!(peak(&fitted) <= f64::from(PEAK) + 1e-4);
    }

    #[test]
    fn quiet_and_loud_recordings_meet_at_one_loudness() {
        let temp = Temp::new();
        for level in [0.02, 0.2, 0.95] {
            let source = voice(5.0, 200.0, level);
            let even = read(&wav(&temp, RATE, 1, &source), true).unwrap();
            assert_eq!(even.len(), source.len());
            assert!((loudness(&even) - LOUDNESS).abs() < 0.6, "{level}");
            assert!(peak(&even) <= f64::from(TRUE_PEAK) + 1e-3, "{level}");
        }
    }

    #[test]
    fn the_peak_bounds_the_gain_of_a_short_clip() {
        let temp = Temp::new();
        let mut source = voice(1.5, 200.0, 0.05);
        source[12_000] = 16_384;
        let even = read(&wav(&temp, RATE, 1, &source), true).unwrap();
        let gain = loudness(&even[24_000..]) - loudness(&source[24_000..]);
        let gain = 10f64.powf(gain / 20.0);
        assert!((gain - f64::from(TRUE_PEAK) / 0.5).abs() < 0.15, "{gain}");
        let silent = read(&wav(&temp, RATE, 1, &[0; 4800]), true).unwrap();
        assert_eq!(silent, vec![0; 4800]);
    }

    #[test]
    fn the_limiter_turns_down_before_a_peak_and_only_there() {
        let mut samples = vec![0.5f32; 48_000];
        samples[24_000] = 2.0;
        let peaks = samples.clone();
        limit(&mut samples, &peaks, 0.8, 240, 2400);
        assert!((samples[24_000] - 0.8).abs() < 1e-3);
        assert!(samples
            .windows(2)
            .take(23_999)
            .all(|w| (w[0] - w[1]).abs() < 0.01));
        assert!((samples[23_000] - 0.5).abs() < 1e-6);
        assert!((samples[47_000] - 0.5).abs() < 1e-3);
    }
}
