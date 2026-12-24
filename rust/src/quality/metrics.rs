//! What can be measured in a recording without knowing what it says: length,
//! loudness, pitch, long pauses, clipping and an abrupt end.

use super::{rounded, Finding};
use realfft::{num_complex::Complex, RealFftPlanner};
use sha2::{Digest, Sha256};
use std::f64::consts::TAU;

/// Sample rate of the recordings measured here.
pub const RATE: u32 = 24_000;
/// Samples between two frames, 10 ms.
const HOP: usize = 240;
/// Samples of a frame its level is measured over.
const LEVEL_FRAME: usize = 960;
const SPECTRUM_FRAME: usize = 1024;
const PITCH_FRAME: usize = 2048;
/// Range of pitch, in Hz.
const PITCH: (f64, f64) = (70.0, 680.0);

#[derive(Debug, Clone, Default)]
pub struct Measures {
    pub seconds: f64,
    /// Level of the whole recording, in dBFS.
    pub db: f64,
    /// Median pitch in Hz; zero without a voice.
    pub f0: f64,
    /// Semitones between the lowest and highest tenth of the pitch.
    pub span: f64,
    pub issues: Vec<String>,
    pub findings: Vec<Finding>,
    pub fingerprint: String,
}

/// The value below which `percent` of `values` lie, between the two closest.
/// Zero without values.
pub fn percentile(values: &[f64], percent: f64) -> f64 {
    if values.is_empty() {
        return 0.0;
    }
    let mut sorted = values.to_vec();
    sorted.sort_by(f64::total_cmp);
    let place = percent / 100.0 * (sorted.len() - 1) as f64;
    let below = place.floor() as usize;
    let above = (below + 1).min(sorted.len() - 1);
    sorted[below] + (sorted[above] - sorted[below]) * (place - below as f64)
}

pub fn median(values: &[f64]) -> f64 {
    percentile(values, 50.0)
}

/// The mean of the squares.
pub fn power(samples: &[f32]) -> f64 {
    let sum: f64 = samples.iter().map(|&s| f64::from(s).powi(2)).sum();
    sum / samples.len().max(1) as f64
}

/// The runs of true, as start and end.
pub fn runs(flags: impl IntoIterator<Item = bool>) -> Vec<(usize, usize)> {
    let mut list = Vec::new();
    let mut start = None;
    for (i, flag) in flags.into_iter().chain([false]).enumerate() {
        match (flag, start) {
            (true, None) => start = Some(i),
            (false, Some(from)) => {
                list.push((from, i));
                start = None;
            }
            _ => {}
        }
    }
    list
}

/// The median of `size` values around each one, mirrored at the ends.
fn smoothed(values: &[f64], size: usize) -> Vec<f64> {
    let count = values.len() as isize;
    let mirrored = |i: isize| {
        let i = i.rem_euclid(2 * count);
        values[if i < count { i } else { 2 * count - 1 - i } as usize]
    };
    let half = (size / 2) as isize;
    (0..count)
        .map(|i| median(&(i - half..=i + half).map(mirrored).collect::<Vec<_>>()))
        .collect()
}

pub fn measure(samples: &[f32]) -> Measures {
    let seconds = samples.len() as f64 / f64::from(RATE);
    let mut issues = Vec::new();
    let mut findings = Vec::new();
    let mut mark = |kind: &str, summary: String, start: f64, end: f64| {
        issues.push(summary);
        findings.push(Finding::at(kind, start, end.min(seconds)));
    };

    let db = levels(samples);
    let loudest = db.iter().copied().fold(f64::MIN, f64::max);
    let active: Vec<bool> = db
        .iter()
        .map(|&level| level > (loudest - 35.0).max(-52.0))
        .collect();
    for (start, end) in runs(active.iter().map(|active| !active)) {
        if end - start >= 100 {
            let (start, end) = (start as f64 / 100.0, end as f64 / 100.0);
            let summary = format!("silence {start:.2}–{end:.2}s");
            mark("silence", summary, start, end);
        }
    }
    if let Some(start) = clipping(samples) {
        mark("clip", format!("clip {start:.2}s"), start, start + 0.1);
    }
    if power(&samples[samples.len().saturating_sub(HOP)..]) > 0.0025 {
        let start = (seconds - 0.01).max(0.0);
        mark("tail", format!("tail {seconds:.2}s"), start, seconds);
    }

    let mut signs = Vec::new();
    let short = samples.len() < RATE as usize / 10;
    if !short {
        timbre(samples, &db, &active, loudest, &mut signs);
    }
    if short || !active.contains(&true) {
        signs.push("short/silent");
    }
    let (mut f0, mut span) = (0.0, 0.0);
    let mut semitones: Vec<f64> = pitches(samples)
        .into_iter()
        .zip(&active)
        .filter(|(pitch, &active)| active && *pitch > 74.0 && *pitch < 665.0)
        .map(|(pitch, _)| 12.0 * pitch.log2())
        .collect();
    if semitones.len() > 6 {
        // Suppress isolated octave jumps, not sustained changes of register.
        let around = smoothed(&semitones, 9);
        for (value, around) in semitones.iter_mut().zip(around) {
            let jump = *value - around;
            if (jump.abs() - 12.0).abs() < 1.5 {
                *value -= jump.signum() * 12.0;
            }
        }
        f0 = (median(&semitones) / 12.0).exp2();
        span = percentile(&semitones, 90.0) - percentile(&semitones, 10.0);
    } else if samples.len() > RATE as usize / 2 && !signs.contains(&"breath?") {
        signs.push("breath?");
    }
    if db.len() > 60 {
        let decay: Vec<f64> = db.windows(11).map(|w| w[0] - w[10]).collect();
        if percentile(&decay, 95.0) < 6.0 && loudest > -28.0 {
            signs.push("reverb?");
        }
    }
    issues.extend(signs.into_iter().map(str::to_owned));
    let bytes: Vec<u8> = samples.iter().flat_map(|s| s.to_le_bytes()).collect();
    Measures {
        seconds,
        db: 10.0 * power(samples).max(1e-12).log10(),
        f0: rounded(f0, 2),
        span: rounded(span, 2),
        issues,
        findings,
        fingerprint: crate::models::download::hex(&Sha256::digest(bytes)),
    }
}

/// The tenth of a second with the most samples at full scale: the densest
/// cluster, not a lone earlier peak.
fn clipping(samples: &[f32]) -> Option<f64> {
    let tenth = RATE as usize / 10;
    let counts: Vec<usize> = samples
        .chunks(tenth)
        .map(|part| part.iter().filter(|sample| sample.abs() >= 0.999).count())
        .collect();
    let most = counts.iter().copied().max()?;
    let first = counts.iter().position(|&count| count == most)?;
    (counts.iter().sum::<usize>() > 2).then_some(first as f64 / 10.0)
}

/// The level of each frame, in dBFS.
fn levels(samples: &[f32]) -> Vec<f64> {
    let mut energy = vec![0.0; samples.len() + 1];
    for (i, &sample) in samples.iter().enumerate() {
        energy[i + 1] = energy[i] + f64::from(sample).powi(2);
    }
    (0..=samples.len() / HOP)
        .map(|frame| {
            let middle = frame * HOP;
            let start = middle.saturating_sub(LEVEL_FRAME / 2);
            let end = (middle + LEVEL_FRAME / 2).min(samples.len());
            let power = (energy[end] - energy[start]).max(0.0) / LEVEL_FRAME as f64;
            20.0 * power.sqrt().max(1e-6).log10()
        })
        .collect()
}

/// The samples around the middle of `frame`, with silence beyond the ends.
fn window(samples: &[f32], frame: usize, output: &mut [f64]) {
    let start = (frame * HOP) as isize - (output.len() / 2) as isize;
    for (i, value) in output.iter_mut().enumerate() {
        *value = usize::try_from(start + i as isize)
            .ok()
            .and_then(|i| samples.get(i))
            .map_or(0.0, |&sample| f64::from(sample));
    }
}

/// Signs of noise, whispering and music in the spectrum.
fn timbre(
    samples: &[f32],
    db: &[f64],
    active: &[bool],
    loudest: f64,
    signs: &mut Vec<&'static str>,
) {
    const BAND: std::ops::Range<usize> = 4..340;
    /// Lines of the band that tones of accompaniment lie in.
    const TONES: usize = 86;
    let fft = RealFftPlanner::<f64>::new().plan_fft_forward(SPECTRUM_FRAME);
    let mut input = fft.make_input_vec();
    let mut output = fft.make_output_vec();
    let hann: Vec<f64> = (0..SPECTRUM_FRAME)
        .map(|i| 0.5 - 0.5 * (TAU * i as f64 / SPECTRUM_FRAME as f64).cos())
        .collect();
    let quiet = percentile(db, 20.0);
    let mut flat = Vec::with_capacity(db.len());
    let mut tones = vec![Vec::new(); TONES];
    for (frame, &level) in db.iter().enumerate() {
        window(samples, frame, &mut input);
        input.iter_mut().zip(&hann).for_each(|(s, w)| *s *= w);
        fft.process(&mut input, &mut output).expect("FFT sizes");
        let band = &output[BAND];
        let (mut sum, mut logarithms) = (0.0, 0.0);
        for line in band {
            let power = line.norm_sqr().max(1e-10);
            sum += power;
            logarithms += power.ln();
        }
        let count = band.len() as f64;
        flat.push((logarithms / count).exp() / (sum / count));
        if level <= quiet {
            for (tone, line) in tones.iter_mut().zip(band) {
                tone.push(line.norm());
            }
        }
    }
    let flatness = |wanted: &dyn Fn(usize) -> bool| {
        let frames = (0..flat.len()).filter(|&i| wanted(i));
        median(&frames.map(|i| flat[i]).collect::<Vec<_>>())
    };
    // A close-miked or fast speaker may have very little silence. Require
    // spectral evidence before labelling a high energy floor as noise.
    let noisy = flat.iter().filter(|&&f| f > 0.08).count() as f64 / flat.len() as f64;
    if percentile(db, 10.0) > -42.0 && flatness(&|i| db[i] <= quiet) > 0.08 && noisy > 0.25 {
        signs.push("noise?");
    }
    if flatness(&|i| active[i]) > 0.14 && loudest < -22.0 {
        signs.push("breath?");
    }
    // Sustained, separated tonal peaks through the quiet portions can
    // indicate accompaniment. Flag for listening, never auto-remove it.
    if samples.len() >= RATE as usize * 2 && quiet > -52.0 {
        let floor: Vec<f64> = tones.iter().map(|tone| percentile(tone, 25.0)).collect();
        if peaks(&floor, 4, (5.0 * median(&floor)).max(0.02)) >= 4 {
            signs.push("music / tonal bed?");
        }
    }
}

/// How many peaks of `values` are at least `distance` apart, the higher ones
/// first, and rise by `prominence` over what surrounds them.
fn peaks(values: &[f64], distance: usize, prominence: f64) -> usize {
    let mut found = Vec::new();
    let mut i = 1;
    while i + 1 < values.len() {
        if values[i - 1] < values[i] {
            let mut end = i + 1;
            while end + 1 < values.len() && values[end] == values[i] {
                end += 1;
            }
            if values[end] < values[i] {
                found.push((i + end - 1) / 2);
                i = end;
            }
        }
        i += 1;
    }
    let mut order: Vec<usize> = (0..found.len()).collect();
    order.sort_by(|&a, &b| {
        let by_height = values[found[b]].total_cmp(&values[found[a]]);
        by_height.then(b.cmp(&a))
    });
    let mut kept = vec![true; found.len()];
    for at in order {
        if kept[at] {
            for other in 0..found.len() {
                if other != at && found[other].abs_diff(found[at]) < distance {
                    kept[other] = false;
                }
            }
        }
    }
    let rises = |peak: usize| {
        let height = values[peak];
        let lowest = |side: &mut dyn Iterator<Item = &f64>| {
            side.take_while(|&&value| value <= height)
                .copied()
                .fold(height, f64::min)
        };
        let left = lowest(&mut values[..peak].iter().rev());
        let right = lowest(&mut values[peak..].iter());
        height - left.max(right) >= prominence
    };
    found
        .iter()
        .zip(kept)
        .filter(|(&peak, kept)| *kept && rises(peak))
        .count()
}

/// The pitch of each frame in Hz, by the YIN method. Frames without a voice
/// get some value too.
fn pitches(samples: &[f32]) -> Vec<f64> {
    let rate = f64::from(RATE);
    let shortest = (rate / PITCH.1).floor() as usize;
    let longest = (rate / PITCH.0).ceil() as usize;
    let mut planner = RealFftPlanner::<f64>::new();
    let size = (PITCH_FRAME + longest).next_power_of_two();
    let forward = planner.plan_fft_forward(size);
    let inverse = planner.plan_fft_inverse(size);
    let mut frame = forward.make_input_vec();
    let mut spectrum = forward.make_output_vec();
    let mut common = inverse.make_output_vec();
    let mut energy = vec![0.0; longest];
    (0..=samples.len() / HOP)
        .map(|index| {
            window(samples, index, &mut frame[..PITCH_FRAME]);
            frame[PITCH_FRAME..].fill(0.0);
            // The transform uses its input as working space.
            let mut sum = 0.0;
            for (total, sample) in energy.iter_mut().zip(&frame) {
                sum += sample * sample;
                *total = sum;
            }
            forward
                .process(&mut frame, &mut spectrum)
                .expect("FFT sizes");
            for line in &mut spectrum {
                *line = Complex::new(line.norm_sqr() / size as f64, 0.0);
            }
            inverse
                .process(&mut spectrum, &mut common)
                .expect("FFT sizes");
            // How much the frame differs from itself a period later, relative
            // to the mean over the shorter periods.
            let mut sum = 0.0;
            let mut difference = Vec::with_capacity(longest - shortest + 1);
            for period in 1..=longest {
                let value = 2.0 * (common[0] - common[period]) - energy[period - 1];
                sum += value;
                if period >= shortest {
                    let mean = sum / period as f64;
                    difference.push(value / (mean + f64::from(f32::MIN_POSITIVE)));
                }
            }
            rate / (shortest as f64 + trough(&difference))
        })
        .collect()
}

/// The place of the first trough that is deep enough, or else of the lowest
/// value, refined between its neighbours.
fn trough(values: &[f64]) -> f64 {
    let last = values.len() - 1;
    let is_trough = |i: usize| {
        if i == 0 {
            values[0] < values[1]
        } else {
            values[i] < values[i - 1] && (i == last || values[i] <= values[i + 1])
        }
    };
    let lowest = || (0..=last).fold(0, |best, i| if values[i] < values[best] { i } else { best });
    let at = (0..=last)
        .find(|&i| values[i] < 0.1 && is_trough(i))
        .unwrap_or_else(lowest);
    if at == 0 || at == last {
        return at as f64;
    }
    let bend = values[at + 1] + values[at - 1] - 2.0 * values[at];
    let slope = 0.5 * (values[at + 1] - values[at - 1]);
    let shift = if slope.abs() < bend.abs() {
        -slope / bend
    } else {
        0.0
    };
    at as f64 + shift
}

#[cfg(test)]
mod tests {
    use super::*;

    fn tone(pitch: f64, level: f32, seconds: f64) -> Vec<f32> {
        (0..(seconds * f64::from(RATE)) as usize)
            .map(|i| level * (TAU * pitch * i as f64 / f64::from(RATE)).sin() as f32)
            .collect()
    }

    #[test]
    fn defects_have_playable_positions() {
        let mut samples = tone(200.0, 0.04, 4.0);
        samples[24_000..60_000].fill(0.0);
        samples[72_000..72_040].fill(-1.0);
        samples[96_000 - 240..].fill(0.15);
        let measures = measure(&samples);
        for (kind, moment) in [("silence", 1.5), ("clip", 3.0), ("tail", 4.0)] {
            let finding = measures.findings.iter().find(|f| f.kind == kind).unwrap();
            assert!(finding.start.unwrap() <= moment, "{kind}");
            assert!(finding.end.unwrap() >= moment, "{kind}");
        }
        assert!(measures.issues.contains(&"clip 3.00s".to_owned()));
    }

    #[test]
    fn finds_pitch_and_level() {
        for pitch in [90.0, 180.0, 440.0] {
            let measures = measure(&tone(pitch, 0.5, 1.0));
            assert!((measures.f0 / pitch - 1.0).abs() < 0.01, "{}", measures.f0);
            assert!((measures.db + 9.03).abs() < 0.01, "{}", measures.db);
            assert_eq!(measures.seconds, 1.0);
        }
    }

    #[test]
    fn silence_and_tiny_clips_are_no_failure() {
        for count in [0, 1, 239, 2399, 48_000] {
            let measures = measure(&vec![0.0; count]);
            assert!(measures.issues.contains(&"short/silent".to_owned()));
            assert_eq!(measures.f0, 0.0);
            assert!((measures.db + 120.0).abs() < 1e-9);
        }
    }

    #[test]
    fn statistics() {
        assert_eq!(percentile(&[4.0, 1.0, 3.0, 2.0], 50.0), 2.5);
        assert_eq!(percentile(&[1.0, 2.0], 25.0), 1.25);
        assert_eq!(runs([true, false, true, true]), [(0, 1), (2, 4)]);
        assert_eq!(smoothed(&[1.0, 9.0, 2.0], 3), [1.0, 2.0, 2.0]);
        let ridge = [0.0, 5.0, 0.0, 4.0, 0.0, 0.0, 0.0, 3.0, 3.0, 0.0, 1.0, 0.9];
        assert_eq!(peaks(&ridge, 1, 0.5), 3);
        assert_eq!(peaks(&ridge, 3, 0.5), 2);
        assert_eq!(peaks(&ridge, 1, 3.5), 2);
    }
}
