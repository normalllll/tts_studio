#pragma once

#include "engine/framework/core/backend.h"

#include <stdexcept>
#include <string>

// The programs in one folder share ggml, its CPU and CUDA backends, cuBLAS and soxr. ggml's own version
// number does not change with local modifications, so a program accepts only the files of its own build,
// loads them by full path from its own folder, and otherwise says which file is wrong.
namespace studio {

// Studio recognizes these messages (rust/src/engine/diagnose.rs) and explains them.
struct LibraryError : std::runtime_error {
    enum class Kind { missing, mismatch, device };
    Kind kind;
    // The file, or empty for a problem with the GPU or its driver.
    std::string file;
    LibraryError(Kind kind, const std::string &message, std::string file = {})
        : std::runtime_error(message + (file.empty() ? "" : ": " + file)), kind(kind), file(std::move(file)) {}
};

// Call first in main: DLLs are searched only beside the program and in the Windows system folder.
void restrict_library_search();

// For `--check-libraries`: verifies the files without loading them and names the package they make up,
// "cuda" or "cpu". Throws LibraryError.
std::string check_libraries();

// Loads everything but the CUDA libraries. Nothing of ggml may be called before. Throws LibraryError.
void load_libraries();

struct Device {
    engine::core::BackendType type = engine::core::BackendType::Cpu;
    int index = 0;
    // Why "auto" uses the CPU although the machine has an NVIDIA GPU; also printed on stderr.
    std::string fallback;
    LibraryError::Kind fallback_kind = LibraryError::Kind::device;
};

// Resolves "auto", "cpu", "cuda:0" or "cuda:1", loading the CUDA libraries unless the CPU is chosen.
// A chosen GPU that cannot be used is an error. "auto" is silent about a package without CUDA libraries
// and a machine without an NVIDIA GPU.
Device select_device(const std::string &device);

}  // namespace studio
