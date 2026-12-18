#include "synth.h"

#include "asset.h"
#include "cuda_capability.h"
#include "engine/framework/audio/wav_reader.h"
#include "engine/framework/runtime/errors.h"
#include <utf8proc.h>

#include <algorithm>
#include <array>
#include <cmath>
#include <cstdio>
#include <limits>
#include <random>
#include <stdexcept>
#include <string_view>
#include <vector>

namespace studio {
namespace json = engine::io::json;
namespace fs = std::filesystem;

namespace {

constexpr int sample_rate = 22050;
constexpr int samples_per_mel_frame = 256;
constexpr std::size_t max_text = 5000;
// The base model identifier assets record (docs/assets.md); the engine loads only this version.
constexpr const char *model_id = "index-tts-2.5";

// Sentences are grouped up to this many text tokens: a runaway group is redone alone, so
// smaller groups make a retry cheaper.
constexpr std::size_t group_tokens = 60;
// Each GPT code becomes two semantic frames, each stretched to 1.72 mel frames.
constexpr double seconds_per_code = 2.0 * 1.72 * samples_per_mel_frame / sample_rate;
// A pass is cut at this multiple of the expected speaking time, plus a margin so short
// sentences are not cut. Reaching the cap means the generation ran away.
constexpr double runaway_ratio = 2.0;
constexpr int cap_margin_codes = 25;
constexpr int max_codes = 1500;
constexpr int extra_attempts = 2;
constexpr double seconds_per_zh_unit = 0.22;
constexpr double seconds_per_ja_beat = 0.13;

constexpr std::array<const char *, 8> emotions = {
    "happy", "angry", "sad", "afraid", "disgusted", "melancholic", "surprised", "calm"};
// Per-emotion factors and the cap on the total, as the reference implementation applies them
// to a chosen emotion.
constexpr std::array<float, 8> emotion_bias = {
    0.9375F, 0.875F, 1.0F, 1.0F, 0.9375F, 0.9375F, 0.6875F, 0.5625F};
constexpr float max_emotion_weight = 0.8F;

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

// Cuts after sentence-ending punctuation; an ASCII full stop only ends a sentence before space.
std::vector<std::u32string> split_sentences(std::u32string_view text) {
    constexpr std::u32string_view terminators = U"。！？!?；;…\n";
    std::vector<std::u32string> sentences;
    std::size_t start = 0;
    const auto cut = [&](std::size_t end) {
        const auto sentence = stripped(text.substr(start, end - start));
        if (!sentence.empty()) sentences.emplace_back(sentence);
        start = end;
    };
    for (std::size_t i = 0; i < text.size(); ++i) {
        const bool full_stop = text[i] == U'.' && i + 1 < text.size() && is_space(text[i + 1]);
        if (full_stop || terminators.find(text[i]) != terminators.npos) cut(i + 1);
    }
    cut(text.size());
    return sentences;
}

std::string detect_language(std::u32string_view text) {
    const auto any = [&](auto predicate) { return std::any_of(text.begin(), text.end(), predicate); };
    if (any([](char32_t ch) { return ch >= 0x3040 && ch <= 0x30ff; })) return "ja";
    if (any([](char32_t ch) { return ch >= 0x4e00 && ch <= 0x9fff; })) return "zh";
    return any([](char32_t ch) { return (ch >= U'a' && ch <= U'z') || (ch >= U'A' && ch <= U'Z'); })
        ? "en" : "zh";
}

bool is_letter_or_number(char32_t ch) {
    const auto category = utf8proc_category(static_cast<utf8proc_int32_t>(ch));
    return (category >= UTF8PROC_CATEGORY_LU && category <= UTF8PROC_CATEGORY_LO) ||
        (category >= UTF8PROC_CATEGORY_ND && category <= UTF8PROC_CATEGORY_NO);
}

// Typical speaking time at normal speed; 0 when the language has no estimate. Chinese counts
// the characters of the normalized text. Japanese counts morae: one per kana except the small
// ones, and two per kanji, whose reading is not known here.
double expected_seconds(std::u32string_view text, const std::string &language) {
    if (language != "zh" && language != "ja") return 0.0;
    constexpr std::u32string_view small_kana = U"ぁぃぅぇぉゃゅょゎゕゖァィゥェォャュョヮヵヶ";
    std::size_t units = 0;
    for (const auto ch : text) {
        if (!is_letter_or_number(ch) || small_kana.find(ch) != small_kana.npos) continue;
        const bool kanji = ch >= 0x4e00 && ch <= 0x9fff;
        units += language == "ja" && kanji ? 2 : 1;
    }
    return static_cast<double>(units) * (language == "zh" ? seconds_per_zh_unit : seconds_per_ja_beat);
}

struct Pass {
    std::string text;
    std::size_t tokens;
};

// Sentences generated, and retried, together.
struct Group {
    std::string normalized;
    std::size_t tokens;
    double expected = 0.0;
};

std::vector<Group> group_sentences(
    const indextts::IndexTTS2TextTokenizer &tokenizer, std::u32string_view text,
    const std::string &language, std::size_t max_tokens) {
    const auto prefix = "<|" + language + "|> ";
    const auto limit = std::min(max_tokens, group_tokens);
    std::vector<Group> groups;
    for (const auto &sentence : split_sentences(text)) {
        std::string normalized;
        for (const auto &segment : tokenizer.encode_for_inference(utf8(sentence), 600, language).segments) {
            for (const auto &part : segment) normalized += part;
        }
        if (strip_utf8(normalized).empty()) continue;
        const auto tokens = tokenizer.encode(prefix + normalized).size();
        const auto expected = expected_seconds(
            language == "zh" ? codepoints(normalized) : sentence, language);
        if (!groups.empty() && groups.back().tokens + tokens <= limit) {
            groups.back().normalized += normalized;
            groups.back().tokens += tokens;
            groups.back().expected += expected;
        } else {
            groups.push_back({std::move(normalized), tokens, expected});
        }
    }
    return groups;
}

// One GPT pass each, so that a pass reaching its length cap can be seen from its audio.
std::vector<Pass> split_passes(
    const indextts::IndexTTS2TextTokenizer &tokenizer, const std::string &normalized,
    const std::string &language, int max_tokens) {
    const auto encoding = tokenizer.encode_for_inference(normalized, max_tokens, language, false);
    std::vector<Pass> passes;
    for (std::size_t i = 0; i < encoding.segments.size(); ++i) {
        Pass pass{{}, encoding.segment_token_ids.at(i).size()};
        for (const auto &part : encoding.segments[i]) pass.text += part;
        passes.push_back(std::move(pass));
    }
    return passes;
}

std::string number(double value) {
    char buffer[32];
    std::snprintf(buffer, sizeof(buffer), "%.17g", value);
    return buffer;
}

double param_number(const Json &params, const char *key, double fallback, double min, double max) {
    const auto *value = params.find(key);
    const auto result = value && !value->is_null() ? value->as_number() : fallback;
    if (!(result >= min && result <= max)) {
        throw std::invalid_argument(std::string("parameter out of range: ") + key);
    }
    return result;
}

std::string param_text(const Json &params, const char *key) {
    return strip_utf8(json::optional_nullable_string(params, key, ""));
}

fs::path param_file(const Json &params, const char *key, const char *label) {
    const auto text = param_text(params, key);
    if (text.empty()) return {};
    auto path = fs::u8path(text);
    if (!fs::is_regular_file(path)) throw std::invalid_argument(std::string(label) + " does not exist: " + text);
    return path;
}

runtime::AudioBuffer read_audio(const fs::path &path, const char *label) {
    auto wav = engine::audio::read_wav_f32(path);
    if (wav.samples.empty()) throw std::invalid_argument(std::string(label) + " is empty");
    return {wav.sample_rate, wav.channels, std::move(wav.samples)};
}

// Silence at the edges of the reference carries into the output: with a trailing pause in the
// reference the GPT tends to open short sentences with seconds of silence. Keeps a little
// margin so consonant onsets and decays survive.
void trim_silence(runtime::AudioBuffer &audio) {
    const auto channels = static_cast<std::size_t>(std::max(audio.channels, 1));
    const auto frame = static_cast<std::size_t>(audio.sample_rate / 50) * channels;
    if (frame == 0 || audio.samples.size() < 2 * frame) return;
    std::vector<float> levels;
    for (std::size_t start = 0; start + frame <= audio.samples.size(); start += frame) {
        double energy = 0.0;
        for (std::size_t i = start; i < start + frame; ++i) energy += audio.samples[i] * audio.samples[i];
        levels.push_back(static_cast<float>(std::sqrt(energy / static_cast<double>(frame))));
    }
    const auto loudest = *std::max_element(levels.begin(), levels.end());
    // -40 dBFS, or lower for a quiet recording so its speech is not mistaken for silence.
    const auto threshold = std::min(0.01F, loudest * 0.1F);
    const auto first = std::find_if(levels.begin(), levels.end(), [&](float v) { return v > threshold; });
    if (first == levels.end()) return;
    const auto last = std::find_if(levels.rbegin(), levels.rend(), [&](float v) { return v > threshold; });
    const auto lead = static_cast<std::size_t>(audio.sample_rate / 20) * channels;
    const auto tail = static_cast<std::size_t>(audio.sample_rate / 10) * channels;
    const auto begin = static_cast<std::size_t>(first - levels.begin()) * frame;
    const auto end = static_cast<std::size_t>(levels.rend() - last) * frame;
    const auto from = begin > lead ? begin - lead : 0;
    const auto to = std::min(audio.samples.size(), end + tail);
    audio.samples = std::vector<float>(audio.samples.begin() + static_cast<std::ptrdiff_t>(from),
                                       audio.samples.begin() + static_cast<std::ptrdiff_t>(to));
}

// Raised-cosine ramp over the last 20 ms: the length comes from the sampled stop token, which
// can fall before the speech has died away and leave a click.
void fade_out_tail(std::vector<float> &samples) {
    const auto count = std::min<std::size_t>(sample_rate / 50, samples.size());
    if (count <= 1) return;
    constexpr double pi = 3.14159265358979323846;
    const auto start = samples.size() - count;
    for (std::size_t i = 0; i < count; ++i) {
        const auto phase = pi * static_cast<double>(i) / static_cast<double>(count - 1);
        samples[start + i] *= static_cast<float>(0.5 * (1.0 + std::cos(phase)));
    }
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
      assets_(indextts::load_index_tts2_assets(fs::u8path(json::require_string(settings, "model")))),
      tokenizer_(std::make_unique<indextts::IndexTTS2TextTokenizer>(assets_)) {
    if (tokenizer_->variant() != indextts::IndexTTS2Variant::kV2_5) {
        throw std::invalid_argument("an IndexTTS 2.5 model is required");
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
    if (weight != "bf16" && weight != "f32" && weight != "f16" && weight != "q8_0") {
        throw std::invalid_argument("unsupported weight precision");
    }
    if (backend.type == engine::core::BackendType::Cuda) {
        const bool tf32 = json::optional_bool(settings, "tf32", false);
        constexpr int ampere = 80;
        if ((weight == "bf16" || tf32) && cuda_compute_capability(backend.device) < ampere) {
            throw std::runtime_error(
                "This GPU does not support BF16 or TF32 (an RTX 30 series GPU or newer is needed). Set the weight precision to FP32, FP16 or Q8_0 "
                "and turn TF32 off.");
        }
    }
    options_.options.emplace("index_tts2.weight_type", weight);
    // Convolution weights only come in FP32 or FP16.
    options_.options.emplace("index_tts2.conv_weight_type", weight == "f16" ? "f16" : "f32");

    // Load the weights before advertising readiness.
    activate({}, {}, 1.0F);
}

Json Synthesizer::describe() const {
    auto description = parameters_.as_object();
    description["model"] = Json::make_string(model_id);
    return Json::make_object(std::move(description));
}

indextts::IndexTTS2Session &Synthesizer::activate(const fs::path &lora, fs::file_time_type stamp, float scale) {
    if (session_ && lora == active_lora_ && stamp == active_stamp_ && scale == active_scale_) return *session_;
    auto options = options_;
    if (!lora.empty()) {
        options.options.emplace("index_tts2.s2mel_lora", lora.u8string());
        options.options.emplace("index_tts2.s2mel_lora_scale", number(scale));
    }
    // The base weights stay mapped; release the previous GPU session before loading again.
    session_.reset();
    auto session = std::make_unique<indextts::IndexTTS2Session>(
        runtime::TaskSpec{runtime::VoiceTaskKind::VoiceCloning, runtime::RunMode::Offline},
        std::move(options), assets_);
    session->prepare({});
    active_lora_ = lora;
    active_stamp_ = stamp;
    active_scale_ = scale;
    session_ = std::move(session);
    return *session_;
}

Synthesis Synthesizer::synthesize(const Json &request, const std::function<void()> &checkpoint) {
    const auto text = codepoints(json::require_string(request, "text"));
    if (text.size() > max_text) throw std::invalid_argument("text must not exceed 5000 characters");
    if (stripped(text).empty()) throw std::invalid_argument("text is empty");
    const auto &params = request.require("params");
    (void)params.as_object();

    auto language = json::optional_nullable_string(params, "language", "");
    if (language.empty()) language = detect_language(text);
    if (language != "zh" && language != "ja" && language != "en" && language != "es") {
        throw std::invalid_argument("the model does not support this language");
    }
    const auto speed = param_number(params, "speed", 1.0, 0.75, 1.35);
    const auto interval_ms = param_number(params, "interval_ms", 200, 0, 2000);
    const auto max_tokens = static_cast<int>(param_number(params, "max_text_tokens", 120, 20, 200));
    const auto strength = static_cast<float>(param_number(params, "emotion_strength", 0.6, 0.0, 1.0));
    auto seed = json::optional_nullable_i64(params, "seed", -1);
    if (seed == -1) seed = std::random_device{}() & 0x7fffffffU;
    if (seed < 0 || seed > 0x7fffffff) throw std::invalid_argument("seed is out of range");
    const double duration_factor = 1.0 / speed;

    const auto reference = param_text(params, "reference");
    if (reference.empty()) throw std::invalid_argument("choose a reference audio");
    const auto reference_audio = read_reference(reference).audio;
    fs::path condition;
    std::string condition_name;
    if (const auto path = param_text(params, "gpt_condition"); !path.empty()) {
        const auto asset = read_asset(path, "gpt_condition", "index_tts2", model_id);
        condition = asset.file("condition");
        condition_name = asset.name;
    }
    fs::path lora;
    std::string lora_name;
    fs::file_time_type lora_stamp{};
    float scale = 1.0F;
    if (const auto path = param_text(params, "s2mel_lora"); !path.empty()) {
        const auto asset = read_asset(path, "s2mel_lora", "index_tts2", model_id);
        lora = asset.file("adapter");
        lora_name = asset.name;
        lora_stamp = fs::last_write_time(lora);
        scale = static_cast<float>(param_number(
            params, "s2mel_lora_scale", asset.default_number("lora_scale", 1.0F), 0.0, 2.0));
    }

    runtime::TaskRequest input;
    auto speaker_audio = read_audio(reference_audio, "reference audio");
    trim_silence(speaker_audio);
    input.voice.emplace().speaker.emplace().audio = std::move(speaker_audio);
    input.options = {
        {"language", language},
        {"duration_scale", number(duration_factor)},
        {"text_chunk_tokens", std::to_string(max_tokens)},
        // Passes are cut from text that has already been normalized.
        {"text_normalization", "false"},
        {"interval_silence_ms", "0"},
        {"do_sample", "true"},
        {"length_penalty", "0"},
        {"temperature", number(param_number(params, "temperature", 0.8, 0.1, 1.5))},
        {"top_p", number(param_number(params, "top_p", 0.8, 0.1, 1.0))},
        {"top_k", std::to_string(static_cast<int>(param_number(params, "top_k", 30, 1, 100)))},
        {"num_beams", std::to_string(static_cast<int>(param_number(params, "num_beams", 3, 1, 6)))},
        {"repetition_penalty", number(param_number(params, "repetition_penalty", 10.0, 1.0, 20.0))},
    };

    std::vector<std::string> warnings;
    auto emotion = json::optional_nullable_string(params, "emotion", "reference");
    if (!condition.empty()) {
        input.options.emplace("gpt_condition_file", condition.u8string());
        // The condition replaces the whole GPT prefix, which is where emotion enters.
        if (emotion != "reference") {
            warnings.push_back("emotion settings have no effect with a condition vector voice");
            emotion = "reference";
        }
    }
    const auto chosen = std::find(emotions.begin(), emotions.end(), emotion);
    if (emotion == "audio") {
        const auto clip = param_file(params, "emotion_audio", "emotion audio");
        if (clip.empty()) throw std::invalid_argument("choose an emotion audio");
        input.audio_input = read_audio(clip, "emotion audio");
        input.options.emplace("emotion_alpha", number(strength));
    } else if (emotion == "text") {
        auto description = strip_utf8(json::optional_nullable_string(params, "emotion_text", ""));
        if (description.empty()) description = utf8(stripped(text));
        input.options.emplace("use_emotion_text", "true");
        input.options.emplace("emotion_text", description);
        input.options.emplace("emotion_alpha", number(strength));
    } else if (chosen != emotions.end()) {
        const auto index = static_cast<std::size_t>(chosen - emotions.begin());
        std::string weights;
        for (std::size_t i = 0; i < emotions.size(); ++i) {
            const auto weight = i == index ? std::min(strength * emotion_bias[i], max_emotion_weight) : 0.0F;
            if (i) weights += ',';
            weights += number(weight);
        }
        input.options.emplace("emotion_vector", weights);
    } else if (emotion != "reference") {
        throw std::invalid_argument("unknown emotion setting");
    }

    const auto groups = group_sentences(*tokenizer_, text, language, static_cast<std::size_t>(max_tokens));
    if (groups.empty()) throw std::invalid_argument("text is empty");

    checkpoint();
    auto &session = activate(lora, lora_stamp, scale);
    const std::vector<float> gap(static_cast<std::size_t>(sample_rate * interval_ms / 1000.0), 0.0F);
    runtime::AudioBuffer result{sample_rate, 1, {}};
    int retries = 0;
    std::string runaway_groups;
    for (std::size_t g = 0; g < groups.size(); ++g) {
        const auto passes = split_passes(*tokenizer_, groups[g].normalized, language, max_tokens);
        std::size_t total_tokens = 0;
        for (const auto &pass : passes) total_tokens += pass.tokens;

        std::vector<float> chosen_audio;
        bool runaway = true;
        // A capped attempt that reaches its cap is discarded. The last attempt runs to the
        // model's own limit, since a long pause before the speech also reaches the cap and
        // cutting it would drop the speech itself.
        constexpr int uncapped_attempt = extra_attempts + 1;
        for (int attempt = 0; runaway && attempt <= uncapped_attempt; ++attempt) {
            if (attempt) ++retries;
            const bool uncapped = attempt == uncapped_attempt;
            const auto attempt_seed =
                static_cast<uint64_t>(seed) + 1000003ULL * g + 7919ULL * static_cast<uint64_t>(attempt);
            std::vector<float> audio;
            runaway = false;
            for (std::size_t i = 0; i < passes.size(); ++i) {
                checkpoint();
                int cap = max_codes;
                if (!uncapped && groups[g].expected > 0.0) {
                    const auto share = static_cast<double>(passes[i].tokens) / static_cast<double>(total_tokens);
                    const auto limit = groups[g].expected * runaway_ratio * share / seconds_per_code;
                    cap = std::min(cap, static_cast<int>(limit) + cap_margin_codes);
                }
                input.text_input = runtime::Transcript{passes[i].text, language};
                input.options["max_tokens"] = std::to_string(cap);
                input.options["seed"] = std::to_string((attempt_seed + i) & 0x7fffffffULL);
                auto output = session.run(input).audio_output.value();
                if (output.sample_rate != sample_rate || output.channels != 1) {
                    throw std::runtime_error("IndexTTS 2.5 returned an unexpected audio format");
                }
                for (auto &sample : output.samples) sample = std::clamp(sample, -1.0F, 1.0F);
                if (i) audio.insert(audio.end(), gap.begin(), gap.end());
                audio.insert(audio.end(), output.samples.begin(), output.samples.end());
                const auto capped_frames = indextts::index_tts2_target_mel_frames(2LL * cap, duration_factor);
                if (output.samples.size() >= static_cast<std::size_t>(capped_frames * samples_per_mel_frame)) {
                    runaway = true;
                    if (!uncapped) break;
                }
            }
            if (!runaway || uncapped) chosen_audio = std::move(audio);
        }
        if (runaway) {
            if (!runaway_groups.empty()) runaway_groups += ", ";
            runaway_groups += std::to_string(g + 1);
        }
        if (g) result.samples.insert(result.samples.end(), gap.begin(), gap.end());
        result.samples.insert(result.samples.end(), chosen_audio.begin(), chosen_audio.end());
    }
    checkpoint();
    fade_out_tail(result.samples);

    if (!runaway_groups.empty()) {
        warnings.push_back("group " + runaway_groups + " reached the model's maximum length, so the result is cut off");
    }
    Json::Object metadata{
        {"seed", Json::make_number(static_cast<double>(seed))},
        {"language", Json::make_string(language)},
        {"reference", Json::make_string(reference)},
        {"groups", Json::make_number(static_cast<double>(groups.size()))},
        {"retries", Json::make_number(retries)}};
    if (!condition.empty()) metadata.emplace("gpt_condition", Json::make_string(condition_name));
    if (!lora.empty()) {
        metadata.emplace("s2mel_lora", Json::make_string(lora_name));
        metadata.emplace("s2mel_lora_scale", Json::make_number(scale));
    }
    if (!warnings.empty()) {
        std::string joined;
        for (const auto &warning : warnings) joined += (joined.empty() ? "" : "; ") + warning;
        metadata.emplace("warning", Json::make_string(joined));
    }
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
