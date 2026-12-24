#include "events.h"

#include "engine/framework/assets/sidecar_directory.h"
#include "engine/framework/io/json.h"

#include <ggml.h>

#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#include <windows.h>
#include <fcntl.h>
#include <io.h>

#include <algorithm>
#include <cstdio>
#include <cstdlib>
#include <initializer_list>
#include <new>
#include <thread>

namespace studio {
namespace {

FILE *events = stderr;

void reserve_stdout() {
    const int copy = _dup(1);
    if (copy < 0 || _dup2(2, 1) != 0) return;
    _setmode(copy, _O_BINARY);
    if (FILE *file = _fdopen(copy, "wb")) events = file;
}

void end_with_parent() {
    const char *text = std::getenv("TTS_STUDIO_PARENT_PID");
    const DWORD id = text ? std::strtoul(text, nullptr, 10) : 0;
    if (!id) return;
    const HANDLE parent = OpenProcess(SYNCHRONIZE, FALSE, id);
    if (!parent) {
        if (GetLastError() == ERROR_INVALID_PARAMETER) std::_Exit(1);
        return;
    }
    std::thread([parent] {
        WaitForSingleObject(parent, INFINITE);
        engine::assets::release_sidecar_directory();
        TerminateProcess(GetCurrentProcess(), 1);
    }).detach();
}

const char *memory_code = "internal";

bool names_memory(const std::string &text) {
    // Pinned host memory is optional; ggml goes on without it.
    if (text.find("pinned") != std::string::npos) return false;
    const auto &signs = {"out of memory", "failed to allocate", " != NULL"};
    return std::any_of(signs.begin(), signs.end(),
        [&](const char *sign) { return text.find(sign) != std::string::npos; });
}

void observe_log(ggml_log_level, const char *text, void *) {
    if (names_memory(text)) out_of_memory = true;
    std::fputs(text, stderr);
    std::fflush(stderr);
}

void observe_abort(const char *message) {
    std::fprintf(stderr, "%s\n", message);
    std::fflush(stderr);
    const bool memory = out_of_memory || names_memory(message);
    emit("error", {{"code", json_text(memory ? memory_code : "internal")}, {"message", json_text(message)}});
    std::_Exit(1);
}

}  // namespace

std::atomic<bool> out_of_memory = false;

std::string json_text(const std::string &text) { return engine::io::json::stringify_string(text); }

std::string json_object(const Fields &fields) {
    std::string text = "{";
    for (const auto &[key, value] : fields) {
        if (text.size() > 1) text += ',';
        text += '"' + std::string(key) + "\":" + value;
    }
    return text + '}';
}

void emit(const char *event, const Fields &fields) {
    Fields all = {{"event", json_text(event)}};
    all.insert(all.end(), fields.begin(), fields.end());
    const auto line = json_object(all) + '\n';
    std::fwrite(line.data(), 1, line.size(), events);
    std::fflush(events);
}

const char *code_of(LibraryError::Kind kind) {
    switch (kind) {
        case LibraryError::Kind::missing: return "library_missing";
        case LibraryError::Kind::mismatch: return "library_mismatch";
        default: return "device_unavailable";
    }
}

void start_events() {
    reserve_stdout();
    _set_abort_behavior(0, _WRITE_ABORT_MSG | _CALL_REPORTFAULT);
    end_with_parent();
}

void observe_ggml(const char *code) {
    memory_code = code;
    ggml_log_set(observe_log, nullptr);
    ggml_set_abort_callback(observe_abort);
}

bool memory_ran_out(const std::exception &error) {
    return out_of_memory || names_memory(error.what()) || dynamic_cast<const std::bad_alloc *>(&error);
}

}  // namespace studio
