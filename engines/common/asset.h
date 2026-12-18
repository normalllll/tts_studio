#pragma once

#include "engine/framework/io/json.h"

#include <filesystem>
#include <stdexcept>
#include <string>

// Reading the Studio assets that synthesis parameters name (docs/assets.md). A problem with
// an asset is the caller's input error, so it is reported as std::invalid_argument.
namespace studio {

struct Asset {
    std::filesystem::path directory;
    engine::io::json::Value manifest;
    std::string name;

    // The file the manifest lists under `key`, which must lie in the asset folder.
    std::filesystem::path file(const char *key) const {
        const auto value = engine::io::json::require_string(manifest.require("files"), key);
        if (value.empty() || value == "." || value == ".." ||
            value.find_first_of("/\\:") != std::string::npos) {
            throw std::invalid_argument("asset \"" + name + "\" has an invalid file name: " + value);
        }
        const auto path = directory / std::filesystem::u8path(value);
        if (!std::filesystem::is_regular_file(path)) {
            throw std::invalid_argument("asset \"" + name + "\" is missing a file: " + value);
        }
        return path;
    }

    std::string field(const char *key) const {
        return engine::io::json::optional_nullable_string(manifest, key, "");
    }

    float default_number(const char *key, float fallback) const {
        const auto *defaults = manifest.find("defaults");
        return defaults && !defaults->is_null()
            ? engine::io::json::optional_nullable_f32(*defaults, key, fallback)
            : fallback;
    }
};

inline Asset open_asset(const std::string &path) {
    const auto directory = std::filesystem::u8path(path);
    const auto file = directory / "asset.json";
    if (!std::filesystem::is_regular_file(file)) {
        throw std::invalid_argument("asset not found (no asset.json): " + path);
    }
    try {
        Asset asset{directory, engine::io::json::parse_file(file), {}};
        if (engine::io::json::require_i64(asset.manifest, "format") != 1) {
            throw std::invalid_argument("unsupported asset format version");
        }
        asset.name = engine::io::json::require_string(asset.manifest, "name");
        return asset;
    } catch (const std::exception &error) {
        throw std::invalid_argument("cannot read asset " + path + ": " + error.what());
    }
}

inline void require_kind(const Asset &asset, const std::string &kind) {
    const auto actual = asset.field("kind");
    if (actual != kind) {
        throw std::invalid_argument(
            "asset \"" + asset.name + "\" has type " + actual + ", but " + kind + " is required here");
    }
}

// The asset a parameter names, checked to be a `kind` asset of this engine's `family` and,
// when it records one, trained on the loaded base `model`.
inline Asset read_asset(const std::string &path, const std::string &kind, const std::string &family,
                        const std::string &model) {
    auto asset = open_asset(path);
    require_kind(asset, kind);
    const auto actual_family = asset.field("family");
    if (actual_family != family) {
        throw std::invalid_argument(
            "asset \"" + asset.name + "\" belongs to " + actual_family + ", but this engine requires " + family);
    }
    const auto trained_on = asset.field("model");
    if (!trained_on.empty() && trained_on != model) {
        throw std::invalid_argument(
            "asset \"" + asset.name + "\" was trained for " + trained_on + ", but the base model is " + model);
    }
    return asset;
}

struct Reference {
    std::filesystem::path audio;
    // Empty when the clip has no transcript.
    std::string transcript;
    // Chosen as a WAV file rather than an asset.
    bool plain_file = false;
};

// A reference audio parameter is a reference asset folder, or a WAV file.
inline Reference read_reference(const std::string &path) {
    const auto location = std::filesystem::u8path(path);
    if (std::filesystem::is_regular_file(location)) {
        auto extension = location.extension().u8string();
        for (auto &ch : extension) {
            if (ch >= 'A' && ch <= 'Z') ch = static_cast<char>(ch - 'A' + 'a');
        }
        if (extension != ".wav") throw std::invalid_argument("reference audio must be a WAV file: " + path);
        return {location, {}, true};
    }
    const auto asset = open_asset(path);
    require_kind(asset, "reference");
    return {asset.file("audio"), asset.field("text"), false};
}

}  // namespace studio
