#include "libraries.h"

#include "cuda_capability.h"

#include <ggml-backend.h>

#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#include <windows.h>
#include <cfgmgr32.h>

#include <algorithm>
#include <array>
#include <cstdint>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <iterator>
#include <optional>
#include <vector>

namespace studio {
namespace {

namespace fs = std::filesystem;
using Kind = LibraryError::Kind;

enum class Group { core, cuda };

struct Library {
    const wchar_t *name;
    Group group;
    std::uintmax_t size;
    const char *identity;
};

// In load order: a library follows the ones it imports.
const Library libraries[] = {
#include "library_list.inc"
};

// Shipped beside the programs and also installed by Windows software, so any version is accepted.
constexpr const wchar_t *runtime_libraries[] = {L"msvcp140.dll", L"vcruntime140.dll", L"vcruntime140_1.dll",
                                                L"vcomp140.dll"};

std::string utf8(const std::wstring &text) { return fs::path(text).u8string(); }

const fs::path &program_directory() {
    static const fs::path directory = [] {
        std::wstring path(32768, L'\0');
        path.resize(GetModuleFileNameW(nullptr, path.data(), static_cast<DWORD>(path.size())));
        return fs::path(path).parent_path();
    }();
    return directory;
}

// The PE header fields library_list.cmake records, or nothing for a file that is not a library.
std::optional<std::string> identity(const fs::path &path) {
    std::ifstream file(path, std::ios::binary);
    std::array<unsigned char, 16> bytes{};
    const auto read = [&](std::streamoff offset, std::streamsize count) {
        file.seekg(offset);
        return static_cast<bool>(file.read(reinterpret_cast<char *>(bytes.data()), count));
    };
    if (!read(60, 4)) return std::nullopt;
    const std::streamoff header = bytes[0] | bytes[1] << 8 | bytes[2] << 16 | static_cast<std::streamoff>(bytes[3]) << 24;
    std::string text;
    const auto append = [&](std::size_t count) {
        constexpr char digits[] = "0123456789abcdef";
        for (std::size_t index = 0; index < count; ++index) {
            text += digits[bytes[index] >> 4];
            text += digits[bytes[index] & 15];
        }
    };
    if (!read(header + 8, 4)) return std::nullopt;
    append(4);
    if (!read(header + 80, 12)) return std::nullopt;
    append(12);
    return text;
}

bool exists(const Library &library) {
    std::error_code error;
    return fs::is_regular_file(program_directory() / library.name, error);
}

void verify(Group group) {
    const std::string subject = group == Group::cuda ? "CUDA library" : "engine library";
    for (const auto &library : libraries) {
        if (library.group == group && !exists(library)) {
            throw LibraryError(Kind::missing, subject + " missing", utf8(library.name));
        }
    }
    for (const auto &library : libraries) {
        if (library.group != group) continue;
        const auto path = program_directory() / library.name;
        std::error_code error;
        if (fs::file_size(path, error) != library.size || identity(path) != library.identity) {
            throw LibraryError(Kind::mismatch, subject + " from another build", utf8(library.name));
        }
    }
}

// The CUDA libraries are the difference between the CPU and the CUDA package, so none of them being there
// is a CPU package and some of them being there is an incomplete CUDA package.
bool has_cuda_libraries() {
    return std::any_of(std::begin(libraries), std::end(libraries),
        [](const Library &library) { return library.group == Group::cuda && exists(library); });
}

// The handles stay open: programs and backends use the libraries until the process ends.
void load(const Library &library) {
    const auto path = program_directory() / library.name;
    if (LoadLibraryExW(path.c_str(), nullptr, LOAD_LIBRARY_SEARCH_DLL_LOAD_DIR | LOAD_LIBRARY_SEARCH_SYSTEM32)) return;
    const auto code = GetLastError();
    std::cerr << "cannot load " << path.u8string() << " (Windows error " << code << ")\n";
    throw LibraryError(Kind::mismatch,
        library.group == Group::cuda ? "CUDA library from another build" : "engine library from another build",
        utf8(library.name));
}

ggml_backend_reg_t load_backend(const wchar_t *name) {
    const auto reg = ggml_backend_load((program_directory() / name).u8string().c_str());
    if (!reg) throw LibraryError(Kind::mismatch, "engine library from another build", utf8(name));
    return reg;
}

// Asks Windows, because without a driver nothing else knows about the GPU.
bool has_nvidia_adapter() {
    constexpr auto display_adapters = L"{4d36e968-e325-11ce-bfc1-08002be10318}";
    constexpr ULONG filter = CM_GETIDLIST_FILTER_CLASS | CM_GETIDLIST_FILTER_PRESENT;
    ULONG length = 0;
    if (CM_Get_Device_ID_List_SizeW(&length, display_adapters, filter) != CR_SUCCESS || length == 0) return false;
    std::wstring ids(length, L'\0');
    if (CM_Get_Device_ID_ListW(display_adapters, ids.data(), length, filter) != CR_SUCCESS) return false;
    return ids.find(L"VEN_10DE") != std::wstring::npos;
}

void require_driver() {
    const auto driver = LoadLibraryExW(L"nvcuda.dll", nullptr, LOAD_LIBRARY_SEARCH_SYSTEM32);
    if (!driver) throw LibraryError(Kind::device, "the NVIDIA driver is not installed");
    using GetVersion = int (*)(int *);
    const auto get_version = reinterpret_cast<GetVersion>(GetProcAddress(driver, "cuDriverGetVersion"));
    int version = 0;
    if (!get_version || get_version(&version) != 0 || version < STUDIO_CUDA_MAJOR * 1000) {
        throw LibraryError(Kind::device, "the NVIDIA driver version is insufficient: it supports CUDA " +
            std::to_string(version / 1000) + "." + std::to_string(version % 1000 / 10) + ", but CUDA " +
            std::to_string(STUDIO_CUDA_MAJOR) + " is needed");
    }
}

// Loads the CUDA backend and returns the first GPU its kernels run on, or `chosen` if given.
int open_cuda(std::optional<int> chosen) {
    verify(Group::cuda);
    require_driver();
    for (const auto &library : libraries) {
        if (library.group == Group::cuda) load(library);
    }
    const auto reg = load_backend(L"ggml-cuda.dll");
    const int count = static_cast<int>(ggml_backend_reg_dev_count(reg));
    if (count == 0) throw LibraryError(Kind::device, "the NVIDIA driver offers no usable GPU");
    if (chosen && *chosen >= count) {
        throw LibraryError(Kind::device, "CUDA backend requested but there is no device " + std::to_string(*chosen) +
            " among " + std::to_string(count));
    }
    for (int index = chosen.value_or(0); index < (chosen ? *chosen + 1 : count); ++index) {
        if (cuda_compute_capability(index) >= STUDIO_MINIMUM_CAPABILITY) return index;
    }
    throw LibraryError(Kind::device, std::string("the GPU is too old for this engine: ") +
        ggml_backend_dev_description(ggml_backend_reg_dev_get(reg, chosen.value_or(0))));
}

}  // namespace

void restrict_library_search() {
    // A library that is missing is reported by the program, not by a dialog.
    SetErrorMode(GetErrorMode() | SEM_FAILCRITICALERRORS | SEM_NOOPENFILEERRORBOX);
    SetDefaultDllDirectories(LOAD_LIBRARY_SEARCH_APPLICATION_DIR | LOAD_LIBRARY_SEARCH_SYSTEM32);
}

std::string check_libraries() {
    verify(Group::core);
    if (!has_cuda_libraries()) return "cpu";
    verify(Group::cuda);
    return "cuda";
}

void load_libraries() {
    verify(Group::core);
    for (const auto *name : runtime_libraries) {
        if (!LoadLibraryExW(name, nullptr, LOAD_LIBRARY_SEARCH_APPLICATION_DIR | LOAD_LIBRARY_SEARCH_SYSTEM32)) {
            throw LibraryError(Kind::missing, "engine library missing", utf8(name));
        }
    }
    for (const auto &library : libraries) {
        if (library.group == Group::core) load(library);
    }
    load_backend(L"ggml-cpu.dll");
}

Device select_device(const std::string &device) {
    using engine::core::BackendType;
    if (device == "cpu") return {};
    if (device == "cuda:0" || device == "cuda:1") {
        if (!has_cuda_libraries()) {
            throw LibraryError(Kind::device, "CUDA backend requested but this package has no CUDA libraries");
        }
        if (!has_nvidia_adapter()) {
            throw LibraryError(Kind::device, "CUDA backend requested but there is no NVIDIA GPU");
        }
        return {BackendType::Cuda, open_cuda(device.back() - '0')};
    }
    if (device != "auto") throw std::invalid_argument("device must be auto, cpu, cuda:0 or cuda:1");
    if (!has_cuda_libraries()) return {};
    // Loading fails without a driver, which is normal on a machine without an NVIDIA GPU.
    if (!has_nvidia_adapter()) return {};
    try {
        return {BackendType::Cuda, open_cuda(std::nullopt)};
    } catch (const std::runtime_error &error) {
        std::cerr << "using the CPU: " << error.what() << std::endl;
        const auto *known = dynamic_cast<const LibraryError *>(&error);
        return {BackendType::Cpu, 0, error.what(), known ? known->kind : Kind::device};
    }
}

}  // namespace studio
