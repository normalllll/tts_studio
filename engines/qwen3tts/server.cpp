#include "synth.h"
#include "speaker.h"
#include "libraries.h"
#include "engine/framework/assets/sidecar_directory.h"
#include "httplib.h"

#include <algorithm>
#include <atomic>
#include <chrono>
#include <condition_variable>
#include <cstdlib>
#include <deque>
#include <fstream>
#include <future>
#include <iostream>
#include <mutex>
#include <stdexcept>
#include <thread>

namespace {

using namespace studio;
namespace json = engine::io::json;
namespace fs = std::filesystem;

struct HttpError : std::runtime_error {
    int status;
    const char *code;
    HttpError(int status, const char *code, const std::string &message)
        : std::runtime_error(message), status(status), code(code) {}
};

struct Job {
    explicit Job(Json value)
        : request(std::move(value)), id(json::require_string(request, "request_id")) {}
    Json request;
    std::string id;
    std::atomic<bool> cancelled = false;
    std::promise<Synthesis> result;
};

class Worker {
public:
    Worker(Json settings, fs::path parameters, fs::path trace)
        : thread_([this, settings = std::move(settings), parameters = std::move(parameters),
                   trace = std::move(trace)] { run(settings, parameters, trace); }) {}

    ~Worker() {
        stop();
        thread_.join();
    }

    Json health() {
        const std::lock_guard lock(mutex_);
        return Json::make_object({
            {"status", Json::make_string(error_.empty() ? engine_ ? "ready" : "loading" : "failed")},
            {"message", Json::make_string(error_.empty() ? engine_ ? "" : "Loading the Qwen3-TTS model" : error_)},
        });
    }

    Json describe() {
        std::shared_ptr<const Synthesizer> engine;
        {
            const std::lock_guard lock(mutex_);
            require_ready();
            engine = engine_;
        }
        return engine->describe();
    }

    Synthesis submit(Json request) {
        auto job = std::make_shared<Job>(std::move(request));
        if (job->id.empty() || job->id.size() > 128) {
            throw HttpError(400, "invalid_request", "invalid request_id");
        }
        auto future = job->result.get_future();
        {
            const std::lock_guard lock(mutex_);
            require_ready();
            const auto early = std::find_if(early_cancels_.begin(), early_cancels_.end(),
                [&](const auto &entry) { return entry.first == job->id; });
            if (early != early_cancels_.end()) {
                const bool recent = early->second > Clock::now();
                early_cancels_.erase(early);
                if (recent) throw HttpError(409, "cancelled", "cancelled");
            }
            if (active_) throw HttpError(409, "busy", "the engine is already synthesizing");
            active_ = job;
        }
        changed_.notify_one();
        return future.get();
    }

    bool cancel(const std::string &id) {
        const std::lock_guard lock(mutex_);
        if (active_ && active_->id == id) {
            active_->cancelled = true;
            return true;
        }
        if (!id.empty() && id.size() <= 128) {
            const auto now = Clock::now();
            while (!early_cancels_.empty() &&
                   (early_cancels_.front().second <= now || early_cancels_.size() >= 64)) {
                early_cancels_.pop_front();
            }
            early_cancels_.emplace_back(id, now + std::chrono::minutes(1));
        }
        return false;
    }

    void stop() {
        {
            const std::lock_guard lock(mutex_);
            stopping_ = true;
            if (active_) active_->cancelled = true;
        }
        changed_.notify_one();
    }

private:
    using Clock = std::chrono::steady_clock;

    void require_ready() const {
        if (stopping_ || !engine_) {
            throw HttpError(503, "unavailable", error_.empty() ? "engine is not ready" : error_);
        }
    }

    void run(const Json &settings, const fs::path &parameters, const fs::path &trace) {
        std::shared_ptr<Synthesizer> engine;
        try {
            load_libraries();
            engine = std::make_shared<Synthesizer>(settings, json::parse_file(parameters));
        } catch (const std::exception &error) {
            const std::lock_guard lock(mutex_);
            error_ = error.what();
            std::cerr << error_ << '\n';
            return;
        }
        {
            const std::lock_guard lock(mutex_);
            engine_ = engine;
        }
        while (true) {
            std::shared_ptr<Job> job;
            {
                std::unique_lock lock(mutex_);
                changed_.wait(lock, [&] { return stopping_ || active_; });
                if (!active_) break;
                job = active_;
            }
            try {
                const auto check = [&] {
                    if (job->cancelled) throw HttpError(409, "cancelled", "cancelled");
                };
                Json::Array codes;
                std::function<void(const std::vector<int32_t> &)> record_frame;
                if (!trace.empty()) {
                    record_frame = [&](const auto &frame) {
                        Json::Array tokens;
                        for (const auto code : frame) tokens.push_back(Json::make_number(code));
                        codes.push_back(Json::make_array(std::move(tokens)));
                    };
                }
                check();
                auto result = engine->synthesize(job->request, check, record_frame);
                if (record_frame) {
                    std::ofstream output(trace, std::ios::binary | std::ios::trunc);
                    output << json::stringify(Json::make_array(std::move(codes)));
                    if (!output) throw std::runtime_error("cannot save the codebook verification output");
                }
                const std::lock_guard lock(mutex_);
                check();
                active_.reset();
                job->result.set_value(std::move(result));
            } catch (...) {
                const std::lock_guard lock(mutex_);
                active_.reset();
                job->result.set_exception(std::current_exception());
            }
        }
        const std::lock_guard lock(mutex_);
        engine_.reset();
    }

    std::mutex mutex_;
    std::condition_variable changed_;
    std::shared_ptr<Synthesizer> engine_;
    std::shared_ptr<Job> active_;
    std::deque<std::pair<std::string, Clock::time_point>> early_cancels_;
    std::string error_;
    bool stopping_ = false;
    std::thread thread_;
};

std::string env(const char *name) {
#ifdef _WIN32
    char *value = nullptr;
    std::size_t length = 0;
    if (_dupenv_s(&value, &length, name) != 0 || value == nullptr) return {};
    const std::unique_ptr<char, decltype(&std::free)> owned(value, std::free);
    return std::string(value, length - 1);
#else
    const auto *value = std::getenv(name);
    return value == nullptr ? "" : value;
#endif
}

// GGML turns on TF32 tensor-op math for its cuBLAS handles. TF32 rounds FP32 GEMM inputs,
// which changes sampled codebooks, so it is off unless asked for. The override has to be set
// before CUDA is initialized.
void apply_tf32_setting(const Json &settings) {
    if (json::optional_bool(settings, "tf32", false)) return;
#ifdef _WIN32
    if (_putenv_s("NVIDIA_TF32_OVERRIDE", "0") != 0) {
#else
    if (setenv("NVIDIA_TF32_OVERRIDE", "0", 1) != 0) {
#endif
        throw std::runtime_error("cannot disable TF32");
    }
}

// The parameter declarations come from the engine's folder, because the programs share theirs.
fs::path parse_arguments(int argc, char **argv) {
    if (argc != 3 || std::string(argv[1]) != "--params") {
        throw std::invalid_argument("usage: --params <params.json> | --extract-speaker --request <file> | --check-libraries");
    }
    return fs::u8path(argv[2]);
}

void send_json(httplib::Response &response, Json body, int status = 200) {
    response.status = status;
    response.set_content(json::stringify(body), "application/json; charset=utf-8");
}

void send_error(httplib::Response &response, int status, const std::string &code, const std::string &message) {
    send_json(response, Json::make_object({{"error", Json::make_object({
        {"code", Json::make_string(code)}, {"message", Json::make_string(message)}})}}), status);
}

Json parse_body(const httplib::Request &request) {
    try {
        auto value = json::parse(request.body);
        (void)value.as_object();
        return value;
    } catch (const std::exception &error) {
        throw HttpError(400, "invalid_request", error.what());
    }
}

}  // namespace

int main(int argc, char **argv) {
    try {
        restrict_library_search();
        if (argc == 2 && std::string(argv[1]) == "--check-libraries") {
            std::cout << check_libraries() << std::endl;
            return 0;
        }
        if (argc > 1 && std::string(argv[1]) == "--extract-speaker") return extract_speaker(argc, argv);
        json::enable_serialized_json_parsing();
        const auto parameters = parse_arguments(argc, argv);
        const auto port_text = env("TTS_STUDIO_PORT");
        std::size_t parsed = 0;
        const auto port = std::stoi(port_text, &parsed);
        if (parsed != port_text.size() || port < 1 || port > 65535) {
            throw std::invalid_argument("invalid TTS_STUDIO_PORT");
        }
        httplib::Server server;
        server.set_payload_max_length(256 * 1024);
        server.set_keep_alive_max_count(1);
        if (!server.bind_to_port("127.0.0.1", port)) throw std::runtime_error("cannot listen on the local engine port");
        auto settings = json::parse(env("TTS_STUDIO_SETTINGS"));
        apply_tf32_setting(settings);
        Worker worker(std::move(settings), parameters, fs::u8path(env("TTS_STUDIO_QWEN_FRAME_TRACE")));
        server.Get("/health", [&](const auto &, auto &response) { send_json(response, worker.health()); });
        server.Get("/describe", [&](const auto &, auto &response) { send_json(response, worker.describe()); });
        server.Post("/synthesize", [&](const auto &request, auto &response) {
            auto result = worker.submit(parse_body(request));
            response.set_header("X-TTS-Metadata", ascii_json(result.metadata));
            response.set_content(wav_bytes(result.audio), "audio/wav");
        });
        server.Post("/cancel", [&](const auto &request, auto &response) {
            const auto body = parse_body(request);
            const auto id = json::optional_string(body, "request_id", "");
            if (id.empty()) throw HttpError(400, "invalid_request", "missing request_id");
            send_json(response, Json::make_object({{"cancelled", Json::make_bool(worker.cancel(id))}}));
        });
        server.Post("/shutdown", [&](const auto &, auto &response) {
            worker.stop();
            // Studio ends the process right after the response.
            engine::assets::release_sidecar_directory();
            send_json(response, Json::make_object({{"status", Json::make_string("stopping")}}));
            server.stop();
        });
        server.set_exception_handler([](const auto &, auto &response, std::exception_ptr error) {
            try {
                std::rethrow_exception(error);
            } catch (const HttpError &failure) {
                send_error(response, failure.status, failure.code, failure.what());
            } catch (const std::invalid_argument &failure) {
                send_error(response, 400, "invalid_request", failure.what());
            } catch (const std::exception &failure) {
                send_error(response, 500, "synthesis_failed", failure.what());
            }
        });
        return server.listen_after_bind() ? 0 : 1;
    } catch (const std::exception &error) {
        std::cerr << error.what() << '\n';
        return 1;
    }
}
