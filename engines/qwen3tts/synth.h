#pragma once

#include "engine/framework/core/backend.h"
#include "engine/framework/io/json.h"
#include "engine/models/qwen3_tts/session.h"

#include <array>
#include <filesystem>
#include <functional>
#include <memory>
#include <string>

namespace studio {

using Json = engine::io::json::Value;
namespace qwen = engine::models::qwen3_tts;
namespace runtime = engine::runtime;

struct Synthesis {
    runtime::AudioBuffer audio;
    Json metadata;
};

class Synthesizer {
public:
    Synthesizer(const Json &settings, Json parameters);
    Json describe() const;
    Synthesis synthesize(const Json &request, const std::function<void()> &checkpoint,
                         const std::function<void(const std::vector<int32_t> &)> &on_frame = {});

private:
    // A qwen3_voice asset.
    struct Voice {
        std::filesystem::path directory;
        std::array<std::filesystem::file_time_type, 4> stamp;
        std::string name;
        std::string speaker;
        std::string language;
        float scale;
    };

    Voice read_voice(const std::string &path) const;
    qwen::Qwen3TTSSession &activate(const Voice *voice, float scale);

    Json parameters_;
    std::string model_;
    std::string weight_precision_;
    std::string model_revision_;
    std::shared_ptr<const qwen::Qwen3TTSAssets> assets_;
    runtime::SessionOptions options_;
    std::unique_ptr<qwen::Qwen3TTSSession> session_;
    std::filesystem::path active_directory_;
    std::array<std::filesystem::file_time_type, 4> active_stamp_{};
    float active_scale_ = 0.0F;
};

std::string wav_bytes(const runtime::AudioBuffer &audio);
std::string ascii_json(const Json &value);

}  // namespace studio
