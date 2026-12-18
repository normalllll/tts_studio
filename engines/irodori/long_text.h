#pragma once

#include <utf8proc.h>

#include <algorithm>
#include <cstddef>
#include <stdexcept>
#include <string>
#include <string_view>
#include <vector>

namespace studio {

inline std::u32string codepoints(std::string_view text) {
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

inline std::string utf8(std::u32string_view text) {
    std::string result;
    for (const auto codepoint : text) {
        utf8proc_uint8_t bytes[4];
        const auto size = utf8proc_encode_char(static_cast<utf8proc_int32_t>(codepoint), bytes);
        result.append(reinterpret_cast<const char *>(bytes), static_cast<std::size_t>(size));
    }
    return result;
}

inline std::u32string_view stripped(std::u32string_view text) {
    const auto is_space = [](char32_t ch) {
        return (ch >= 9 && ch <= 13) || (ch >= 28 && ch <= 32) ||
            ch == 0x85 || ch == 0xa0 || ch == 0x1680 || (ch >= 0x2000 && ch <= 0x200a) ||
            ch == 0x2028 || ch == 0x2029 || ch == 0x202f || ch == 0x205f || ch == 0x3000;
    };
    while (!text.empty() && is_space(text.front())) text.remove_prefix(1);
    while (!text.empty() && is_space(text.back())) text.remove_suffix(1);
    return text;
}

// One pass reads at most 256 tokens and 30 s on v4, 1024 tokens and 60 s on v5; 120 characters
// stay inside both.
constexpr std::size_t chunk_chars = 120;

// Longest bracketed span read as an annotation; v5 tags are short words, so a longer span
// is ordinary text and may be cut.
constexpr std::size_t max_annotation_chars = 32;

// Length of the complete [..] or <..> annotation starting at `start`, or 0. A v5 model reads
// an annotation as one unit, so a cut never falls inside one.
inline std::size_t annotation_length(std::u32string_view text, std::size_t start) {
    const auto open = text[start];
    const char32_t close = open == U'[' ? U']' : open == U'<' ? U'>' : U'\0';
    if (!close) return 0;
    const auto end = std::min(text.size(), start + max_annotation_chars);
    for (std::size_t index = start + 1; index < end; ++index) {
        if (text[index] == close) return index - start + 1;
        if (text[index] == open) break;
    }
    return 0;
}

// Pieces of text, each ending after a run of `ends` and any `closers` that follow it. With
// `annotations`, those are kept whole and a closing tag stays with what it closes.
inline std::vector<std::u32string_view> cut_after(
    std::u32string_view text, std::u32string_view ends, std::u32string_view closers, bool annotations) {
    const auto annotation = [&](std::size_t at) {
        return annotations ? annotation_length(text, at) : std::size_t{0};
    };
    std::vector<std::u32string_view> pieces;
    std::size_t start = 0;
    std::size_t index = 0;
    while (index < text.size()) {
        if (const auto length = annotation(index)) {
            index += length;
            continue;
        }
        if (ends.find(text[index]) == ends.npos) {
            ++index;
            continue;
        }
        ++index;
        while (index < text.size()) {
            if (ends.find(text[index]) != ends.npos || closers.find(text[index]) != closers.npos) {
                ++index;
            } else if (const auto length = text.substr(index, 2) == U"</" ? annotation(index) : 0) {
                index += length;
            } else {
                break;
            }
        }
        pieces.push_back(text.substr(start, index - start));
        start = index;
    }
    if (start < text.size()) pieces.push_back(text.substr(start));
    return pieces;
}

// The characters of the text, each annotation as one piece.
inline std::vector<std::u32string_view> units(std::u32string_view text, bool annotations) {
    std::vector<std::u32string_view> result;
    for (std::size_t index = 0; index < text.size();) {
        const auto length = annotations ? annotation_length(text, index) : 0;
        result.push_back(text.substr(index, length ? length : 1));
        index += result.back().size();
    }
    return result;
}

// Joins neighbours while the result stays within the limit.
template <typename Piece>
std::vector<std::u32string> merge(const std::vector<Piece> &pieces, std::size_t limit) {
    std::vector<std::u32string> merged;
    for (const auto &piece : pieces) {
        if (!merged.empty() && merged.back().size() + piece.size() <= limit) {
            merged.back() += piece;
        } else {
            merged.emplace_back(piece);
        }
    }
    return merged;
}

// The text in pieces of at most `limit` characters, cut after sentence ends where possible,
// else after commas, else anywhere. Whitespace around a sentence is dropped. With
// `annotations`, no cut falls inside one, even if that exceeds the limit.
inline std::vector<std::u32string> split_text(
    std::u32string_view text, bool annotations = false, std::size_t limit = chunk_chars) {
    std::vector<std::u32string> sentences;
    // A closing quote or bracket belongs to the sentence it ends.
    for (const auto raw : cut_after(text, U"。！？!?…\n", U"」』）)”’】", annotations)) {
        const auto sentence = stripped(raw);
        if (sentence.empty()) continue;
        if (sentence.size() <= limit) {
            sentences.emplace_back(sentence);
            continue;
        }
        for (const auto &clause : merge(cut_after(sentence, U"、，,", {}, annotations), limit)) {
            for (auto &piece : merge(units(clause, annotations), limit)) {
                sentences.push_back(std::move(piece));
            }
        }
    }
    std::vector<std::u32string> result;
    for (auto &piece : merge(sentences, limit)) {
        if (!stripped(piece).empty()) result.push_back(std::move(piece));
    }
    return result;
}

}  // namespace studio
