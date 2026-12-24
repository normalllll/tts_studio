#include "synth.h"

#include "asset.h"
#include "cuda_capability.h"
#include "weight_precision.h"
#include "engine/framework/audio/wav_reader.h"
#include <utf8proc.h>

#include <algorithm>
#include <cmath>
#include <cstdio>
#include <limits>
#include <map>
#include <optional>
#include <random>
#include <set>
#include <stdexcept>
#include <string_view>

namespace studio {
namespace json = engine::io::json;
namespace fs = std::filesystem;

namespace {

constexpr int sample_rate = 24000;
constexpr int samples_per_frame = 1920;
constexpr std::size_t max_text = 5000;

std::u32string codepoints(std::string_view text) {
    std::u32string result;
    while (!text.empty()) {
        utf8proc_int32_t codepoint;
        const auto size = utf8proc_iterate(
            reinterpret_cast<const utf8proc_uint8_t *>(text.data()), text.size(), &codepoint);
        if (size < 1) {
            throw std::invalid_argument("text is not valid UTF-8");
        }
        result.push_back(static_cast<char32_t>(codepoint));
        text.remove_prefix(static_cast<std::size_t>(size));
    }
    return result;
}

std::string utf8(std::u32string_view text) {
    std::string result;
    for (const auto codepoint : text) {
        utf8proc_uint8_t bytes[4];
        const auto size = utf8proc_encode_char(static_cast<utf8proc_int32_t>(codepoint), bytes);
        result.append(reinterpret_cast<const char *>(bytes), static_cast<std::size_t>(size));
    }
    return result;
}

bool is_space(char32_t ch) {
    return (ch >= 9 && ch <= 13) || (ch >= 28 && ch <= 32) ||
        ch == 0x85 || ch == 0xa0 || ch == 0x1680 || (ch >= 0x2000 && ch <= 0x200a) ||
        ch == 0x2028 || ch == 0x2029 || ch == 0x202f || ch == 0x205f || ch == 0x3000;
}

std::u32string_view stripped(std::u32string_view text) {
    while (!text.empty() && is_space(text.front())) text.remove_prefix(1);
    while (!text.empty() && is_space(text.back())) text.remove_suffix(1);
    return text;
}

std::string strip_utf8(std::string_view text) { return utf8(stripped(codepoints(text))); }

std::vector<std::u32string> split_text(std::u32string_view text, std::size_t limit) {
    std::vector<std::u32string> chunks;
    std::u32string current;
    while (!text.empty()) {
        auto length = text.find_first_of(U"。！？!?；;…\n");
        length = length == text.npos ? text.size() : length + 1;
        for (std::size_t i = 1; i < length; ++i) {
            if (text[i] != U'.' || i + 1 == text.size() || !is_space(text[i + 1])) continue;
            const auto word = text.substr(0, i);
            const auto space = word.find_last_of(U" \n\t");
            const auto token = word.substr(space == word.npos ? 0 : space + 1);
            if (token.size() == 1 || token == U"Mr" || token == U"Mrs" || token == U"Dr" ||
                token == U"Ms" || token.find(U'.') != token.npos) continue;
            length = i + 1;
            break;
        }
        while (length < text.size() && std::u32string_view(U"。！？!?…”’」』\"\r\n").find(text[length]) != text.npos) ++length;
        const bool newline = text[length - 1] == U'\n';
        auto sentence = text.substr(0, length);
        while (!sentence.empty() && is_space(sentence.back())) sentence.remove_suffix(1);
        text.remove_prefix(length);
        while (sentence.size() > limit) {
            const auto boundary = sentence.substr(0, limit).find_last_of(U"，,、 ");
            const auto cut = boundary != sentence.npos && boundary > 0 ? boundary + 1 : limit;
            if (!current.empty()) {
                chunks.push_back(std::move(current));
                current.clear();
            }
            const auto part = stripped(sentence.substr(0, cut));
            if (!part.empty()) chunks.emplace_back(part);
            sentence = stripped(sentence.substr(cut));
        }
        if (!sentence.empty()) {
            if (!current.empty() && current.size() + sentence.size() > limit) {
                chunks.push_back(std::move(current));
                current.clear();
            }
            current.append(sentence);
        }
        if (newline && !current.empty()) {
            current.push_back(U'\n');
            chunks.push_back(std::move(current));
            current.clear();
        }
    }
    if (!current.empty()) chunks.push_back(std::move(current));
    return chunks;
}

Json choice(const std::string &key, const std::string &label) {
    return Json::make_object({{"value", Json::make_string(key)}, {"label", Json::make_string(label)}});
}

// A change detector for the actual loaded assets, separate from the fixed prompt cache.
struct Scope {
    uint64_t value = 14695981039346656037ULL;
    void add(std::string_view data) {
        for (unsigned char byte : data) value = (value ^ byte) * 1099511628211ULL;
        value = (value ^ data.size()) * 1099511628211ULL;
    }
};

// Two printable characters per 12-bit code keep a full 8 s take under 3.2 KiB.
constexpr std::string_view digits = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_";
std::string pack(const qwen::Qwen3SpeechCodes &codes) {
    std::string result;
    for (auto id : codes.codes) {
        if (id < 0 || id >= 4096) return {};
        result += digits[id >> 6];
        result += digits[id & 63];
    }
    return result;
}

qwen::Qwen3SpeechCodes unpack(const std::string &data, const qwen::Qwen3TTSConfig &config) {
    qwen::Qwen3SpeechCodes codes;
    const auto groups = config.talker.num_code_groups;
    if (groups <= 0 || data.empty() || data.size() % (2 * groups) || data.size() > 200ULL * groups)
        throw std::invalid_argument("invalid previous code shape");
    codes.code_groups = groups;
    codes.frames = data.size() / (2 * groups);
    for (std::size_t i = 0; i < data.size(); i += 2) {
        const auto hi = digits.find(data[i]), lo = digits.find(data[i + 1]);
        if (hi == digits.npos || lo == digits.npos) throw std::invalid_argument("invalid previous code");
        const auto id = static_cast<int32_t>(hi * 64 + lo);
        const auto &codec = config.speech_tokenizer;
        if (id >= (codes.codes.size() % groups ? codec.codebook_size : codec.semantic_codebook_size))
            throw std::invalid_argument("previous code out of range");
        codes.codes.push_back(id);
    }
    return codes;
}

void append_le(std::string &bytes, uint32_t value, unsigned count) {
    for (unsigned i = 0; i < count; ++i) {
        bytes.push_back(static_cast<char>(value & 0xffU));
        value >>= 8;
    }
}

}  // namespace

Synthesizer::Synthesizer(const Json &settings, Json parameters)
    : parameters_(std::move(parameters)),
      assets_(qwen::load_qwen3_tts_assets(fs::u8path(json::require_string(settings, "base_model")))) {
    if (assets_->config.variant != qwen::Qwen3TTSVariant::Base) {
        throw std::invalid_argument("a Qwen3-TTS 12Hz Base model is required");
    }
    const auto base = fs::canonical(fs::u8path(json::require_string(settings, "base_model")));
    model_revision_ = base.u8string() + ":" + std::to_string(fs::last_write_time(base).time_since_epoch().count());
    const auto &size = assets_->config.tts_model_size;
    model_ = "qwen3-tts-12hz-" + (size == "1b7" ? std::string("1.7b") : size == "0b6" ? std::string("0.6b") : size) +
        "-base";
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
    options_.options.emplace("qwen3_tts.attention", "eager");
    const auto chosen_weight = json::optional_string(settings, "weight_precision", "auto");
    const bool tf32 = json::optional_bool(settings, "tf32", false);
    const bool cuda = backend.type == engine::core::BackendType::Cuda;
    const auto compute = json::optional_string(settings, "compute_precision", "f32");
    if (compute != "bf16" && compute != "f32") throw std::invalid_argument("unsupported compute precision");
    // FP32, FP16 and Q8_0 run on every GPU, so the driver is only asked when it matters.
    const int capability = cuda && (chosen_weight == "auto" || chosen_weight == "bf16" || compute == "bf16" || tf32)
        ? cuda_compute_capability(backend.device) : 0;
    const std::string weight{resolve_weight_precision(chosen_weight, capability)};
    if (weight != "bf16" && weight != "f32" && weight != "f16" && weight != "q8_0") {
        throw std::invalid_argument("unsupported weight precision");
    }
    if (cuda && (weight == "bf16" || compute == "bf16" || tf32) && capability < bf16_compute_capability) {
        throw std::runtime_error(
            "This GPU does not support BF16 or TF32 (an RTX 30 series GPU or newer is needed). Set the weight precision to Auto, FP32, FP16 or Q8_0, "
            "set the compute precision to FP32 and turn TF32 off.");
    }
    weight_precision_ = weight;
    options_.options.emplace("qwen3_tts.weight_type", weight);
    options_.options.emplace("qwen3_tts.activation_type", compute);

    // Load the base weights before advertising readiness.
    activate(nullptr, 1.0F);
}

Synthesizer::Voice Synthesizer::read_voice(const std::string &path) const {
    const auto asset = read_asset(path, "qwen3_voice", "qwen3_tts", model_);
    // The adapter folder is loaded by its PEFT and sidecar file names.
    const auto adapter = asset.file("adapter");
    const auto config_file = asset.file("adapter_config");
    const auto speaker = asset.file("speaker_embedding");
    const auto config = json::parse_file(asset.file("tts_config"));
    const auto &speakers = config.require("talker_config").require("spk_id").as_object();
    if (speakers.size() != 1) {
        throw std::invalid_argument("tts_config.json of voice \"" + asset.name + "\" must list exactly one speaker");
    }
    // Assets record language tags; the model names its languages in English.
    static const std::map<std::string, std::string> languages{
        {"zh", "chinese"}, {"ja", "japanese"}, {"en", "english"}, {"ko", "korean"}, {"de", "german"},
        {"fr", "french"}, {"ru", "russian"}, {"pt", "portuguese"}, {"es", "spanish"}, {"it", "italian"}};
    const auto language = languages.find(asset.field("language"));
    return {asset.directory, {fs::last_write_time(adapter), fs::last_write_time(config_file),
            fs::last_write_time(speaker), fs::last_write_time(asset.file("tts_config"))}, asset.name, speakers.begin()->first,
            language == languages.end() ? "auto" : language->second, asset.default_number("lora_scale", 1.0F)};
}

Json Synthesizer::describe() const {
    auto description = parameters_.as_object();
    auto params = description.at("params").as_array();
    for (auto &value : params) {
        if (json::require_string(value, "key") != "language") continue;
        auto param = value.as_object();
        // The declared languages the model has, then any others by its own name.
        std::set<std::string> languages;
        for (const auto &[language, id] : assets_->config.talker.codec_language_id) {
            (void)id;
            languages.insert(language);
        }
        Json::Array options;
        for (const auto &option : value.require("options").as_array()) {
            const auto &id = option.require("value");
            if (id.is_null() || languages.erase(id.as_string())) options.push_back(option);
        }
        for (const auto &language : languages) options.push_back(choice(language, language));
        param["options"] = Json::make_array(std::move(options));
        value = Json::make_object(std::move(param));
    }
    description["params"] = Json::make_array(std::move(params));
    description["model"] = Json::make_string(model_);
    description["weight_precision"] = Json::make_string(weight_precision_);
    return Json::make_object(std::move(description));
}

qwen::Qwen3TTSSession &Synthesizer::activate(const Voice *voice, float scale) {
    const auto directory = voice ? voice->directory : fs::path{};
    const auto stamp = voice ? voice->stamp : decltype(active_stamp_){};
    if (session_ && directory == active_directory_ && stamp == active_stamp_ && scale == active_scale_) {
        return *session_;
    }
    auto options = options_;
    if (voice) {
        options.options.emplace("qwen3_tts.lora", directory.u8string());
        options.options.emplace("qwen3_tts.lora_scale", json::stringify_number(scale));
    }
    // The base weights stay mapped; release the previous GPU session before loading a new voice.
    session_.reset();
    auto session = std::make_unique<qwen::Qwen3TTSSession>(
        runtime::TaskSpec{runtime::VoiceTaskKind::Tts, runtime::RunMode::Offline},
        std::move(options), assets_);
    session->prepare({});
    active_directory_ = directory;
    active_stamp_ = stamp;
    active_scale_ = scale;
    session_ = std::move(session);
    return *session_;
}

Synthesis Synthesizer::synthesize(
    const Json &request, const std::function<void()> &checkpoint,
    const std::function<void(const std::vector<int32_t> &)> &on_frame) {
    const auto text = codepoints(json::require_string(request, "text"));
    if (text.size() > max_text) throw std::invalid_argument("text must not exceed 5000 characters");
    const auto &params = request.require("params");
    (void)params.as_object();
    const auto limit = json::optional_nullable_i64(params, "chunk_chars", 120);
    const auto *pause_value = params.find("pause");
    const auto pause = pause_value && !pause_value->is_null() ? pause_value->as_number() : 0.25;
    if (limit < 20 || limit > 400 || !(pause >= 0.0F && pause <= 2.0F)) {
        throw std::invalid_argument("chunk length or pause is out of range");
    }
    const auto chunks = split_text(text, static_cast<std::size_t>(limit));
    if (chunks.empty()) throw std::invalid_argument("text is empty");

    const auto voice_path = strip_utf8(json::optional_nullable_string(params, "voice", ""));
    std::optional<Voice> chosen;
    if (!voice_path.empty()) chosen = read_voice(voice_path);
    const auto *voice = chosen ? &*chosen : nullptr;
    const auto language = json::optional_nullable_string(params, "language", voice ? voice->language : "auto");
    if (language != "auto" && !assets_->config.talker.codec_language_id.count(language)) {
        throw std::invalid_argument("the model does not support this language");
    }
    const auto scale = json::optional_nullable_f32(params, "lora_scale", voice ? voice->scale : 1.0F);
    if (!(scale >= 0.0F && scale <= 1.5F)) throw std::invalid_argument("LoRA scale is out of range");
    auto seed = json::optional_nullable_i64(params, "seed", -1);
    if (seed == -1) seed = std::random_device{}() & 0x7fffffffU;
    if (seed < 0 || seed > 0x7fffffff) throw std::invalid_argument("seed is out of range");

    Json::Object metadata{
        {"seed", Json::make_number(static_cast<double>(seed))},
        {"voice", Json::make_string(voice ? voice->name : "base")},
        {"language", Json::make_string(language)}};
    runtime::TaskRequest input;
    input.options.emplace("seed", std::to_string(seed));
    for (const auto *name : {"temperature", "top_k", "top_p", "repetition_penalty",
                             "subtalker_temperature", "subtalker_top_k", "subtalker_top_p"}) {
        const auto *value = params.find(name);
        if (value && !value->is_null()) input.options.emplace(name, json::stringify_number(value->as_number()));
    }
    for (const auto *name : {"do_sample", "subtalker_do_sample"}) {
        const auto *value = params.find(name);
        if (value && !value->is_null()) input.options.emplace(name, value->as_bool() ? "true" : "false");
    }
    const bool joint = json::optional_bool(params, "semantic_reference", false);
    if (joint && !voice) throw std::invalid_argument("semantic reference requires a trained voice");
    const auto continuation = json::optional_nullable_string(params, "continuation", "off");
    if (continuation != "off" && continuation != "audio" && continuation != "codes") {
        throw std::invalid_argument("invalid continuation mode");
    }
    if (voice) {
        input.options.emplace("voice_id", voice->speaker);
        metadata.emplace("lora_scale", Json::make_number(scale));
        metadata.emplace("mode", Json::make_string(joint ? "lora_icl" : "lora"));
    }
    if (!voice || joint) {
        const auto path = strip_utf8(json::optional_nullable_string(params, "reference", ""));
        if (path.empty()) throw std::invalid_argument(joint ? "semantic reference needs reference audio"
                                                              : "the base model needs a reference audio");
        const auto reference = read_reference(path);
        runtime::AudioBuffer wav;
        try {
            auto decoded = engine::audio::read_wav_f32(reference.audio);
            wav = {decoded.sample_rate, decoded.channels, std::move(decoded.samples)};
        } catch (const std::exception &error) {
            throw std::invalid_argument("invalid reference WAV " + path + ": " + error.what());
        }
        if (wav.channels <= 0 || wav.sample_rate <= 0 || wav.samples.size() % wav.channels ||
            !std::all_of(wav.samples.begin(), wav.samples.end(), [](float s) { return std::isfinite(s); })) {
            throw std::invalid_argument("invalid reference WAV samples");
        }
        if (wav.samples.empty()) throw std::invalid_argument("the reference audio is empty");
        input.voice.emplace().speaker.emplace().audio = runtime::AudioBuffer{
            wav.sample_rate, wav.channels, std::move(wav.samples)};
        auto transcript = strip_utf8(reference.transcript);
        if (transcript.empty() && (reference.plain_file || joint)) {
            transcript = strip_utf8(json::optional_nullable_string(params, "ref_text", ""));
        }
        if (joint && transcript.empty()) throw std::invalid_argument("semantic reference needs a transcript (ref_text)");
        if (joint) input.options.emplace("semantic_reference", "true");
        else metadata.emplace("mode", Json::make_string(transcript.empty() ? "clone" : "icl"));
        metadata.emplace("ref_text", Json::make_string(transcript));
        input.options.emplace("reference_text", transcript);
        input.options.emplace("x_vector_only_mode", transcript.empty() ? "true" : "false");
        // The layout of Python generate_voice_clone, which feeds the text in as it speaks;
        // audio.cpp places the whole text in the prompt unless asked. Only x-vector cloning takes it.
        if (transcript.empty()) input.options.emplace("text_conditioning_mode", "incremental");
        metadata.emplace("reference", Json::make_string(path));
    }

    if (continuation != "off" && (!input.options.count("reference_text") || input.options.at("reference_text").empty())) {
        throw std::invalid_argument("continuation needs a fixed reference and transcript");
    }
    checkpoint();
    const auto start = std::chrono::steady_clock::now();
    auto &session = activate(voice, voice ? scale : 1.0F);
    qwen::Qwen3TTSGenerationControl control(static_cast<uint32_t>(seed));
    const auto ready = std::chrono::steady_clock::now();
    const auto *project = request.find("project");
    if (project) {
        const auto mode = json::require_string(*project, "mode");
        if (mode != "codes" && mode != "audio") throw std::invalid_argument("invalid project continuation");
        Scope scope;
        scope.add(model_revision_);
        scope.add(language);
        if (voice) {
            scope.add(fs::canonical(voice->directory).u8string());
            scope.add(json::stringify_number(scale));
            for (auto stamp : voice->stamp) scope.add(std::to_string(stamp.time_since_epoch().count()));
        }
        if (input.voice) {
            const auto &wav = *input.voice->speaker->audio;
            scope.add(input.options.at("reference_text"));
            scope.add(std::to_string(wav.sample_rate));
            scope.add(std::to_string(wav.channels));
            scope.add({reinterpret_cast<const char *>(wav.samples.data()), wav.samples.size() * sizeof(float)});
        }
        const auto revision = std::to_string(scope.value);
        metadata.emplace("context_scope", Json::make_string(revision));
        std::string used = "none";
        if (const auto *previous = project->find("previous")) {
            used = "reset";
            if (revision == json::require_string(*previous, "scope") &&
                (voice || !input.options.at("reference_text").empty())) {
                control.previous_text = strip_utf8(json::require_string(*previous, "text"));
                if (control.previous_text.empty() || codepoints(control.previous_text).size() > max_text)
                    throw std::invalid_argument("invalid previous text");
                if (mode == "codes") {
                    control.previous_codes = unpack(json::require_string(*previous, "codes"), assets_->config);
                } else {
                    const auto path = fs::u8path(json::require_string(*previous, "audio"));
                    if (fs::file_size(path) > 2 * 1024 * 1024) throw std::invalid_argument("previous WAV too large");
                    auto wav = engine::audio::read_wav_f32(path);
                    if (wav.sample_rate != sample_rate || wav.channels != 1 || wav.samples.empty() ||
                        wav.samples.size() > sample_rate * 8 ||
                        !std::all_of(wav.samples.begin(), wav.samples.end(), [](float s) { return std::isfinite(s); }))
                        throw std::invalid_argument("expected up to 8 seconds of 24 kHz mono previous audio");
                    control.previous_audio = runtime::AudioBuffer{sample_rate, 1, std::move(wav.samples)};
                }
                used = mode;
            }
        }
        metadata.emplace("context_used", Json::make_string(used));
    }
    metadata.emplace("activate_ms", Json::make_number(std::chrono::duration<double, std::milli>(ready - start).count()));
    qwen::Qwen3SpeechCodes generated;
    control.on_frame = [&](const auto &frame) {
        checkpoint();
        if ((project || continuation == "codes") && generated.frames <= 100) {
            generated.code_groups = static_cast<int64_t>(frame.size());
            generated.codes.insert(generated.codes.end(), frame.begin(), frame.end());
            ++generated.frames;
        }
        if (on_frame) on_frame(frame);
    };
    runtime::AudioBuffer result{sample_rate, 1, {}};
    const auto pause_samples = static_cast<std::size_t>(pause * sample_rate);
    std::string capped;
    for (std::size_t index = 0; index < chunks.size(); ++index) {
        checkpoint();
        const auto &chunk = chunks[index];
        const auto max_frames = 50 + 8 * chunk.size();
        input.text_input = runtime::Transcript{utf8(stripped(chunk)), language};
        input.options["max_tokens"] = std::to_string(max_frames);
        generated = {};
        runtime::AudioBuffer audio;
        try {
            audio = session.run(input, &control).audio_output.value();
        } catch (const std::exception &error) {
            checkpoint();
            throw std::runtime_error("chunk " + std::to_string(index + 1) + ": " + error.what());
        }
        if (!index && control.reference_frames) {
            metadata.emplace("reference_frames", Json::make_number(static_cast<double>(control.reference_frames)));
            metadata.emplace("reference_tokens", Json::make_number(static_cast<double>(control.reference_tokens)));
            metadata.emplace("reference_cache_hit", Json::make_bool(control.prompt_cache_hit));
        }
        if (audio.sample_rate != sample_rate || audio.channels != 1) {
            throw std::runtime_error("Qwen3-TTS returned an unexpected audio format");
        }
        if (index) result.samples.insert(result.samples.end(), pause_samples, 0.0F);
        result.samples.insert(result.samples.end(), audio.samples.begin(), audio.samples.end());
        control.previous_text.clear();
        control.previous_audio.reset();
        control.previous_codes = {};
        if (audio.samples.size() >= (max_frames - 1) * samples_per_frame) {
            if (!capped.empty()) capped += ", ";
            capped += std::to_string(index + 1);
        } else if (continuation != "off" && index + 1 < chunks.size() && audio.samples.size() <= sample_rate * 8 &&
                   chunk.back() != U'\n' && (continuation == "audio" || (generated.frames && generated.frames <= 100))) {
            control.previous_text = utf8(stripped(chunk));
            if (continuation == "codes") control.previous_codes = std::move(generated);
            else control.previous_audio = std::move(audio);
        }
    }
    checkpoint();
    if (project && chunks.size() == 1 && capped.empty() && generated.frames > 0 &&
        generated.frames <= 100 && result.samples.size() <= sample_rate * 8) {
        const auto data = pack(generated);
        if (!data.empty()) metadata.emplace("_codec", Json::make_string(data));
    }
    if (chunks.size() > 1) metadata.emplace("chunks", Json::make_number(static_cast<double>(chunks.size())));
    if (!capped.empty()) metadata.emplace("warning", Json::make_string("chunk " + capped + " reached the length limit and may be cut off"));
    return {std::move(result), Json::make_object(std::move(metadata))};
}

std::string wav_bytes(const runtime::AudioBuffer &audio) {
    constexpr auto max_samples = (std::numeric_limits<uint32_t>::max() - 36) / 2;
    if (audio.samples.size() > max_samples) throw std::runtime_error("audio exceeds the WAV file size limit");
    const auto bytes = static_cast<uint32_t>(audio.samples.size() * 2);
    std::string result;
    result.reserve(44 + static_cast<std::size_t>(bytes));
    result += "RIFF";
    append_le(result, 36 + bytes, 4);
    result += "WAVEfmt ";
    append_le(result, 16, 4);
    append_le(result, 1, 2);
    append_le(result, 1, 2);
    append_le(result, audio.sample_rate, 4);
    append_le(result, audio.sample_rate * 2, 4);
    append_le(result, 2, 2);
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
