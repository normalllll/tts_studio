# Asset format

[简体中文](assets_zh.md)

Reference audio, LoRAs, condition vectors, embeddings and Qwen3 LoRAs are "assets". The asset library is a folder (the Studio setting `asset_dir`, by default `library/` in the Studio folder). Each subfolder is one asset, holding `asset.json` and the files it references. Studio lists, filters, imports and deletes assets and passes the path of an asset folder to the engine as a parameter value. Engines do not scan folders or keep asset lists; they read only the asset they are given. The gateway and the MCP server list assets too ([agents](agents.md)).

## Names in the interface

The interface does not show the word asset or the kind names; they correspond as follows. The field names of the HTTP API, the MCP server and the files on disk are unchanged:

| Interface | API and files |
|---|---|
| LoRA / Reference audio | The asset library: the setting `asset_dir`, the folder `library/`, `GET /assets`, `list_assets` |
| LoRA model | An asset whose `kind` is `qwen3_voice`, `lora` or `s2mel_lora` |
| Condition vector | An asset whose `kind` is `gpt_condition` |
| Speaker embedding | An asset whose `kind` is `speaker_embedding` |
| Reference audio | An asset whose `kind` is `reference` |
| Reference text | `text` |
| The model it was trained on | `model`; `base_model` in `GET /assets` and `list_assets` |

## Asset folder

The folder name is the asset id and may only contain ASCII letters, digits, `-` and `_`. A folder that starts with `.` is not an asset.

```json
{
  "format": 1,
  "kind": "lora",
  "name": "Sherry",
  "family": "irodori_tts",
  "model": "irodori-v4.1-small",
  "files": {"adapter": "adapter_model.safetensors", "adapter_config": "adapter_config.json"},
  "preview": "preview.wav",
  "defaults": {"lora_scale": 1.0},
  "source": {"tool": "tts-studio"}
}
```

| Field | Meaning |
|---|---|
| `format` | Format version, `1` |
| `kind` | Asset kind, see the table below |
| `name` | Name shown in the interface |
| `family` | The engine family that can use it. Absent for `reference`; required for every other kind and determined by `kind` |
| `model` | Identifier of the base model it was trained on; when absent, engines do not check |
| `files` | Mapping from purpose to file name; all files are inside the asset folder |
| `text` | Verbatim transcript of reference audio (`reference` only) |
| `language` | Language tag: `zh`, `ja`, `en`, `ko`, `de`, `fr`, `ru`, `pt`, `es`, `it` |
| `preview` | File name of audio to preview; for `reference` the audio itself is previewed when absent |
| `defaults` | Values an engine uses when the parameter is left empty, such as `lora_scale` |
| `source` | Provenance, for display only |

Weights in an asset are safetensors only and audio is WAV only. [Importing](#importing) converts other formats.

## Kinds

| `kind` | `family` | Keys and file names in `files` | Content |
|---|---|---|---|
| `reference` | none | `audio` | Reference audio (WAV), optionally with a transcript |
| `qwen3_voice` | `qwen3_tts` | `adapter` = `adapter_model.safetensors`, `adapter_config` = `adapter_config.json`, `speaker_embedding` = `speaker_embedding.safetensors`, `tts_config` = `tts_config.json` | A Qwen3 LoRA model: LoRA, speaker embedding and a `custom_voice` config with a single speaker |
| `lora` | `irodori_tts` | `adapter` = `adapter_model.safetensors`, `adapter_config` = `adapter_config.json` | PEFT LoRA |
| `speaker_embedding` | `irodori_tts` | `embedding` | Speaker Inversion embedding, tensor `speaker_embedding`, two-dimensional |
| `gpt_condition` | `index_tts2` | `condition` | IndexTTS GPT condition vector, tensor `cond`, F32 `[3,1280]` |
| `s2mel_lora` | `index_tts2` | `adapter` | IndexTTS S2Mel LoRA, with `r` and `alpha` in its metadata |

`qwen3_voice` and `lora` are loaded as folders and their file names are fixed; for the other kinds `files` decides the file names.

## Base model identifiers

An engine derives the same identifier from the model file it has loaded and refuses to synthesize when it differs from the asset's `model`. `GET /assets?engine=` leaves out assets whose `model` differs from the identifier the running engine reports (`model` in its [`describe`](engine-protocol.md#get-describe) response).

| `family` | Identifiers |
|---|---|
| `qwen3_tts` | `qwen3-tts-12hz-1.7b-base`, `qwen3-tts-12hz-0.6b-base` |
| `irodori_tts` | `irodori-v4.1-small`, `irodori-v4-large`, `irodori-v5-small` (both Small identifiers include their MF variants) |
| `index_tts2` | `index-tts-2.5` |

## Parameter values

The value of an `asset` parameter (see [engine protocol](engine-protocol.md#parameter-declarations)) is the absolute path of an asset folder. A parameter that accepts `reference` also accepts the absolute path of a WAV file, which has no built-in transcript (Qwen3 can take ref_text separately); the engine tells them apart by whether the path is a folder or a `.wav` file.

## Importing

Importing copies the files into the library and writes `asset.json`; the asset appears in the library only when that has finished, and the original files can then be moved or deleted.

Reference audio is a WAV, MP3, M4A/AAC, FLAC or OGG file plus a transcript and language. Studio decodes it itself, can take a part of it, and stores a 16-bit PCM WAV; more than two channels are mixed into one. LoRA models, condition vectors and speaker embeddings are found in a folder, a zip or a single `.safetensors`, `.bin`, `.pt` or `.pth` file that the user chooses: Studio lists every checkpoint in it with its kind, its base model and how the base model is known, and imports those the user ticks. The training project is only read.

| `kind` | Recognized from | Base model |
|---|---|---|
| `qwen3_voice` | A checkpoint of the Qwen3-TTS LoRA trainer (`adapter_model.safetensors`, `adapter_config.json`, `speaker_embedding.safetensors`, optionally `inference.json`), or a folder already in asset format | The training configuration and tensor shapes |
| `lora` | A PEFT folder from Irodori-TTS or Irodori-TTS Desktop, or a version saved by the latter | The training configuration, or the project's record of it |
| `speaker_embedding` | A safetensors file with the tensor `speaker_embedding` | Cannot be read from the file |
| `gpt_condition` | A safetensors file with the tensor `cond` | IndexTTS 2.5 |
| `s2mel_lora` | A safetensors file with S2Mel LoRA tensors | IndexTTS 2.5; `r`, `alpha` and the training steps come from the metadata |

When the base model is not known, the user must choose it. A chosen base model is compared with the tensors, and one that contradicts them is refused.

### PyTorch files

LoRA weights saved with `torch.save` (`adapter_model.bin`, `.pt`, `.pth`) are read by Studio itself; neither Python nor PyTorch is needed. The list shows them like safetensors, from their structure alone. The import converts them to safetensors in a temporary folder and then adds the asset, so a cancelled or failed import leaves nothing behind. The tensors keep their values and types. `source.converted_from` in `asset.json` identifies the original file, so that it is shown as imported when it is found again.

Such a file contains a pickle, which can name code to run. Studio does not run it: it follows a fixed set of instructions and refuses every name outside the ones `torch.save` uses for tensors. These files are refused, each with its reason:

- Files with anything besides weights that Studio does not know, or with code.
- A complete training state (optimizer, step counts and so on). Export the LoRA alone in the training program.
- Weights without a LoRA.
- Damaged files. The zip layout of PyTorch 1.6 and later has checksums; in the older layout, changed values cannot be noticed.
- TorchScript archives, compressed or big-endian archives, sparse, quantized and complex128 tensors, and results over 8 GB.

IndexTTS LoRAs and condition vectors carry their settings in safetensors metadata, so they are not accepted as PyTorch files.

### Qwen3 LoRAs without a speaker embedding

Studio computes a missing `speaker_embedding.safetensors` from the reference audio of the training, with the speaker encoder in the installed base model of the same size (see [Engines](engines.md#extracting-a-speaker-embedding)). If the training folder has a list `train*.jsonl` whose `ref_audio` exists, that file is preselected; the user confirms it or chooses another. The whole clip is used, in any format Studio can decode. If the base model is missing, the same dialog offers its download. The training project is only read; the completed result lies in a temporary folder until it is imported.

### Deleting

Deleting an asset permanently deletes its folder.
