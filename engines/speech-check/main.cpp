#include "libraries.h"

#include "engine/framework/audio/wav_reader.h"
#include "engine/framework/io/json.h"
#include "engine/framework/runtime/errors.h"
#include "engine/framework/runtime/session.h"
#include "engine/models/qwen3_asr/languages.h"
#include "engine/models/qwen3_asr/loader.h"
#include "engine/models/qwen3_forced_aligner/loader.h"

#include <ggml.h>

#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#include <windows.h>
#include <fcntl.h>
#include <io.h>

#include <algorithm>
#include <atomic>
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <filesystem>
#include <initializer_list>
#include <iostream>
#include <memory>
#include <stdexcept>
#include <thread>
#include <unordered_set>
#include <utility>

// Recognizes recordings and aligns their text with them. One process handles one request and ends;
// docs/speech-check.md describes the request file and the events on stdout.
namespace {

using namespace studio;
namespace json = engine::io::json;
namespace fs = std::filesystem;
namespace runtime = engine::runtime;
using Json = json::Value;

struct Failure : std::runtime_error {
    const char *code;
    Failure(const char *code, const std::string &message) : std::runtime_error(message), code(code) {}
};

struct Item {
    std::string id;
    fs::path path;
    std::string text;
    std::string language;
    // From the recognition.
    std::string heard;
    std::string heard_language;
    bool recognized = false;
    bool usable = true;
};

struct Request {
    fs::path asr_model;
    fs::path align_model;
    std::string device;
    int threads = 8;
    std::vector<Item> items;
};

FILE *events = stderr;

struct Field {
    const char *key;
    std::string value;
};
using Fields = std::vector<Field>;

std::string json_text(const std::string &text) { return json::stringify_string(text); }

std::string object(const Fields &fields) {
    std::string text = "{";
    for (const auto &[key, value] : fields) {
        if (text.size() > 1) text += ',';
        text += '"' + std::string(key) + "\":" + value;
    }
    return text + '}';
}

void emit(const char *event, const Fields &fields = {}) {
    Fields all = {{"event", json_text(event)}};
    all.insert(all.end(), fields.begin(), fields.end());
    const auto line = object(all) + '\n';
    std::fwrite(line.data(), 1, line.size(), events);
    std::fflush(events);
}

// Only events go to stdout: whatever a library prints there goes to stderr instead.
void reserve_stdout() {
    const int copy = _dup(1);
    if (copy < 0 || _dup2(2, 1) != 0) return;
    _setmode(copy, _O_BINARY);
    if (FILE *file = _fdopen(copy, "wb")) events = file;
}

// Ends the process with the one that started it, also while a model is computing.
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
        TerminateProcess(GetCurrentProcess(), 1);
    }).detach();
}

// ggml may report a failed allocation only in its log; the error that follows says something else.
std::atomic<bool> out_of_memory = false;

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
    emit("error", {{"code", json_text(memory ? "out_of_memory" : "internal")}, {"message", json_text(message)}});
    std::_Exit(1);
}

// `otherwise` is the code of a failure that says nothing more specific.
const char *code_of(const std::exception &error, const char *otherwise) {
    if (const auto *failure = dynamic_cast<const Failure *>(&error)) return failure->code;
    if (out_of_memory || names_memory(error.what()) || dynamic_cast<const std::bad_alloc *>(&error) ||
        dynamic_cast<const runtime::CapacityError *>(&error)) {
        return "out_of_memory";
    }
    return otherwise;
}

const char *code_of(LibraryError::Kind kind) {
    switch (kind) {
        case LibraryError::Kind::missing: return "library_missing";
        case LibraryError::Kind::mismatch: return "library_mismatch";
        default: return "device_unavailable";
    }
}

Request read_request(const fs::path &path) {
    try {
        const auto root = json::parse_file(path);
        if (json::require_i64(root, "protocol") != 1) throw std::invalid_argument("protocol must be 1");
        Request request;
        request.asr_model = fs::u8path(json::require_string(root, "asr_model"));
        request.align_model = fs::u8path(json::require_string(root, "align_model"));
        request.device = json::optional_string(root, "device", "auto");
        const std::initializer_list<std::string> devices = {"auto", "cpu", "cuda:0", "cuda:1"};
        if (std::find(devices.begin(), devices.end(), request.device) == devices.end()) {
            throw std::invalid_argument("device must be auto, cpu, cuda:0 or cuda:1");
        }
        const auto threads = json::optional_i64(root, "threads", 8);
        if (threads < 1 || threads > 64) throw std::invalid_argument("threads must be 1-64");
        request.threads = static_cast<int>(threads);
        std::unordered_set<std::string> ids;
        for (const auto &value : root.require("items").as_array()) {
            Item item;
            item.id = json::require_string(value, "id");
            if (!ids.insert(item.id).second) throw std::invalid_argument("two items have the id " + item.id);
            item.path = fs::u8path(json::require_string(value, "path"));
            item.text = json::optional_string(value, "text", "");
            item.language = json::optional_string(value, "language", "");
            request.items.push_back(std::move(item));
        }
        return request;
    } catch (const std::exception &error) {
        throw Failure("bad_request", error.what());
    }
}

runtime::AudioBuffer read_audio(const fs::path &path) {
    try {
        auto wav = engine::audio::read_wav_f32(path);
        if (wav.samples.empty()) throw std::runtime_error("the recording is empty");
        return {wav.sample_rate, wav.channels, std::move(wav.samples)};
    } catch (const std::bad_alloc &) {
        throw;
    } catch (const std::exception &error) {
        throw Failure("audio_invalid", error.what());
    }
}

using Session = std::unique_ptr<runtime::IOfflineVoiceTaskSession>;

template <typename Load>
Session open_model(const char *stage, const Request &request, const Device &device, const fs::path &path,
    runtime::VoiceTaskKind task, Load load) {
    emit("stage", {{"stage", json_text(stage)}, {"total", std::to_string(request.items.size())}});
    out_of_memory = false;
    try {
        runtime::SessionOptions options;
        options.backend.type = device.type;
        options.backend.device = device.index;
        options.backend.threads = request.threads;
        auto session = load(path)->create_task_session({task, runtime::RunMode::Offline}, options);
        auto *offline = dynamic_cast<runtime::IOfflineVoiceTaskSession *>(session.get());
        if (!offline) throw std::runtime_error("the model cannot process whole recordings");
        session.release();
        return Session(offline);
    } catch (const std::exception &error) {
        throw Failure(code_of(error, "model_invalid"), path.filename().u8string() + ": " + error.what());
    }
}

runtime::TaskResult run(runtime::IOfflineVoiceTaskSession &session, const runtime::TaskRequest &request) {
    session.prepare(runtime::build_preparation_request(request));
    return session.run(request);
}

// Both models have positions for 1500 audio tokens and make 13 of them per second.
constexpr double maximum_seconds = 1500.0 / 13.0;

void report(const Item &item, const char *stage, const std::exception &error) {
    emit("item_error", {{"id", json_text(item.id)}, {"stage", json_text(stage)},
        {"code", json_text(code_of(error, "internal"))}, {"message", json_text(error.what())}});
}

// The code of a language the models know by its English name, such as "zh" for "Chinese".
std::string language_code(const std::string &name) {
    const auto &languages = engine::models::qwen3_asr::prompt_languages;
    for (const auto &tag : languages.tags()) {
        if (languages.resolve(tag) == name) return tag;
    }
    return name;
}

void recognize(const Request &request, const Device &device, std::vector<Item> &items) {
    // Generation ends with the speech; the limit only stops a model that repeats itself. No language is
    // spoken at ten tokens per second.
    constexpr int tokens_per_second = 10;
    constexpr int minimum_tokens = 512;
    const auto session = open_model("recognize", request, device, request.asr_model, runtime::VoiceTaskKind::Asr,
        engine::models::qwen3_asr::load_qwen3_asr_model);
    for (auto &item : items) {
        out_of_memory = false;
        try {
            item.usable = false;
            runtime::TaskRequest task;
            task.audio_input = read_audio(item.path);
            const auto &audio = *task.audio_input;
            const auto seconds = static_cast<double>(audio.samples.size()) / audio.channels / audio.sample_rate;
            if (seconds > maximum_seconds) {
                throw Failure("audio_invalid", "the recording lasts " + std::to_string(std::lround(seconds)) +
                    " seconds, but the models take at most 115");
            }
            item.usable = true;
            task.options["audio_chunk_mode"] = "none";
            task.options["max_tokens"] =
                std::to_string(std::max(minimum_tokens, static_cast<int>(std::ceil(seconds * tokens_per_second))));
            const auto result = run(*session, task);
            if (result.text_output) {
                item.heard = result.text_output->text;
                item.heard_language = language_code(result.text_output->language);
            }
            item.recognized = true;
            emit("recognized", {{"id", json_text(item.id)}, {"text", json_text(item.heard)},
                {"language", json_text(item.heard_language)}});
        } catch (const std::exception &error) {
            report(item, "recognize", error);
        }
    }
}

void align(const Request &request, const Device &device, const std::vector<Item> &items) {
    const auto session = open_model("align", request, device, request.align_model,
        runtime::VoiceTaskKind::Alignment,
        engine::models::qwen3_forced_aligner::load_qwen3_forced_aligner_model);
    const auto &languages = engine::models::qwen3_asr::prompt_languages;
    for (const auto &item : items) {
        // Already reported by the recognition.
        if (!item.usable) continue;
        out_of_memory = false;
        try {
            runtime::TaskRequest task;
            task.audio_input = read_audio(item.path);
            // The language only decides how the text is split into words; a language without rules of its
            // own is split at spaces, like English.
            const auto code = languages.find(item.language) ? item.language : item.heard_language;
            const auto language = languages.find(code);
            const auto run_text = [&](const char *source, const std::string &text) {
                std::string words;
                if (!text.empty()) {
                    task.text_input = runtime::Transcript{text, std::string(language.value_or("English"))};
                    const auto result = run(*session, task);
                    const double rate = task.audio_input->sample_rate;
                    for (const auto &word : result.word_timestamps) {
                        if (!words.empty()) words += ',';
                        words += object({{"word", json_text(word.word)},
                            {"start", json::stringify_number(word.span.start_sample / rate)},
                            {"end", json::stringify_number(word.span.end_sample / rate)}});
                    }
                }
                emit("aligned", {{"id", json_text(item.id)}, {"source", json_text(source)}, {"words", '[' + words + ']'}});
            };
            run_text("text", item.text);
            if (item.recognized) run_text("heard", item.heard);
        } catch (const std::exception &error) {
            report(item, "align", error);
        }
    }
}

void check_speech(const fs::path &path) {
    const auto request = read_request(path);
    for (const auto &model : {request.asr_model, request.align_model}) {
        std::error_code error;
        if (!fs::is_regular_file(model, error)) throw Failure("model_missing", model.u8string());
    }
    load_libraries();
    ggml_log_set(observe_log, nullptr);
    ggml_set_abort_callback(observe_abort);
    const auto device = select_device(request.device);
    const auto name =
        device.type == engine::core::BackendType::Cuda ? "cuda:" + std::to_string(device.index) : std::string("cpu");
    Fields start = {{"protocol", "1"}, {"device", json_text(name)}};
    if (!device.fallback.empty()) {
        start.push_back({"fallback", object({{"code", json_text(code_of(device.fallback_kind))},
            {"message", json_text(device.fallback)}})});
    }
    emit("start", start);
    auto items = request.items;
    if (!items.empty()) {
        // One model at a time is in memory.
        recognize(request, device, items);
        align(request, device, items);
    }
    emit("done");
}

}  // namespace

int main(int argc, char **argv) {
    restrict_library_search();
    if (argc == 2 && std::string(argv[1]) == "--check-libraries") {
        try {
            std::cout << check_libraries() << std::endl;
            return 0;
        } catch (const std::exception &error) {
            std::cerr << error.what() << '\n';
            return 1;
        }
    }
    reserve_stdout();
    _set_abort_behavior(0, _WRITE_ABORT_MSG | _CALL_REPORTFAULT);
    end_with_parent();
    try {
        if (argc != 3 || std::string(argv[1]) != "--request") {
            throw Failure("bad_request", "usage: speech-check --request <file>");
        }
        check_speech(fs::u8path(argv[2]));
        return 0;
    } catch (const LibraryError &error) {
        emit("error", {{"code", json_text(code_of(error.kind))}, {"message", json_text(error.what())}});
    } catch (const std::exception &error) {
        emit("error", {{"code", json_text(code_of(error, "internal"))}, {"message", json_text(error.what())}});
    }
    return 1;
}
