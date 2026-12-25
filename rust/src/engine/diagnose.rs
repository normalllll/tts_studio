//! Recognizes in an engine's own words why it cannot work. Engines report
//! failures as text, some of it only on their output, because the libraries
//! below them (GGML, CUDA) print there.

use crate::{
    api::problem::{Problem, ProblemCode},
    bases,
};

/// The known problem `text` reports, if any. `text` is an error answer or a
/// line of output.
pub fn diagnose(text: &str) -> Option<Problem> {
    let lower = text.to_lowercase();
    let problem = |code| Some(Problem::new(code, text));
    for (report, code) in [
        (
            "engine library missing: ",
            ProblemCode::EngineLibraryMissing,
        ),
        (
            "engine library from another build: ",
            ProblemCode::EngineLibraryMismatch,
        ),
        ("CUDA library missing: ", ProblemCode::CudaLibraryMissing),
        (
            "CUDA library from another build: ",
            ProblemCode::CudaLibraryMismatch,
        ),
    ] {
        if let Some((_, file)) = text.split_once(report) {
            let file = file.split_whitespace().next().unwrap_or_default();
            return Some(Problem::new(code, file));
        }
    }
    if lower.contains("no module named 'tts_studio_engine'") {
        return problem(ProblemCode::EngineSdkMissing);
    }
    if lower.contains("the nvidia driver is not installed") {
        return problem(ProblemCode::DriverMissing);
    }
    if lower.contains("the nvidia driver offers no usable gpu") {
        return problem(ProblemCode::GpuUnusable);
    }
    if lower.contains("the gpu is too old for this engine") {
        return problem(ProblemCode::GpuUnsupported);
    }
    if lower.contains("driver version is insufficient") {
        // CUDA says the same when there is no driver at all.
        return problem(if nvidia_driver_installed() {
            ProblemCode::DriverOutdated
        } else {
            ProblemCode::GpuUnavailable
        });
    }
    // Pinned host memory is optional; engines go on without it.
    if lower.contains("cuda") && lower.contains("out of memory") && !lower.contains("pinned") {
        return problem(ProblemCode::OutOfMemory);
    }
    if lower.contains("does not support bf16") {
        return problem(ProblemCode::PrecisionUnsupported);
    }
    if lower.contains("cuda backend requested but")
        || lower.contains("cannot read cuda device information")
    {
        return problem(ProblemCode::GpuUnavailable);
    }
    if lower.contains("cannot listen on the local engine port") {
        return problem(ProblemCode::PortInUse);
    }
    let owner = between(text, "was trained for ", ", but the base model is")
        .or_else(|| between(text, "belongs to ", ", but this engine requires"));
    if let Some(owner) = owner {
        let name = bases::find(owner).map_or(owner, |base| base.name);
        return Some(Problem::new(ProblemCode::BaseModelMismatch, name));
    }
    if lower.contains("lora does not match the model architecture") {
        return Some(Problem::new(ProblemCode::BaseModelMismatch, ""));
    }
    None
}

/// What the output of a run reported.
#[derive(Debug, Clone, Default)]
pub struct Printed {
    /// The last known problem.
    pub problem: Option<Problem>,
    /// Why an engine that picks its device works on the CPU although the
    /// computer has an NVIDIA GPU. No reason for a later failure.
    pub fallback: Option<Problem>,
}

impl Printed {
    /// Keeps the problem that a printed `line` reports. A missing GPU is what
    /// an outdated driver, printed before it, leads to.
    pub fn observe(&mut self, line: &str) {
        if let Some((_, reason)) = line.split_once("using the CPU: ") {
            self.fallback = Some(match diagnose(reason) {
                // Nobody chose that GPU.
                Some(problem) if problem.code != ProblemCode::GpuUnavailable => problem,
                _ => Problem::new(ProblemCode::GpuUnusable, reason),
            });
            return;
        }
        let Some(problem) = diagnose(line) else {
            return;
        };
        if !self
            .problem
            .as_ref()
            .is_some_and(|first| causes(first, &problem))
        {
            self.problem = Some(problem);
        }
    }

    /// What a run that became ready goes on without.
    pub fn while_ready(&self) -> Option<Problem> {
        self.fallback.clone().or_else(|| {
            self.problem
                .clone()
                .filter(|problem| problem.code == ProblemCode::DriverOutdated)
        })
    }
}

/// Combines what an engine answered with what it printed. The output alone
/// decides only when the process ended without an answer (`exited`) or ran
/// out of memory: a problem the engine coped with is no reason for a later,
/// unrelated failure.
pub fn conclude(answer: &str, printed: Option<Problem>, exited: bool) -> Option<Problem> {
    match (diagnose(answer), printed) {
        (Some(answer), Some(printed)) if causes(&printed, &answer) => Some(printed),
        (Some(answer), _) => Some(answer),
        (None, Some(printed)) if exited || printed.code == ProblemCode::OutOfMemory => {
            Some(printed)
        }
        (None, _) => None,
    }
}

fn causes(first: &Problem, then: &Problem) -> bool {
    first.code == ProblemCode::DriverOutdated && then.code == ProblemCode::GpuUnavailable
}

fn between<'a>(text: &'a str, start: &str, end: &str) -> Option<&'a str> {
    let rest = text.split_once(start)?.1;
    Some(rest.split_once(end)?.0)
}

#[cfg(windows)]
fn nvidia_driver_installed() -> bool {
    std::env::var_os("SystemRoot").is_none_or(|root| {
        std::path::Path::new(&root)
            .join("System32/nvcuda.dll")
            .exists()
    })
}
#[cfg(not(windows))]
fn nvidia_driver_installed() -> bool {
    true
}

#[cfg(test)]
mod tests {
    use super::*;

    fn code(text: &str) -> Option<ProblemCode> {
        diagnose(text).map(|problem| problem.code)
    }

    const OLD_DRIVER: &str = "ggml_cuda_init: failed to initialize CUDA: \
         CUDA driver version is insufficient for CUDA runtime version";
    const NO_DEVICE: &str = "CUDA backend requested but registry 'CUDA' has no device 0 \
         (available: CPU:0 \"AMD Ryzen 9\" [CPU])";
    const NO_MEMORY: &str = "ggml_backend_cuda_buffer_type_alloc_buffer: allocating 3912.45 MiB \
         on device 0: cudaMalloc failed: out of memory";

    /// The texts are the ones GGML, audio.cpp and the engines produce.
    #[test]
    fn recognizes_what_engines_report() {
        assert_eq!(code(NO_MEMORY), Some(ProblemCode::OutOfMemory));
        assert_eq!(
            code("CUDA error: out of memory"),
            Some(ProblemCode::OutOfMemory)
        );
        assert_eq!(code(NO_DEVICE), Some(ProblemCode::GpuUnavailable));
        assert_eq!(
            code("cannot read CUDA device information from the NVIDIA driver"),
            Some(ProblemCode::GpuUnavailable)
        );
        assert_eq!(
            code(
                "This GPU does not support BF16 or TF32 (an RTX 30 series GPU or newer is \
                 needed). Set the weight precision to FP32, FP16 or Q8_0"
            ),
            Some(ProblemCode::PrecisionUnsupported)
        );
        assert_eq!(
            code("ModuleNotFoundError: No module named 'tts_studio_engine'"),
            Some(ProblemCode::EngineSdkMissing)
        );
        assert_eq!(
            code("cannot listen on the local engine port"),
            Some(ProblemCode::PortInUse)
        );
        assert!(matches!(
            code(OLD_DRIVER),
            Some(ProblemCode::DriverOutdated | ProblemCode::GpuUnavailable)
        ));
    }

    #[test]
    fn names_the_base_model_an_asset_needs() {
        let problem = diagnose(
            "the engine rejected the request: asset \"A\" was trained for \
             qwen3-tts-12hz-0.6b-base, but the base model is qwen3-tts-12hz-1.7b-base",
        )
        .unwrap();
        assert_eq!(problem.code, ProblemCode::BaseModelMismatch);
        assert_eq!(problem.detail, "Qwen3-TTS 0.6B");
        assert_eq!(
            code(
                "the LoRA does not match the model architecture: A Small LoRA only fits a Small \
                 model and a Large one only a Large model. tensor shape mismatch"
            ),
            Some(ProblemCode::BaseModelMismatch)
        );
    }

    #[test]
    fn names_the_library_that_is_missing_or_from_another_build() {
        for (text, code, file) in [
            (
                "engine library missing: ggml.dll",
                ProblemCode::EngineLibraryMissing,
                "ggml.dll",
            ),
            (
                "engine library from another build: ggml-cpu.dll",
                ProblemCode::EngineLibraryMismatch,
                "ggml-cpu.dll",
            ),
            (
                "the model failed to load: CUDA library missing: cublas64_13.dll",
                ProblemCode::CudaLibraryMissing,
                "cublas64_13.dll",
            ),
            (
                "CUDA library from another build: ggml-cuda.dll",
                ProblemCode::CudaLibraryMismatch,
                "ggml-cuda.dll",
            ),
        ] {
            let problem = diagnose(text).unwrap();
            assert_eq!((problem.code, problem.detail.as_str()), (code, file));
        }
    }

    #[test]
    fn a_fallback_to_the_cpu_is_shown_but_explains_no_failure() {
        for (reason, code) in [
            (
                "CUDA library missing: ggml-cuda.dll",
                ProblemCode::CudaLibraryMissing,
            ),
            (
                "the NVIDIA driver is not installed",
                ProblemCode::DriverMissing,
            ),
            (
                "the NVIDIA driver offers no usable GPU",
                ProblemCode::GpuUnusable,
            ),
            (
                "the GPU is too old for this engine: NVIDIA GeForce GTX 1080",
                ProblemCode::GpuUnsupported,
            ),
            (
                "cannot read CUDA device information from the NVIDIA driver",
                ProblemCode::GpuUnusable,
            ),
            ("something new", ProblemCode::GpuUnusable),
        ] {
            let mut printed = Printed::default();
            printed.observe(&format!("using the CPU: {reason}"));
            assert_eq!(printed.while_ready().map(|p| p.code), Some(code));
            assert!(printed.problem.is_none());
        }
        let mut printed = Printed::default();
        printed.observe(NO_MEMORY);
        assert!(printed.while_ready().is_none());
    }

    #[test]
    fn leaves_other_failures_alone() {
        for text in [
            "text is empty",
            "failed to allocate Qwen3 talker prefill graph",
            "ggml_backend_cuda_host_malloc: failed to allocate 64 MiB of pinned memory: out of memory",
            "the process exited (code 1)",
        ] {
            assert_eq!(code(text), None, "{text}");
        }
    }

    #[test]
    fn the_output_explains_only_what_it_caused() {
        let old = || Some(Problem::new(ProblemCode::DriverOutdated, OLD_DRIVER));
        let full = || Some(Problem::new(ProblemCode::OutOfMemory, NO_MEMORY));
        let conclusion =
            |answer, printed, exited| conclude(answer, printed, exited).map(|p| p.code);
        // The chosen GPU is missing because of the driver.
        assert_eq!(
            conclusion(NO_DEVICE, old(), false),
            Some(ProblemCode::DriverOutdated)
        );
        assert_eq!(
            conclusion(
                "failed to allocate Qwen3 talker prefill graph",
                full(),
                false
            ),
            Some(ProblemCode::OutOfMemory)
        );
        assert_eq!(
            conclusion("the process exited (code 3)", full(), true),
            Some(ProblemCode::OutOfMemory)
        );
        let mut printed = Printed {
            problem: old(),
            ..Default::default()
        };
        printed.observe(NO_DEVICE);
        assert_eq!(
            printed.problem.map(|p| p.code),
            Some(ProblemCode::DriverOutdated)
        );
        // The engine went on without the GPU; this is another failure.
        assert_eq!(conclusion("text is empty", old(), false), None);
    }
}
