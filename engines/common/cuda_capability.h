#pragma once

#include "engine/framework/io/dynamic_library.h"

#include <stdexcept>

namespace studio {

// Compute capability of a CUDA device as major * 10 + minor, read from the driver so that
// precision choices the GPU cannot run are rejected before any model is loaded.
inline int cuda_compute_capability(int ordinal) {
    const auto driver = engine::io::open_dynamic_library({"nvcuda.dll", "libcuda.so.1", "libcuda.so"});
    const auto symbol = [driver](const char *name) { return engine::io::dynamic_library_symbol(driver, name); };
    const auto init = reinterpret_cast<int (*)(unsigned)>(symbol("cuInit"));
    const auto get = reinterpret_cast<int (*)(int *, int)>(symbol("cuDeviceGet"));
    const auto attribute = reinterpret_cast<int (*)(int *, int, int)>(symbol("cuDeviceGetAttribute"));
    constexpr int major_attribute = 75;
    constexpr int minor_attribute = 76;
    int device = 0;
    int major = 0;
    int minor = 0;
    if (!init || !get || !attribute || init(0) != 0 || get(&device, ordinal) != 0 ||
        attribute(&major, major_attribute, device) != 0 || attribute(&minor, minor_attribute, device) != 0) {
        throw std::runtime_error("cannot read CUDA device information from the NVIDIA driver");
    }
    return major * 10 + minor;
}

}  // namespace studio
