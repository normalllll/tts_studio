use serde::Serialize;
use std::fmt;

/// Why an operation failed, in a form the interface explains in its own
/// language. `Other` carries text from the system or a library.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize)]
#[serde(rename_all = "snake_case")]
pub enum ProblemCode {
    Other,
    Cancelled,
    NotFound,
    PermissionDenied,
    /// `needed` and `available` are set.
    DiskFull,
    // Model downloads.
    Network,
    SourceChanged,
    HashMismatch,
    ModelFileExists,
    ConverterMissing,
    ConversionFailed,
    // Model files chosen by the user.
    NotAModel,
    ForeignModel,
    IncompleteModel,
    WrongEngine,
    UnusableVariant,
    // Training results.
    MissingFile,
    MissingSpeakerEmbedding,
    DamagedFile,
    IncompleteCheckpoint,
    FullModel,
    BaseModelFolder,
    UnsupportedVersion,
    UnknownLora,
    NotTrainingResult,
    /// `detail` names the base model the files belong to.
    BaseMismatch,
    /// The files do not have the structure of the chosen base model.
    StructureMismatch,
    InvalidConfig,
    InvalidScale,
    // LoRA weights in a PyTorch file. `detail` is the file name.
    UnsafePytorchFile,
    /// A kind of file or tensor Studio does not read, named after the file name.
    UnsupportedPytorchFile,
    /// The state of a whole training, to continue it from.
    TrainingStateFile,
    NotALora,
    /// The engine program could not compute a speaker embedding.
    SpeakerFailed,
    // Checks of recordings.
    /// A check is in progress, and only one runs at a time.
    CheckRunning,
    // Running engines and the gateway. `detail` is the engine's own text
    // unless noted.
    /// `detail` is the missing file.
    ModelNotInstalled,
    OutOfMemory,
    DriverMissing,
    DriverOutdated,
    /// The chosen CUDA device does not exist or cannot be used.
    GpuUnavailable,
    /// There is an NVIDIA GPU, but its driver offers no usable one.
    GpuUnusable,
    /// The GPU is older than the engine supports.
    GpuUnsupported,
    /// The next four are about a file beside the engine's program; `detail`
    /// is its name.
    CudaLibraryMissing,
    /// The file belongs to another build or is damaged.
    CudaLibraryMismatch,
    EngineLibraryMissing,
    EngineLibraryMismatch,
    PrecisionUnsupported,
    /// `detail` names the base model the asset was trained on, when known.
    BaseModelMismatch,
    /// `detail` is the address.
    PortInUse,
    /// The engine's program is not there or cannot run. `detail` is its path.
    EngineMissing,
    /// The engine's process ended by itself.
    /// An engine written in Python lacks the SDK file. `detail` is the folder
    /// of the engine, where the file belongs.
    EngineSdkMissing,
    EngineExited,
    EngineTimeout,
    /// An external service does not answer. `detail` is its address.
    EngineUnreachable,
    // Recordings chosen by the user. `detail` is the file name.
    AudioUnsupported,
    AudioUnreadable,
    AudioTooShort,
    /// The chosen part of a recording holds no sound.
    InvalidAudioRange,
}

impl ProblemCode {
    /// The code programs see, or `None` when there is nothing to tell apart.
    pub(crate) fn id(self) -> Option<String> {
        if self == Self::Other {
            return None;
        }
        serde_json::to_value(self).ok()?.as_str().map(str::to_owned)
    }
}

#[derive(Debug, Clone)]
pub struct Problem {
    pub code: ProblemCode,
    /// The file, model, version or system message the problem is about.
    pub detail: String,
    pub needed: Option<u64>,
    pub available: Option<u64>,
}

impl Problem {
    pub(crate) fn new(code: ProblemCode, detail: impl Into<String>) -> Self {
        Self {
            code,
            detail: detail.into(),
            needed: None,
            available: None,
        }
    }

    pub(crate) fn disk_full(needed: u64, available: u64) -> Self {
        Self {
            needed: Some(needed),
            available: Some(available),
            ..Self::new(ProblemCode::DiskFull, "")
        }
    }

    /// The problem an error was raised with, if any.
    pub(crate) fn of(error: &anyhow::Error) -> Option<&Self> {
        error.chain().find_map(|cause| cause.downcast_ref())
    }

    /// The problem an error was raised with, or the closest code for a
    /// system error.
    pub(crate) fn from_error(error: anyhow::Error) -> Self {
        if let Some(problem) = Self::of(&error) {
            return problem.clone();
        }
        let code = error
            .chain()
            .find_map(|cause| cause.downcast_ref::<std::io::Error>())
            .map_or(ProblemCode::Other, |io| match io.kind() {
                std::io::ErrorKind::NotFound => ProblemCode::NotFound,
                std::io::ErrorKind::PermissionDenied => ProblemCode::PermissionDenied,
                std::io::ErrorKind::StorageFull | std::io::ErrorKind::QuotaExceeded => {
                    ProblemCode::DiskFull
                }
                _ => ProblemCode::Other,
            });
        let detail = match code {
            // Which file it was is all that helps; the code says the rest.
            ProblemCode::NotFound | ProblemCode::PermissionDenied => error
                .chain()
                .take_while(|cause| !cause.is::<std::io::Error>())
                .last()
                .map(|cause| cause.to_string())
                .and_then(|text| {
                    let path = text.strip_prefix("cannot ")?.split_once(' ')?.1;
                    Some(path.to_owned())
                }),
            _ => None,
        };
        Self::new(code, detail.unwrap_or_else(|| format!("{error:#}")))
    }
}

/// English text for logs, the command line and the gateway.
impl fmt::Display for Problem {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        let detail = &self.detail;
        match self.code {
            ProblemCode::Other => f.write_str(detail),
            ProblemCode::Cancelled => f.write_str("cancelled"),
            ProblemCode::NotFound => write!(f, "not found: {detail}"),
            ProblemCode::PermissionDenied => write!(f, "access denied: {detail}"),
            ProblemCode::DiskFull => match (self.needed, self.available) {
                (Some(needed), Some(available)) => write!(
                    f,
                    "not enough disk space: {needed} bytes needed, {available} available"
                ),
                _ => write!(f, "the disk is full: {detail}"),
            },
            ProblemCode::Network => write!(f, "no download source answered: {detail}"),
            ProblemCode::SourceChanged => {
                write!(f, "the download sources no longer offer {detail}")
            }
            ProblemCode::HashMismatch => {
                write!(f, "{detail} does not match its published checksum")
            }
            ProblemCode::ModelFileExists => write!(f, "{detail} already exists"),
            ProblemCode::ConverterMissing => write!(f, "the model converter is missing: {detail}"),
            ProblemCode::ConversionFailed => write!(f, "the model conversion failed: {detail}"),
            ProblemCode::NotAModel => write!(f, "{detail} is not a GGUF model"),
            ProblemCode::ForeignModel => {
                write!(f, "{detail} is a GGUF made for another program")
            }
            ProblemCode::IncompleteModel => write!(f, "{detail} is incomplete"),
            ProblemCode::WrongEngine => write!(f, "the model belongs to another engine: {detail}"),
            ProblemCode::UnusableVariant => {
                write!(f, "this variant of the model cannot be used: {detail}")
            }
            ProblemCode::MissingFile => write!(f, "missing file {detail}"),
            ProblemCode::MissingSpeakerEmbedding => {
                write!(f, "missing file {detail}, which holds the speaker's voice")
            }
            ProblemCode::DamagedFile => write!(f, "{detail} is damaged or incomplete"),
            ProblemCode::IncompleteCheckpoint => {
                write!(f, "the checkpoint was not completely written: {detail}")
            }
            ProblemCode::FullModel => f.write_str(
                "this is a fully fine-tuned model, not a LoRA; full models are not supported",
            ),
            ProblemCode::BaseModelFolder => {
                f.write_str("this is an original base model, not a training result")
            }
            ProblemCode::UnsupportedVersion => {
                write!(f, "trained on an unsupported model version: {detail}")
            }
            ProblemCode::UnknownLora => {
                f.write_str("the base model of this LoRA is not recognized")
            }
            ProblemCode::NotTrainingResult => write!(f, "{detail} is not a training result"),
            ProblemCode::BaseMismatch => write!(f, "the files were trained on {detail}"),
            ProblemCode::StructureMismatch => {
                write!(f, "the files do not have the structure of {detail}")
            }
            ProblemCode::InvalidConfig => write!(f, "invalid configuration: {detail}"),
            ProblemCode::InvalidScale => write!(f, "the LoRA scale must be in [0, {detail}]"),
            ProblemCode::UnsupportedPytorchFile => {
                write!(f, "Studio cannot read this kind of PyTorch file: {detail}")
            }
            ProblemCode::TrainingStateFile => write!(
                f,
                "{detail} holds the state of a whole training, not a LoRA on its own"
            ),
            ProblemCode::NotALora => write!(f, "{detail} holds no LoRA weights"),
            ProblemCode::UnsafePytorchFile => {
                write!(
                    f,
                    "{detail} holds more than weights; none of it was run. Get the file again \
                     from a source you trust, or ask its author for safetensors"
                )
            }
            ProblemCode::SpeakerFailed => {
                write!(f, "the speaker embedding could not be computed: {detail}")
            }
            ProblemCode::CheckRunning => f.write_str("a check of recordings is in progress"),
            ProblemCode::ModelNotInstalled => write!(
                f,
                "the model is not installed: {detail}; download it on Studio's Models page or \
                 choose an existing file there"
            ),
            ProblemCode::OutOfMemory => write!(
                f,
                "the GPU is out of memory; close other programs that use it or choose a smaller \
                 weight precision ({detail})"
            ),
            ProblemCode::DriverMissing => write!(
                f,
                "there is no driver for the NVIDIA GPU; install it and start the engine again \
                 ({detail})"
            ),
            ProblemCode::GpuUnusable => write!(
                f,
                "the NVIDIA GPU cannot be used; update its driver, restart the computer and \
                 start the engine again ({detail})"
            ),
            ProblemCode::GpuUnsupported => write!(
                f,
                "the engines need a GeForce GTX 16 or RTX 20 series GPU or newer ({detail})"
            ),
            ProblemCode::CudaLibraryMissing => write!(
                f,
                "the CUDA library {detail} is missing; extract the complete CUDA package again"
            ),
            ProblemCode::CudaLibraryMismatch => write!(
                f,
                "the CUDA library {detail} is damaged or from another version; extract the \
                 complete CUDA package again"
            ),
            ProblemCode::EngineLibraryMissing => write!(
                f,
                "the engine library {detail} is missing; extract the complete package again"
            ),
            ProblemCode::EngineLibraryMismatch => write!(
                f,
                "the engine library {detail} is damaged or from another version; extract the \
                 complete package again"
            ),
            ProblemCode::DriverOutdated => write!(
                f,
                "the NVIDIA driver is too old for this engine; update it and start the engine \
                 again ({detail})"
            ),
            ProblemCode::GpuUnavailable => write!(
                f,
                "the engine cannot use the chosen GPU; set the device to auto ({detail})"
            ),
            ProblemCode::PrecisionUnsupported => f.write_str(detail),
            ProblemCode::BaseModelMismatch => {
                f.write_str(
                    "the selected LoRA, condition vector or speaker embedding was trained on another \
                     base model than the loaded one",
                )?;
                if !detail.is_empty() {
                    write!(f, "; it needs {detail}")?;
                }
                Ok(())
            }
            ProblemCode::PortInUse => write!(
                f,
                "cannot listen on {detail}: the port is in use or reserved by another program"
            ),
            ProblemCode::EngineMissing => write!(
                f,
                "the engine's program is missing or cannot run: {detail}; extract the complete \
                 package again"
            ),
            ProblemCode::EngineSdkMissing => write!(
                f,
                "the engine needs the Python SDK; copy tts_studio_engine.py from sdk/python in \
                 TTS Studio Tools to {detail} and start the engine again"
            ),
            ProblemCode::EngineExited => write!(f, "the engine ended unexpectedly: {detail}"),
            ProblemCode::EngineTimeout => write!(f, "the engine did not get ready: {detail}"),
            ProblemCode::EngineUnreachable => {
                write!(f, "the external service does not answer: {detail}")
            }
            ProblemCode::AudioUnsupported => {
                write!(f, "the audio format of {detail} is not supported")
            }
            ProblemCode::AudioUnreadable => write!(f, "{detail} is damaged or holds no sound"),
            ProblemCode::AudioTooShort => write!(f, "{detail} is shorter than 0.1 seconds"),
            ProblemCode::InvalidAudioRange => {
                f.write_str("the start and end do not lie within the recording")
            }
        }
    }
}

impl std::error::Error for Problem {}

#[cfg(test)]
mod tests {
    use super::*;
    use anyhow::Context;

    #[test]
    fn a_missing_file_is_named_without_the_system_message() {
        let error = std::fs::read("no such file")
            .context("cannot open C:\\my models\\a.gguf")
            .context("while listing")
            .unwrap_err();
        let problem = Problem::from_error(error);
        assert_eq!(problem.code, ProblemCode::NotFound);
        assert_eq!(problem.detail, "C:\\my models\\a.gguf");
    }
}
