# Model converter

[简体中文](README_zh.md)

TTS Studio engines load single-file GGUF models in native precision. The Models page of the application installs the common ones without Python. This tool converts original weights yourself, for example a model the page does not offer or on another machine. It runs on Windows x64 and Linux x64, takes the Python environment you already use for training, and installs nothing.

## Requirements

- Python 3.10 or newer with `torch` and `safetensors`. A CPU build of torch is enough, and no GPU is used. A LoRA training environment already has both. The `qwen3tts` conversion needs neither.
- Free disk space for the output (the Qwen3-TTS 1.7B Base model is about 4.5 GB as GGUF) plus an equal amount of scratch space next to the output file.
- Linux: a glibc at least as new as the one the package was built with (Ubuntu 24.04).

If a module is missing, `convert.py` prints the `pip install` command for it and stops.

## Layout

| Path | Purpose |
|---|---|
| `convert.py` | Converts one model. |
| `export_voice.py` | Exports a Qwen3-TTS LoRA training checkpoint as a LoRA asset. |
| `audiocpp_gguf` (`.exe` on Windows) | The native GGUF writer. |
| `converters/` | Conversion scripts that `convert.py` runs. |
| `requirements.txt` | Python packages: `torch` and `safetensors`. |

In a source checkout there is no `converters/` folder; the scripts come from `third_party/audio.cpp/tools/gguf/`. Build `audiocpp_gguf` next to `convert.py` with `python tool/convert/build.py tool/convert`. It needs cmake, ninja and a C++17 compiler (gcc or clang on Linux; on Windows Visual Studio with the C++ tools, which the script finds itself).

## Converting a model

Run the script with the Python of your training environment. Activate it first, or call its interpreter directly:

```
python convert.py <model> --source <directory> [options]
```

`--output` defaults to `models/<name>.gguf` under the current directory, so running from the Studio folder puts the file where the engines look. A file that already exists is kept unless you pass `--overwrite`. `--converter <path>` selects another `audiocpp_gguf`.

| Model | Command | Default output |
|---|---|---|
| Qwen3-TTS 12Hz Base | `python convert.py qwen3tts --source <Qwen3-TTS-12Hz-1.7B-Base directory>` | `models/qwen3-tts-12hz-1.7b-base.gguf` |
| IndexTTS 2.5 | `python convert.py indextts --source <IndexTTS-2.5 checkpoints directory> [--campplus <campplus_cn_common.bin>]` | `models/index-tts-2.5.gguf` |
| Irodori-TTS v4 / v4.1 | `python convert.py irodori --source <model directory> --codec <weights.pth>` | `models/irodori-tts-v4.1-small.gguf` |
| Irodori-TTS v5 | `python convert.py irodori-v5 --source <model directory> --codec <weights.pth>` | `models/irodori-tts-v5-small.gguf` |

Inputs:

- **Qwen3-TTS:** the Hugging Face model directory `Qwen/Qwen3-TTS-12Hz-1.7B-Base` (or the 0.6B Base), with `model.safetensors` and `speech_tokenizer/model.safetensors`.
- **IndexTTS 2.5:** the official `checkpoints` directory. The auxiliary models are read from its `hf_cache/` folder (`w2v-bert-2.0`, `bigvgan`, `campplus/campplus_cn_common.bin`); pass `--campplus` when CampPlus is somewhere else.
- **Irodori-TTS:** a model directory from Hugging Face, such as `Aratako/Irodori-TTS-v4.1-Small`, `Aratako/Irodori-TTS-v4.1-Small-MF`, `Aratako/Irodori-TTS-v4-Large` or `Aratako/Irodori-TTS-v5-Small`. It must contain `model.safetensors` and `tokenizer/tokenizer.json`. `--codec` is the `weights.pth` of `Aratako/Semantic-DACVAE-Japanese-32dim`; a codec that is already a `.safetensors` file is used as it is. Use `irodori` for v4 and v4.1 models and `irodori-v5` for v5 models: each engine loads only its own generation.

Give variants their own file names, for example:

```
python convert.py irodori --source <v4.1 Small MF directory> --codec <weights.pth> --output models/irodori-tts-v4.1-small-mf.gguf
python convert.py irodori --source <v4 Large directory> --codec <weights.pth> --output models/irodori-tts-v4-large.gguf
python convert.py irodori-v5 --source <v5 Small MF directory> --codec <weights.pth> --output models/irodori-tts-v5-small-mf.gguf
```

Point the engine's model setting in TTS Studio at the resulting file.

## Exporting a Qwen3 LoRA

The LoRA / Reference audio page imports the checkpoints of the Qwen3-TTS LoRA training script directly. To make the same `qwen3_voice` asset without the window:

```
python export_voice.py <LoRA checkpoint directory> <output directory>
```

The checkpoint directory holds `config.json`, `adapter_model.safetensors`, `adapter_config.json` and `speaker_embedding.safetensors`, and optionally `inference.json` with the speaker, language and LoRA scale. The output directory name may only use ASCII letters, digits, `-` and `_`. Import the folder on the LoRA / Reference audio page, or copy it into `library/`.

## Using it where you train LoRAs

The tool only needs the interpreter and the two packages, so it runs in place in the training environment on either operating system:

```
# Windows (PowerShell)
& <training env>\Scripts\python.exe convert.py qwen3tts --source <model directory> --output <Studio folder>\models\qwen3-tts-12hz-1.7b-base.gguf

# Linux
<training env>/bin/python convert.py qwen3tts --source <model directory> --output <Studio folder>/models/qwen3-tts-12hz-1.7b-base.gguf
```

A converted GGUF is a plain file: convert where the weights are and copy it to the machine that runs the engine.
