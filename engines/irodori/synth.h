#pragma once

#include "engine/framework/core/backend.h"
#include "engine/framework/io/json.h"
#include "engine/models/irodori_tts/session.h"
#include "engine/models/irodori_tts_v5/session.h"

#include <filesystem>
#include <functional>
#include <memory>
#include <string>

namespace studio {

using Json = engine::io::json::Value;
namespace irodori = engine::models::irodori_tts;
namespace irodori_v5 = engine::models::irodori_tts_v5;
namespace runtime = engine::runtime;

struct Synthesis {
    runtime::AudioBuffer audio;
    Json metadata;
};

// The checkpoint generation an engine serves; v4 includes v4.1 and v4 Large. Each
// generation is its own audio.cpp model family.
enum class Generation { v4, v5 };

// What the engine needs from the loaded checkpoint's configuration.
struct Checkpoint {
    int64_t model_dim = 0;
    int64_t num_layers = 0;
    int64_t default_steps = 0;
    // MeanFlow checkpoints have their guidance distilled in and a fixed step count.
    bool meanflow = false;
    bool voice_caption = false;
    bool speaker = false;
    bool duration_predictor = false;
    float ref_max_seconds = 0.0F;
};

class Synthesizer {
public:
    Synthesizer(const Json &settings, Json parameters, Generation generation);
    Json describe() const;
    // checkpoint throws to cancel; it runs between chunks, as a chunk cannot be interrupted.
    Synthesis synthesize(const Json &request, const std::function<void()> &checkpoint);

private:
    // lora is a PEFT adapter folder; stamp tells when its weights were replaced.
    runtime::IOfflineVoiceTaskSession &activate(
        const std::string &lora, std::filesystem::file_time_type stamp, float scale);

    Json parameters_;
    std::string model_name_;
    // The base model identifier assets record (docs/assets.md).
    std::string model_id_;
    Generation generation_;
    // audio.cpp family name, the prefix of its session options.
    std::string family_;
    Checkpoint checkpoint_;
    // Only the assets of the served generation are loaded.
    std::shared_ptr<const irodori::IrodoriTTSAssets> v4_assets_;
    std::shared_ptr<const irodori_v5::IrodoriV5Assets> v5_assets_;
    std::shared_ptr<const engine::model_spec::ModelContract> contract_;
    runtime::SessionOptions options_;
    std::unique_ptr<runtime::IOfflineVoiceTaskSession> session_;
    std::string active_lora_;
    std::filesystem::file_time_type active_stamp_{};
    float active_scale_ = 0.0F;
};

std::string wav_bytes(const runtime::AudioBuffer &audio);
std::string ascii_json(const Json &value);

}  // namespace studio
