#pragma once

#include <string_view>

namespace studio {

// Compute capability from which CUDA GPUs run BF16 and TF32 (Ampere, RTX 30 series).
inline constexpr int bf16_compute_capability = 80;

// The precision "auto" stands for: BF16, the native one, wherever it runs, else FP16. `capability`
// is the compute capability of the CUDA device, or 0 on the CPU, which runs BF16.
constexpr std::string_view resolve_weight_precision(std::string_view chosen, int capability) {
    if (chosen != "auto") return chosen;
    return capability == 0 || capability >= bf16_compute_capability ? "bf16" : "f16";
}

// Checked by every build: these GPUs are not at hand to try.
static_assert(resolve_weight_precision("auto", 120) == "bf16");  // RTX 50 series
static_assert(resolve_weight_precision("auto", 89) == "bf16");   // RTX 40 series
static_assert(resolve_weight_precision("auto", 86) == "bf16");   // RTX 30 series
static_assert(resolve_weight_precision("auto", 80) == "bf16");   // A100
static_assert(resolve_weight_precision("auto", 75) == "f16");    // RTX 20 and GTX 16 series
static_assert(resolve_weight_precision("auto", 61) == "f16");    // GTX 10 series
static_assert(resolve_weight_precision("auto", 0) == "bf16");    // CPU
// A choice is kept, also one the GPU cannot run; the engine then refuses to start.
static_assert(resolve_weight_precision("bf16", 75) == "bf16");
static_assert(resolve_weight_precision("f32", 120) == "f32");
static_assert(resolve_weight_precision("q8_0", 75) == "q8_0");

}  // namespace studio
