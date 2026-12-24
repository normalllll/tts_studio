//! Recordings the user brings, in whatever format a phone or a program wrote
//! them, decoded to the WAV files engines read.

use crate::{
    api::problem::{Problem, ProblemCode},
    files::file_name,
};
use anyhow::{bail, ensure, Context, Result};
use std::{
    fs::File,
    path::Path,
    sync::{LazyLock, OnceLock},
};
use symphonia::core::{
    codecs::{
        audio::{AudioDecoder, AudioDecoderOptions},
        registry::CodecRegistry,
    },
    errors::Error,
    formats::{probe::Hint, FormatOptions, FormatReader, TrackType},
    io::MediaSourceStream,
    meta::MetadataOptions,
};

/// File name extensions of the formats [`Decoder`] reads, for file pickers.
pub const EXTENSIONS: [&str; 10] = [
    "wav", "mp3", "m4a", "aac", "flac", "ogg", "opus", "mp4", "aif", "aiff",
];

/// Part of a recording, in seconds.
#[derive(Debug, Clone, Copy, Default, PartialEq)]
pub struct Range {
    pub start: f64,
    /// None reads to the end.
    pub end: Option<f64>,
}

impl Range {
    fn is_whole(self) -> bool {
        self == Self::default()
    }
}

fn codecs() -> &'static CodecRegistry {
    static CODECS: LazyLock<CodecRegistry> = LazyLock::new(|| {
        let mut codecs = CodecRegistry::new();
        symphonia::default::register_enabled_codecs(&mut codecs);
        // Voice messages of chat programs are Opus.
        codecs.register_audio_decoder::<symphonia_opus::OpusDecoder>();
        codecs
    });
    &CODECS
}

struct Decoder {
    reader: Box<dyn FormatReader>,
    decoder: Box<dyn AudioDecoder>,
    track: u32,
}

impl Decoder {
    fn open(path: &Path) -> Result<Self> {
        let file = File::open(path).with_context(|| format!("cannot open {}", path.display()))?;
        let extension = path
            .extension()
            .map(|extension| extension.to_string_lossy().to_lowercase())
            .unwrap_or_default();
        let unsupported = || Problem::new(ProblemCode::AudioUnsupported, file_name(path));
        // The content decides; a name like .wav over other content is common.
        let reader = symphonia::default::get_probe()
            .probe(
                &Hint::new(),
                MediaSourceStream::new(Box::new(file), Default::default()),
                FormatOptions::default(),
                MetadataOptions::default(),
            )
            .map_err(|_| {
                if EXTENSIONS.contains(&extension.as_str()) {
                    unreadable(path)
                } else {
                    unsupported()
                }
            })?;
        let (track, decoder) = {
            let track = reader
                .default_track(TrackType::Audio)
                .ok_or_else(unsupported)?;
            let params = track
                .codec_params
                .as_ref()
                .and_then(|params| params.audio())
                .ok_or_else(unsupported)?;
            let decoder = codecs()
                .make_audio_decoder(params, &AudioDecoderOptions::default())
                .map_err(|error| match error {
                    Error::Unsupported(_) => unsupported(),
                    _ => unreadable(path),
                })?;
            (track.id, decoder)
        };
        Ok(Self {
            reader,
            decoder,
            track,
        })
    }

    /// Hands every block of interleaved samples to `take`, with the sample
    /// rate and channel count, until it returns false.
    fn read(
        mut self,
        path: &Path,
        mut take: impl FnMut(&[f32], u32, usize) -> Result<bool>,
    ) -> Result<()> {
        let mut samples = Vec::new();
        let mut format = None;
        let (mut good, mut bad) = (0u64, 0u64);
        loop {
            let packet = match self.reader.next_packet() {
                Ok(Some(packet)) => packet,
                Ok(None) => break,
                // A file cut short: what came before it still plays.
                Err(Error::IoError(error)) if error.kind() == std::io::ErrorKind::UnexpectedEof => {
                    break
                }
                Err(_) => {
                    bad += 1;
                    break;
                }
            };
            if packet.track_id != self.track {
                continue;
            }
            let block = match self.decoder.decode(&packet) {
                Ok(block) => block,
                Err(Error::Unsupported(_)) => {
                    bail!(Problem::new(ProblemCode::AudioUnsupported, file_name(path)))
                }
                Err(_) => {
                    bad += 1;
                    continue;
                }
            };
            good += 1;
            if block.is_empty() {
                continue;
            }
            let current = (block.spec().rate(), block.num_planes());
            ensure!(
                current.0 > 0 && current.1 > 0 && *format.get_or_insert(current) == current,
                unreadable(path)
            );
            samples.clear();
            block.copy_to_vec_interleaved(&mut samples);
            if !take(&samples, current.0, current.1)? {
                return Ok(());
            }
        }
        // Players skip a damaged block here and there, too.
        ensure!(good > 0 && bad <= good / 10, unreadable(path));
        Ok(())
    }
}

/// Hands the sound of the recording to `take`, block by block: interleaved
/// samples, sample rate and channel count, until `take` returns false.
pub fn read(path: &Path, take: impl FnMut(&[f32], u32, usize) -> Result<bool>) -> Result<()> {
    Decoder::open(path)?.read(path, take)
}

fn unreadable(path: &Path) -> Problem {
    Problem::new(ProblemCode::AudioUnreadable, file_name(path))
}

/// Seconds of sound in the recording. Reads all of it, so a damaged file is
/// noticed here.
pub fn duration(path: &Path) -> Result<f64> {
    let mut frames = 0u64;
    let mut rate = 0;
    Decoder::open(path)?.read(path, |samples, current, channels| {
        frames += (samples.len() / channels) as u64;
        rate = current;
        Ok(true)
    })?;
    ensure!(frames > 0, unreadable(path));
    Ok(frames as f64 / f64::from(rate))
}

/// A WAV file every engine reads as it is.
pub fn is_plain_wav(path: &Path) -> bool {
    hound::WavReader::open(path).is_ok_and(|mut wav| {
        wav.duration() > 0
            && wav.spec().channels <= 2
            && match wav.spec().sample_format {
                // Reading on would notice missing data.
                hound::SampleFormat::Int => wav.samples::<i32>().all(|sample| sample.is_ok()),
                hound::SampleFormat::Float => wav.samples::<f32>().all(|sample| sample.is_ok()),
            }
    })
}

/// Writes `range` of the recording to `target` as WAV. A WAV file wanted
/// whole is copied; anything else becomes 16-bit samples at its own rate.
pub fn write_wav(path: &Path, range: Range, target: &Path) -> Result<()> {
    let start = range.start.max(0.0);
    ensure!(
        range.end.is_none_or(|end| end > start) && start.is_finite(),
        Problem::new(ProblemCode::InvalidAudioRange, "")
    );
    if range.is_whole() && is_plain_wav(path) {
        std::fs::copy(path, target)
            .with_context(|| format!("cannot write {}", target.display()))?;
        return Ok(());
    }
    let mut writer = OnceLock::new();
    let mut position = 0u64;
    let mut written = 0u64;
    Decoder::open(path)?.read(path, |samples, rate, channels| {
        // More than two channels are mixed down to one.
        let output = if channels > 2 { 1 } else { channels };
        if writer.get().is_none() {
            let spec = hound::WavSpec {
                channels: output as u16,
                sample_rate: rate,
                bits_per_sample: 16,
                sample_format: hound::SampleFormat::Int,
            };
            let file = hound::WavWriter::create(target, spec)
                .with_context(|| format!("cannot write {}", target.display()))?;
            let _ = writer.set(file);
        }
        let writer = writer.get_mut().expect("created above");
        let frame = |seconds: f64| (seconds * f64::from(rate)).round() as u64;
        let (first, last) = (frame(start), range.end.map_or(u64::MAX, frame));
        for samples in samples.chunks_exact(channels) {
            if (first..last).contains(&position) {
                let mut put = |sample: f32| {
                    writer.write_sample((sample.clamp(-1.0, 1.0) * 32767.0).round() as i16)
                };
                if output == channels {
                    samples.iter().try_for_each(|&sample| put(sample))?;
                } else {
                    put(samples.iter().sum::<f32>() / channels as f32)?;
                }
                written += 1;
            }
            position += 1;
        }
        Ok(position < last)
    })?;
    ensure!(
        written > 0,
        if position > 0 {
            Problem::new(ProblemCode::InvalidAudioRange, "")
        } else {
            unreadable(path)
        }
    );
    if let Some(writer) = writer.take() {
        writer.finalize()?;
    }
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::files::testing::Temp;
    use std::path::PathBuf;

    /// Half a second of a 440 Hz tone, encoded in every supported format.
    fn sample(name: &str) -> PathBuf {
        PathBuf::from(env!("CARGO_MANIFEST_DIR"))
            .join("tests/recordings")
            .join(name)
    }

    fn code<T: std::fmt::Debug>(result: Result<T>) -> ProblemCode {
        Problem::from_error(result.unwrap_err()).code
    }

    fn read(path: &Path) -> (hound::WavSpec, Vec<i16>) {
        let mut wav = hound::WavReader::open(path).unwrap();
        (wav.spec(), wav.samples().map(Result::unwrap).collect())
    }

    #[test]
    fn decodes_the_formats_phones_and_programs_write() {
        let temp = Temp::new();
        for name in [
            "tone.wav",
            "tone-alaw.wav",
            "tone.mp3",
            "tone.m4a",
            "tone-alac.m4a",
            "tone.aac",
            "tone.flac",
            "tone.ogg",
            "tone.opus",
        ] {
            let source = sample(name);
            let seconds = duration(&source).expect(name);
            assert!((0.45..0.62).contains(&seconds), "{name}: {seconds}");
            let target = temp.path("out.wav");
            write_wav(&source, Range::default(), &target).expect(name);
            let (spec, samples) = read(&target);
            assert_eq!(spec.channels, 1, "{name}");
            // The tone is there at its pitch: it crosses zero 880 times a second.
            let middle = &samples[samples.len() / 4..samples.len() * 3 / 4];
            let crossings = middle
                .windows(2)
                .filter(|pair| (pair[0] < 0) != (pair[1] < 0))
                .count() as f64;
            let expected = 880.0 * middle.len() as f64 / f64::from(spec.sample_rate);
            assert!(
                (crossings - expected).abs() < expected * 0.05,
                "{name}: {crossings} crossings, {expected} expected"
            );
        }
    }

    #[test]
    fn the_content_decides_not_the_file_name() {
        let temp = Temp::new();
        let named = temp.write("tone.wav", std::fs::read(sample("tone.m4a")).unwrap());
        assert!(duration(&named).is_ok());
        let target = temp.path("out.wav");
        write_wav(&named, Range::default(), &target).unwrap();
        assert!(hound::WavReader::open(&target).is_ok());
    }

    #[test]
    fn cuts_the_chosen_part() {
        let temp = Temp::new();
        let target = temp.path("cut.wav");
        for name in ["tone.wav", "tone.mp3"] {
            let range = Range {
                start: 0.1,
                end: Some(0.3),
            };
            write_wav(&sample(name), range, &target).unwrap();
            assert!((duration(&target).unwrap() - 0.2).abs() < 0.001, "{name}");
        }
        for (start, end) in [(0.3, Some(0.1)), (9.0, None)] {
            assert_eq!(
                code(write_wav(
                    &sample("tone.wav"),
                    Range { start, end },
                    &target
                )),
                ProblemCode::InvalidAudioRange
            );
        }
    }

    #[test]
    fn says_what_is_wrong_with_a_file() {
        let temp = Temp::new();
        let noise = vec![0x5a; 4096];
        assert_eq!(
            code(duration(&temp.write("a.wav", &noise))),
            ProblemCode::AudioUnreadable
        );
        assert_eq!(
            code(duration(&temp.write("a.docx", &noise))),
            ProblemCode::AudioUnsupported
        );
        let m4a = std::fs::read(sample("tone.m4a")).unwrap();
        assert_eq!(
            code(duration(&temp.write("cut.m4a", &m4a[..m4a.len() / 3]))),
            ProblemCode::AudioUnreadable
        );
        assert_eq!(
            code(duration(&temp.path("gone.mp3"))),
            ProblemCode::NotFound
        );
    }
}
