#!/usr/bin/env python3
"""Makes readings.txt, the readings that checks of recordings compare homophones by.

usage: python rust/src/quality/readings.py UNIHAN_READINGS KANJIDIC2

  UNIHAN_READINGS   Unihan_Readings.txt from https://www.unicode.org/Public/UCD/latest/ucd/Unihan.zip
  KANJIDIC2         kanjidic2.xml.gz from http://www.edrdg.org/kanjidic/kanjidic2.xml.gz

Each line is a character with its pinyin without tones and, after a tab, its Japanese readings in
hiragana. A dot separates the part of a reading that is written in kana after the character.
"""
from __future__ import annotations

import gzip
import re
import sys
import unicodedata
import xml.etree.ElementTree as ElementTree
from collections import defaultdict
from pathlib import Path

TARGET = Path(__file__).resolve().with_name("readings.txt")
# Modern usage only; kHanyuPinyin also lists classical readings.
FIELDS = ("kMandarin", "kHanyuPinlu", "kTGHZ2013", "kXHC1983")


def encodes(char: str, encoding: str) -> bool:
    try:
        char.encode(encoding)
    except UnicodeEncodeError:
        return False
    return True


def toneless(pinyin: str) -> str:
    letters = unicodedata.normalize("NFD", pinyin)
    kept = "".join(c for c in letters if unicodedata.category(c) != "Mn" or c == "\u0308")
    return unicodedata.normalize("NFC", kept).replace("ü", "v")


def chinese(path: str) -> dict[str, list[str]]:
    fields: dict[str, dict[str, str]] = defaultdict(dict)
    for line in Path(path).read_text(encoding="utf-8").splitlines():
        if line.startswith("U+"):
            code, field, value = line.split("\t")
            if field in FIELDS:
                fields[chr(int(code[2:], 16))][field] = value
    readings: dict[str, list[str]] = {}
    for char, values in fields.items():
        # "xíng(2943)" and "408.120:xíng": counts and pages.
        words = " ".join(re.sub(r"\(\d+\)|[\d.*,]+:", " ", values.get(f, "")) for f in FIELDS)
        found = dict.fromkeys(toneless(word) for word in re.split(r"[\s,]+", words))
        found = [reading for reading in found if re.fullmatch("[a-zv]+", reading)]
        if found and encodes(char, "gbk"):
            readings[char] = found
    return readings


def japanese(path: str) -> dict[str, list[str]]:
    readings: dict[str, list[str]] = {}
    with gzip.open(path) as file:
        for entry in ElementTree.parse(file).iter("character"):
            char = entry.findtext("literal") or ""
            words = [r.text or "" for r in entry.iter("reading") if r.get("r_type") in ("ja_on", "ja_kun")]
            kana = ["".join(chr(ord(c) - 96) if "ァ" <= c <= "ヶ" else c for c in w.strip("-")) for w in words]
            if kana and encodes(char, "shift_jis"):
                readings[char] = list(dict.fromkeys(kana))
    return readings


def main() -> None:
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    pinyin, kana = chinese(sys.argv[1]), japanese(sys.argv[2])
    lines = []
    for char in sorted(pinyin.keys() | kana.keys()):
        line = char + " ".join(pinyin.get(char, []))
        lines.append(line + ("\t" + " ".join(kana[char]) if char in kana else ""))
    TARGET.write_text("\n".join(lines) + "\n", encoding="utf-8", newline="\n")
    print(f"{len(pinyin)} Chinese and {len(kana)} Japanese characters, {TARGET.stat().st_size} bytes")


if __name__ == "__main__":
    main()
