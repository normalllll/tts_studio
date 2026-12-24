#include "speaker.h"

#include "events.h"
#include "libraries.h"
#include "engine/framework/audio/conversion.h"
#include "engine/framework/audio/resampling.h"
#include "engine/framework/audio/wav_reader.h"
#include "engine/framework/core/execution_context.h"
#include "engine/framework/io/json.h"
#include "engine/framework/io/safetensors.h"
#include "engine/models/qwen3_tts/assets.h"
#include "engine/models/qwen3_tts/speaker_encoder.h"

#include <ggml.h>

#include <algorithm>
#include <cmath>
#include <cstring>
#include <filesystem>
#include <fstream>
#include <thread>

namespace studio {
namespace {

namespace json = engine::io::json;
namespace fs = std::filesystem;
namespace qwen = engine::models::qwen3_tts;

constexpr int sample_rate = 24000;
// The shortest audio an embedding is taken from, 0.1 seconds.
constexpr std::size_t minimum_samples = 2400;

struct Request {
    fs::path model;
    fs::path audio;
    fs::path output;
};

struct Recording {
    std::vector<float> samples;
    int rate = 0;
    double seconds = 0;
};

Request read_request(const fs::path &path) {
    try {
        const auto root = json::parse_file(path);
        if (json::require_i64(root, "protocol") != 1) throw std::invalid_argument("protocol must be 1");
        const auto file = [&](const char *key) {
            auto value = fs::u8path(json::require_string(root, key));
            if (!value.is_absolute()) throw std::invalid_argument(std::string(key) + " must be a full path");
            return value;
        };
        return {file("model"), file("audio"), file("output")};
    } catch (const std::exception &error) {
        throw Failure("bad_request", error.what());
    }
}

// All of the audio counts, as in training: nothing is cut from it, and channels are averaged.
Recording read_audio(const fs::path &path) {
    Recording audio;
    try {
        const auto wav = engine::audio::read_wav_f32(path);
        if (wav.channels <= 0 || wav.sample_rate <= 0 || wav.samples.size() % wav.channels) {
            throw std::runtime_error("the WAV file is damaged");
        }
        if (!std::all_of(wav.samples.begin(), wav.samples.end(), [](float s) { return std::isfinite(s); })) {
            throw std::runtime_error("the audio has samples that are not numbers");
        }
        audio.samples = engine::audio::mixdown_interleaved_to_mono_average(wav.samples, wav.channels);
        audio.rate = wav.sample_rate;
    } catch (const std::exception &error) {
        if (memory_ran_out(error)) throw;
        throw Failure("audio_invalid", error.what());
    }
    audio.seconds = static_cast<double>(audio.samples.size()) / audio.rate;
    if (std::ceil(audio.seconds * sample_rate) < minimum_samples) {
        throw Failure("audio_too_short", "the audio lasts less than 0.1 seconds");
    }
    return audio;
}

std::vector<float> resample(const Recording &audio) {
    if (audio.rate == sample_rate) return audio.samples;
    // As librosa does it in training: soxr HQ, padded or cut to the exact length.
    engine::audio::SoxrResampleOptions options;
    options.output_length_policy = engine::audio::SoxrOutputLengthPolicy::ExactExpected;
    auto samples = engine::audio::try_resample_mono_soxr(audio.samples, audio.rate, sample_rate, options);
    if (!samples) throw std::runtime_error("soxr cannot resample the audio");
    return std::move(*samples);
}

std::shared_ptr<const qwen::Qwen3TTSAssets> open_model(const fs::path &path) {
    try {
        // Maps the file; only the weights an encoder asks for are read.
        auto assets = qwen::load_qwen3_tts_assets(path);
        if (assets->config.variant != qwen::Qwen3TTSVariant::Base) {
            throw std::runtime_error("it is not a Base model");
        }
        return assets;
    } catch (const std::exception &error) {
        if (memory_ran_out(error)) throw;
        throw Failure("model_invalid", path.filename().u8string() + ": " + error.what());
    }
}

qwen::Qwen3SpeakerEmbedding encode(const fs::path &model, const Recording &audio) {
    const auto assets = open_model(model);
    engine::core::BackendConfig backend;
    backend.type = engine::core::BackendType::Cpu;
    backend.threads = static_cast<int>(std::clamp(std::thread::hardware_concurrency(), 1u, 8u));
    engine::core::ExecutionContext context(backend);
    std::unique_ptr<const qwen::Qwen3TTSEcapaTdnnEncoderRuntime> encoder;
    try {
        encoder = std::make_unique<qwen::Qwen3TTSEcapaTdnnEncoderRuntime>(
            assets, context, std::size_t{64} << 20, engine::assets::TensorStorageType::F32);
    } catch (const std::exception &error) {
        if (memory_ran_out(error)) throw;
        throw Failure("model_invalid", model.filename().u8string() + ": " + error.what());
    }
    auto embedding = encoder->encode({sample_rate, 1, resample(audio)});
    if (!std::all_of(embedding.values.begin(), embedding.values.end(), [](float v) { return std::isfinite(v); })) {
        throw Failure("audio_invalid", "the audio has no usable speaker embedding");
    }
    return embedding;
}

// Writes what the training script saves: BF16, one dimension. The file appears under its name only when it
// is complete.
void write(const fs::path &path, const qwen::Qwen3SpeakerEmbedding &embedding) {
    std::vector<ggml_bf16_t> values(embedding.values.size());
    ggml_fp32_to_bf16_row_ref(embedding.values.data(), values.data(), static_cast<int64_t>(values.size()));
    engine::io::SafeTensorWriteEntry entry{"target_speaker_embedding", "BF16", {embedding.dims}, {}};
    entry.data.resize(values.size() * sizeof(ggml_bf16_t));
    std::memcpy(entry.data.data(), values.data(), entry.data.size());
    const auto bytes = engine::io::encode_safetensors({entry});

    auto partial = path;
    partial += ".part";
    std::ofstream file(partial, std::ios::binary | std::ios::trunc);
    if (!file) throw Failure("write_failed", "cannot create " + partial.u8string());
    file.write(reinterpret_cast<const char *>(bytes.data()), static_cast<std::streamsize>(bytes.size()));
    file.close();
    std::error_code error;
    if (file) fs::rename(partial, path, error);
    if (!file || error) {
        const auto reason = error ? error.message() : "the disk may be full";
        fs::remove(partial, error);
        throw Failure("write_failed", "cannot write " + path.u8string() + ": " + reason);
    }
}

void extract(const fs::path &path) {
    const auto request = read_request(path);
    std::error_code error;
    if (!fs::is_regular_file(request.model, error)) throw Failure("model_missing", request.model.u8string());
    const auto audio = read_audio(request.audio);
    load_libraries();
    observe_ggml("internal");
    const auto embedding = encode(request.model, audio);
    write(request.output, embedding);
    emit("done", {{"seconds", json::stringify_number(audio.seconds)}, {"dimension", std::to_string(embedding.dims)}});
}

}  // namespace

int extract_speaker(int argc, char **argv) {
    start_events();
    const auto fail = [](const char *code, const std::exception &error) {
        emit("error", {{"code", json_text(code)}, {"message", json_text(error.what())}});
        return 1;
    };
    try {
        if (argc != 4 || std::string(argv[2]) != "--request") {
            throw Failure("bad_request", "usage: --extract-speaker --request <file>");
        }
        extract(fs::u8path(argv[3]));
        return 0;
    } catch (const Failure &error) {
        return fail(error.code, error);
    } catch (const LibraryError &error) {
        return fail(code_of(error.kind), error);
    } catch (const std::exception &error) {
        return fail("internal", error);
    }
}

}  // namespace studio
