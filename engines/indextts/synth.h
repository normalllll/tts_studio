#pragma once

#include "engine/framework/core/backend.h"
#include "engine/framework/io/json.h"
#include "engine/models/index_tts2/session.h"

#include <filesystem>
#include <functional>
#include <memory>
#include <string>

namespace studio {

using Json = engine::io::json::Value;
namespace indextts = engine::models::index_tts2;
namespace runtime = engine::runtime;

struct Synthesis {
    runtime::AudioBuffer audio;
    Json metadata;
};

class Synthesizer {
public:
    Synthesizer(const Json &settings, Json parameters);
    Json describe() const;
    // checkpoint throws to cancel. audio.cpp reports nothing from inside a pass, so it is
    // called between passes.
    Synthesis synthesize(const Json &request, const std::function<void()> &checkpoint);

private:
    // The S2Mel LoRA is merged into the weights as they load, so changing it rebuilds the session.
    // stamp tells when the LoRA file was replaced.
    indextts::IndexTTS2Session &activate(
        const std::filesystem::path &lora, std::filesystem::file_time_type stamp, float scale);

    Json parameters_;
    std::shared_ptr<const indextts::IndexTTS2Assets> assets_;
    std::unique_ptr<indextts::IndexTTS2TextTokenizer> tokenizer_;
    runtime::SessionOptions options_;
    std::unique_ptr<indextts::IndexTTS2Session> session_;
    std::filesystem::path active_lora_;
    std::filesystem::file_time_type active_stamp_{};
    float active_scale_ = 1.0F;
};

std::string wav_bytes(const runtime::AudioBuffer &audio);
std::string ascii_json(const Json &value);

}  // namespace studio
