"""Export a Qwen3-TTS LoRA training checkpoint as a Studio qwen3_voice asset (docs/assets.md)."""

import argparse
import json
import math
import re
import shutil
import tempfile
from pathlib import Path

from safetensors.torch import load_file, save_file

# The model names its languages in English; assets record language tags.
LANGUAGES = {
    "chinese": "zh", "japanese": "ja", "english": "en", "korean": "ko", "german": "de",
    "french": "fr", "russian": "ru", "portuguese": "pt", "spanish": "es", "italian": "it",
}
MODEL_SIZES = {"1b7": "1.7b", "0b6": "0.6b"}


def read_json(path):
    return json.loads(path.read_text(encoding="utf-8"))


def write_json(path, value):
    path.write_text(json.dumps(value, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def export_voice(source, destination):
    if not re.fullmatch(r"[A-Za-z0-9_-]+", destination.name):
        raise ValueError("the destination folder name may only use ASCII letters, digits, '-' and '_'")
    config = read_json(source / "config.json")
    talker = config["talker_config"]
    speakers = talker["spk_id"]
    inference_path = source / "inference.json"
    settings = read_json(inference_path) if inference_path.is_file() else {}
    speaker = str(settings.get("speaker") or next(iter(speakers))).lower()
    speaker_id = int(speakers[speaker])
    if not 0 <= speaker_id < talker["vocab_size"]:
        raise ValueError(f"speaker ID out of range: {speaker_id}")
    scale = float(settings.get("lora_scale", 1))
    if not math.isfinite(scale) or not 0 <= scale <= 1.5:
        raise ValueError("LoRA scale must be in [0, 1.5]")
    embedding = load_file(source / "speaker_embedding.safetensors")["target_speaker_embedding"]
    if embedding.shape != (talker["hidden_size"],):
        raise ValueError("speaker embedding dimension does not match the talker")
    config["tts_model_type"] = "custom_voice"
    talker["spk_id"] = {speaker: speaker_id}
    talker["spk_is_dialect"] = {speaker: False}

    manifest = {
        "format": 1,
        "kind": "qwen3_voice",
        "name": destination.name,
        "family": "qwen3_tts",
        "files": {
            "adapter": "adapter_model.safetensors",
            "adapter_config": "adapter_config.json",
            "speaker_embedding": "speaker_embedding.safetensors",
            "tts_config": "tts_config.json",
        },
        "defaults": {"lora_scale": scale},
        "source": {"tool": "export_voice", "speaker": speaker},
    }
    size = config.get("tts_model_size")
    if size in MODEL_SIZES:
        manifest["model"] = f"qwen3-tts-12hz-{MODEL_SIZES[size]}-base"
    language = LANGUAGES.get(str(settings.get("language") or "").lower())
    if language:
        manifest["language"] = language

    if destination.exists():
        raise FileExistsError(f"destination already exists: {destination}")
    destination.parent.mkdir(parents=True, exist_ok=True)
    # Publish the complete asset at once so a library listing never sees a partial export.
    with tempfile.TemporaryDirectory(prefix=".export-", dir=destination.parent) as temporary:
        package = Path(temporary) / "voice"
        package.mkdir()
        for name in ("adapter_config.json", "adapter_model.safetensors"):
            shutil.copyfile(source / name, package / name)
        save_file({"speaker_embedding": embedding.contiguous()}, package / "speaker_embedding.safetensors")
        write_json(package / "tts_config.json", config)
        write_json(package / "asset.json", manifest)
        package.rename(destination)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path, help="LoRA checkpoint directory")
    parser.add_argument("destination", type=Path, help="new asset folder")
    args = parser.parse_args()
    export_voice(args.source, args.destination)
