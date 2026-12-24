#pragma once

#include "libraries.h"

#include <atomic>
#include <stdexcept>
#include <string>
#include <vector>

// A one-shot command: the program handles one request file and ends, reporting JSON Lines on stdout.
namespace studio {

// A failure with the code it is reported with.
struct Failure : std::runtime_error {
    const char *code;
    Failure(const char *code, const std::string &message) : std::runtime_error(message), code(code) {}
};

struct Field {
    const char *key;
    // JSON.
    std::string value;
};
using Fields = std::vector<Field>;

std::string json_text(const std::string &text);
std::string json_object(const Fields &fields);
void emit(const char *event, const Fields &fields = {});

const char *code_of(LibraryError::Kind kind);

// Call first: only events go to stdout, so what a library prints there goes to stderr instead. The process
// also ends with the one named in TTS_STUDIO_PARENT_PID, even while a model is computing.
void start_events();

// Call after load_libraries. ggml may report a failed allocation only in its log, while the error that
// follows says something else, or it ends the process; then the error event has `memory_code`.
void observe_ggml(const char *memory_code);
extern std::atomic<bool> out_of_memory;
bool memory_ran_out(const std::exception &error);

}  // namespace studio
