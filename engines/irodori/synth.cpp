#include "synth.h"

#include "asset.h"
#include "cuda_capability.h"
#include "engine/framework/assets/tensor_source.h"
#include "engine/framework/audio/wav_reader.h"
#include "engine/framework/runtime/spec_backed_model.h"
#include "engine/models/irodori_tts/lora.h"
#include "engine/models/irodori_tts_v5/lora.h"
#include "long_text.h"

#include <algorithm>
#include <cmath>
#include <cstdio>
#include <limits>
#include <random>
#include <stdexcept>
#include <unordered_map>

namespace studio {
namespace json = engine::io::json;
namespace fs = std::filesystem;

namespace {

constexpr std::size_t max_text = 5000;
// The codec's activation memory grows with the audio length, about 176 MiB per second decoded
// and 107 MiB per second of reference. Audio up to about 11 s stays in one piece.
constexpr const char *codec_window_steps = "250";
// Each generated chunk is capped at this length.
constexpr double v4_chunk_seconds = 30.0;
constexpr double v5_chunk_seconds = 60.0;
// A continuation keeps one second of the 60 s clip for the audio it continues.
constexpr double v5_continuation_seconds = 59.0;

void append_le(std::string &bytes, uint32_t value, unsigned count) {
    for (unsigned i = 0; i < count; ++i) {
        bytes.push_back(static_cast<char>(value & 0xffU));
        value >>= 8;
    }
}

std::string strip_utf8(const std::string &text) { return utf8(stripped(codepoints(text))); }

std::string text_param(const Json &params, const char *name) {
    return strip_utf8(json::optional_nullable_string(params, name, ""));
}

double number_param(const Json &params, const char *name, double fallback, double low, double high) {
    const auto *value = params.find(name);
    const auto result = value && !value->is_null() ? value->as_number() : fallback;
    if (!(result >= low && result <= high)) {
        throw std::invalid_argument(std::string("parameter out of range: ") + name);
    }
    return result;
}

}  // namespace

Synthesizer::Synthesizer(const Json &settings, Json parameters, Generation generation)
    : parameters_(std::move(parameters)), generation_(generation),
      family_(generation == Generation::v5 ? "irodori_tts_v5" : "irodori_tts") {
    const auto model = fs::u8path(json::require_string(settings, "model"));
    if (!fs::is_regular_file(model)) {
        throw std::invalid_argument("model file not found: " + model.u8string());
    }
    const auto device = json::optional_string(settings, "device", "auto");
    auto &backend = options_.backend;
    if (device == "auto") {
        const auto devices = engine::core::list_backend_devices();
        const auto cuda = std::find_if(devices.begin(), devices.end(), [](const auto &item) {
            return item.backend_option == "cuda";
        });
        if (cuda != devices.end()) {
            backend.type = engine::core::BackendType::Cuda;
            backend.device = cuda->index;
        }
    } else if (device == "cuda:0" || device == "cuda:1") {
        backend.type = engine::core::BackendType::Cuda;
        backend.device = device.back() - '0';
    } else if (device != "cpu") {
        throw std::invalid_argument("device must be auto, cpu, cuda:0 or cuda:1");
    }
    const auto threads = json::optional_i64(settings, "threads", 8);
    if (threads < 1 || threads > 64) throw std::invalid_argument("threads must be 1–64");
    backend.threads = static_cast<int>(threads);
    const auto weight = json::optional_string(settings, "weight_precision", "f32");
    if (weight != "f32" && weight != "bf16" && weight != "f16" && weight != "q8_0") {
        throw std::invalid_argument("unsupported weight precision");
    }
    if (backend.type == engine::core::BackendType::Cuda) {
        const bool tf32 = json::optional_bool(settings, "tf32", false);
        constexpr int ampere = 80;
        if ((weight == "bf16" || tf32) && cuda_compute_capability(backend.device) < ampere) {
            throw std::runtime_error(
                "This GPU does not support BF16 or TF32 (an RTX 30 series GPU or newer is needed). Set the weight precision to FP32, FP16 or Q8_0 and turn TF32 off.");
        }
    }
    options_.options.emplace(family_ + ".weight_type", weight);
    // The codec has no BF16 weights; FP32 keeps its precision at little extra memory.
    options_.options.emplace(family_ + ".codec_weight_type", weight == "bf16" ? "f32" : weight);
    options_.options.emplace(family_ + ".codec_decode_chunk_steps", codec_window_steps);
    options_.options.emplace(family_ + ".codec_encode_chunk_steps", codec_window_steps);
    if (generation == Generation::v4) options_.options.emplace("irodori_tts.reference_cache_slots", "4");

    model_name_ = model.stem().u8string();
    // Each family rejects the other's files in its own terms; say which engine to use instead.
    const auto embedded = engine::assets::read_gguf_embedded_model_spec(model);
    if (embedded && embedded->family != family_) {
        if (generation == Generation::v4 && embedded->family == "irodori_tts_v5") {
            throw std::invalid_argument("this is a v5 model; use it with the Irodori-TTS v5 engine");
        }
        if (generation == Generation::v5 && embedded->family == "irodori_tts") {
            throw std::invalid_argument("this is a v4 or older model; use it with the Irodori-TTS v4 engine");
        }
    }
    if (generation == Generation::v5) {
        v5_assets_ = irodori_v5::load_irodori_tts_v5_assets(model);
        const auto &config = v5_assets_->config;
        checkpoint_ = {config.model_dim, config.num_layers, config.default_inference_steps(), config.meanflow,
            config.supports_voice_caption, true, config.use_duration_predictor, config.ref_max_seconds};
    } else {
        v4_assets_ = irodori::load_irodori_tts_assets(model);
        const auto &config = v4_assets_->config;
        checkpoint_ = {config.model_dim, config.num_layers, config.impl->default_inference_steps,
            config.impl->interval_conditioning, config.use_caption_condition, config.use_speaker_condition,
            config.use_duration_predictor, config.ref_max_seconds};
    }
    const auto dim = checkpoint_.model_dim;
    const auto layers = checkpoint_.num_layers;
    const auto size = std::to_string(dim) + "x" + std::to_string(layers);
    if (generation == Generation::v5) {
        model_id_ = dim == 1280 && layers == 12 ? "irodori-v5-small" : "irodori-v5-" + size;
    } else {
        model_id_ = dim == 1280 && layers == 12 ? "irodori-v4.1-small"
            : dim == 2048 && layers == 24 ? "irodori-v4-large"
            : "irodori-" + size;
    }
    contract_ = runtime::require_model_contract(family_);
    // Load the base weights before advertising readiness.
    activate("", {}, 1.0F);
}

Json Synthesizer::describe() const {
    auto description = parameters_.as_object();
    Json::Array params;
    for (const auto &value : description.at("params").as_array()) {
        const auto key = json::require_string(value, "key");
        if (checkpoint_.meanflow && (key == "num_steps" || key.find("_guidance_") != std::string::npos)) continue;
        if (!checkpoint_.voice_caption && (key == "instruct" || key.rfind("caption_guidance_", 0) == 0)) continue;
        if (!checkpoint_.speaker &&
            (key == "reference" || key == "speaker_embedding" || key == "speaker_guidance_scale")) {
            continue;
        }
        if (!checkpoint_.duration_predictor && key == "duration_scale") continue;
        params.push_back(value);
    }
    description["params"] = Json::make_array(std::move(params));
    description["model"] = Json::make_string(model_id_);
    return Json::make_object(std::move(description));
}

runtime::IOfflineVoiceTaskSession &Synthesizer::activate(
    const std::string &lora, fs::file_time_type stamp, float scale) {
    if (session_ && lora == active_lora_ && stamp == active_stamp_ && scale == active_scale_) return *session_;
    auto v4_assets = v4_assets_;
    auto v5_assets = v5_assets_;
    if (!lora.empty()) {
        // Reading the adapter first keeps the current session when it does not fit the model.
        const std::unordered_map<std::string, std::string> adapter{
            {family_ + ".lora", lora}, {family_ + ".lora_scale", json::stringify_number(scale)}};
        try {
            if (generation_ == Generation::v5) {
                v5_assets = irodori_v5::apply_irodori_tts_v5_lora(v5_assets_, adapter);
            } else {
                v4_assets = irodori::apply_irodori_tts_lora(v4_assets_, adapter);
            }
        } catch (const std::exception &error) {
            const std::string message = error.what();
            // The adapter importer reports an adapter trained on another architecture as a
            // target, shape or saved module the model does not have.
            constexpr const char *kArchitectureMismatch[] = {
                "has no model binding", "tensor shape mismatch", "adapter table differs",
                "adapter table has no model tensor", "adapter does not provide", "dimensions or values mismatch"};
            const bool other_architecture = std::any_of(
                std::begin(kArchitectureMismatch), std::end(kArchitectureMismatch),
                [&](const char *marker) { return message.find(marker) != std::string::npos; });
            if (other_architecture) {
                const std::string rule = generation_ == Generation::v5
                    ? "A v5 model only takes a LoRA trained on a v5 model. "
                    : "A Small LoRA only fits a Small model and a Large one only a Large model. ";
                throw std::invalid_argument("the LoRA does not match the model architecture: " + rule + message);
            }
            throw std::invalid_argument("cannot load the LoRA: " + message);
        }
    }
    // Release the previous session's weights before loading the next ones.
    session_.reset();
    const runtime::TaskSpec task{runtime::VoiceTaskKind::Tts, runtime::RunMode::Offline};
    if (generation_ == Generation::v5) {
        session_ = std::make_unique<irodori_v5::IrodoriV5Session>(task, options_, std::move(v5_assets), contract_);
    } else {
        session_ = std::make_unique<irodori::IrodoriTTSSession>(task, options_, std::move(v4_assets), contract_);
    }
    session_->prepare({});
    active_lora_ = lora;
    active_stamp_ = stamp;
    active_scale_ = scale;
    return *session_;
}

Synthesis Synthesizer::synthesize(const Json &request, const std::function<void()> &checkpoint) {
    const auto text = codepoints(json::require_string(request, "text"));
    const auto content = stripped(text);
    if (content.empty()) throw std::invalid_argument("text is empty");
    if (content.size() > max_text) throw std::invalid_argument("text must not exceed 5000 characters");
    const auto &params = request.require("params");
    (void)params.as_object();
    const bool v5 = generation_ == Generation::v5;
    const auto max_chunk_seconds = v5 ? v5_chunk_seconds : v4_chunk_seconds;

    // A short text goes to the model as written; a long one is generated chunk by chunk.
    auto chunks = split_text(content, v5);
    if (chunks.size() <= 1) chunks = {std::u32string(content)};

    std::string lora;
    std::string lora_name;
    fs::file_time_type lora_stamp{};
    float default_scale = 1.0F;
    if (const auto path = text_param(params, "lora"); !path.empty()) {
        const auto asset = read_asset(path, "lora", "irodori_tts", model_id_);
        // The adapter folder is loaded by its PEFT file names.
        lora_stamp = fs::last_write_time(asset.file("adapter"));
        (void)asset.file("adapter_config");
        lora = asset.directory.u8string();
        lora_name = asset.name;
        default_scale = asset.default_number("lora_scale", 1.0F);
    }
    const auto scale = static_cast<float>(number_param(params, "lora_scale", default_scale, 0.0, 2.0));
    const auto embedding = text_param(params, "speaker_embedding");
    // A speaker embedding replaces reference audio, whose field is then hidden.
    const auto reference = embedding.empty() ? text_param(params, "reference") : std::string();
    // v5 takes one voice source: a description is hidden, and ignored, beside the other two.
    const auto instruct = v5 && !(embedding.empty() && reference.empty())
        ? std::string() : text_param(params, "instruct");
    const auto style = v5 ? text_param(params, "style_instruct") : std::string();
    const auto continuation = v5 ? text_param(params, "continuation") : std::string();
    const auto duration = number_param(params, "duration_sec", 0.0, 0.0, max_chunk_seconds);
    const auto pause = number_param(params, "pause", 0.3, 0.0, 2.0);
    const auto *trim_value = params.find("trim_tail");
    const bool trim_tail = !trim_value || trim_value->is_null() || trim_value->as_bool();
    auto seed = json::optional_nullable_i64(params, "seed", -1);
    if (seed == -1) seed = std::random_device{}() & 0x7fffffffU;
    if (seed < 0 || seed > 0x7fffffff) throw std::invalid_argument("seed is out of range");

    Json::Object metadata{
        {"seed", Json::make_number(static_cast<double>(seed))},
        {"model", Json::make_string(model_name_)}};
    std::string warning;
    const auto warn = [&warning](const std::string &message) {
        warning += (warning.empty() ? "" : "; ") + message;
    };

    runtime::TaskRequest input;
    if (!v5) {
        // audio.cpp would split the chunk again; one budget above the text limit keeps it whole.
        // v5 generates a request in one pass unless a chunk size is given.
        input.options.emplace("text_chunk_mode", "word_budget");
        input.options.emplace("text_chunk_size", std::to_string(max_text));
    }
    input.options.emplace("trim_tail", trim_tail ? "true" : "false");
    if (checkpoint_.duration_predictor) {
        input.options.emplace("duration_scale", json::stringify_number(
            number_param(params, "duration_scale", 1.0, 0.3, 3.0)));
    }
    if (duration > 0.0) {
        if (chunks.size() == 1) {
            input.options.emplace("duration_sec", json::stringify_number(duration));
        } else {
            warn("the requested duration has no effect when long text is chunked");
        }
    }
    if (!checkpoint_.meanflow) {
        input.options.emplace("num_inference_steps", std::to_string(static_cast<int>(
            number_param(params, "num_steps", static_cast<double>(checkpoint_.default_steps), 1, 200))));
        const auto option = [&](const char *name, double fallback, double high) {
            input.options.emplace(name, json::stringify_number(number_param(params, name, fallback, 0.0, high)));
        };
        option("text_guidance_scale", 3.0, 15.0);
        option("caption_guidance_scale", 3.0, 15.0);
        option("speaker_guidance_scale", 5.0, 15.0);
        if (v5) {
            option("style_guidance_scale", 5.0, 15.0);
            option("tag_guidance_scale", 5.0, 15.0);
            option("caption_guidance_min_t", 0.7, 1.0);
            option("style_guidance_min_t", 0.7, 1.0);
            option("tag_guidance_min_t", 0.7, 1.0);
        }
    }
    if (checkpoint_.voice_caption && !instruct.empty()) {
        input.options.emplace("instruct", instruct);
    }
    if (!style.empty()) input.options.emplace("style_instruct", style);
    if (!continuation.empty()) {
        const auto source = read_reference(continuation);
        const auto transcript = strip_utf8(source.transcript);
        if (transcript.empty()) {
            throw std::invalid_argument("continuation needs a reference audio asset with a transcript: " + continuation);
        }
        input.options.emplace("continuation_audio", source.audio.u8string());
        input.options.emplace("continuation_text", transcript);
        metadata.emplace("continuation", Json::make_string(continuation));
        if (chunks.size() > 1) warn("continuation applies only to the first chunk when long text is chunked");
    }
    if (!embedding.empty()) {
        const auto asset = read_asset(embedding, "speaker_embedding", "irodori_tts", model_id_);
        input.options.emplace("speaker_embedding_file", asset.file("embedding").u8string());
        metadata.emplace("speaker_embedding", Json::make_string(asset.name));
    } else if (!reference.empty()) {
        auto wav = engine::audio::read_wav_f32(read_reference(reference).audio);
        if (wav.samples.empty()) throw std::invalid_argument("the reference audio is empty");
        const auto seconds = static_cast<double>(wav.samples.size()) / wav.channels / wav.sample_rate;
        if (checkpoint_.ref_max_seconds > 0.0F && seconds > checkpoint_.ref_max_seconds) {
            warn("reference audio is longer than " + json::stringify_number(checkpoint_.ref_max_seconds) + " s; only the beginning is used");
        }
        input.voice.emplace().speaker.emplace().audio = runtime::AudioBuffer{
            wav.sample_rate, wav.channels, std::move(wav.samples)};
        metadata.emplace("reference", Json::make_string(reference));
    } else if (!v5) {
        // v5 takes a request without reference audio as unconditioned, and reads
        // no_ref=true as contradicting any audio it is given.
        input.options.emplace("no_ref", "true");
    }
    if (!lora.empty()) {
        metadata.emplace("lora", Json::make_string(lora_name));
        metadata.emplace("lora_scale", Json::make_number(scale));
    }

    checkpoint();
    auto &session = activate(lora, lora_stamp, lora.empty() ? 1.0F : scale);
    runtime::AudioBuffer result;
    std::string capped;
    for (std::size_t index = 0; index < chunks.size(); ++index) {
        checkpoint();
        input.text_input = runtime::Transcript{utf8(chunks[index]), "ja"};
        // Consecutive seeds: the first one reproduces the whole result.
        input.options["seed"] = std::to_string(seed + static_cast<int64_t>(index));
        // Only the first chunk follows the preceding audio.
        if (index == 1) {
            input.options.erase("continuation_audio");
            input.options.erase("continuation_text");
        }
        auto audio = session.run(input).audio_output.value();
        if (index) {
            result.samples.insert(result.samples.end(),
                static_cast<std::size_t>(std::llround(pause * audio.sample_rate)) * audio.channels, 0.0F);
        }
        result.sample_rate = audio.sample_rate;
        result.channels = audio.channels;
        result.samples.insert(result.samples.end(), audio.samples.begin(), audio.samples.end());
        const auto seconds = static_cast<double>(audio.samples.size()) / audio.channels / audio.sample_rate;
        const auto limit = input.options.count("continuation_audio") ? v5_continuation_seconds : max_chunk_seconds;
        if (duration <= 0.0 && seconds >= limit - 0.05) {
            capped += (capped.empty() ? "" : ", ") + std::to_string(index + 1);
        }
    }
    checkpoint();
    if (chunks.size() > 1) metadata.emplace("chunks", Json::make_number(static_cast<double>(chunks.size())));
    if (!capped.empty()) warn("chunk " + capped + " reached the length limit and may be cut off");
    if (!warning.empty()) metadata.emplace("warning", Json::make_string(warning));
    return {std::move(result), Json::make_object(std::move(metadata))};
}

std::string wav_bytes(const runtime::AudioBuffer &audio) {
    constexpr auto max_samples = (std::numeric_limits<uint32_t>::max() - 36) / 2;
    if (audio.samples.size() > max_samples) throw std::runtime_error("audio exceeds the WAV file size limit");
    const auto bytes = static_cast<uint32_t>(audio.samples.size() * 2);
    const auto block = static_cast<uint32_t>(audio.channels * 2);
    std::string result;
    result.reserve(44 + static_cast<std::size_t>(bytes));
    result += "RIFF";
    append_le(result, 36 + bytes, 4);
    result += "WAVEfmt ";
    append_le(result, 16, 4);
    append_le(result, 1, 2);
    append_le(result, audio.channels, 2);
    append_le(result, audio.sample_rate, 4);
    append_le(result, audio.sample_rate * block, 4);
    append_le(result, block, 2);
    append_le(result, 16, 2);
    result += "data";
    append_le(result, bytes, 4);
    for (const float sample : audio.samples) {
        const float clipped = std::isfinite(sample) ? std::clamp(sample, -1.0F, 1.0F) : 0.0F;
        append_le(result, static_cast<uint16_t>(static_cast<int16_t>(std::nearbyint(clipped * 32767.0F))), 2);
    }
    return result;
}

std::string ascii_json(const Json &value) {
    std::string result;
    for (const auto ch : codepoints(json::stringify(value))) {
        if (ch < 0x80) {
            result += static_cast<char>(ch);
            continue;
        }
        const auto escape = [&](uint32_t unit) {
            char buffer[7];
            std::snprintf(buffer, sizeof(buffer), "\\u%04x", static_cast<unsigned>(unit));
            result += buffer;
        };
        if (ch <= 0xffff) {
            escape(ch);
        } else {
            escape(0xd800 + ((ch - 0x10000) >> 10));
            escape(0xdc00 + ((ch - 0x10000) & 0x3ff));
        }
    }
    return result;
}

}  // namespace studio
