# Speech check program

[简体中文](speech-check_zh.md)

`bin/engines/speech-check.exe` transcribes recordings and aligns text with them. Studio uses it to compare generated speech with its script and to find where words begin and end. It is not an engine: it has no port, needs no running engine and shares only the libraries in its folder with them. One process handles one request and ends.

```powershell
bin/engines/speech-check.exe --request C:\work\request.json
```

The program reads Qwen3-ASR and Qwen3-ForcedAligner models as single-file GGUFs. Every recording is recognized first; then the recognition model is unloaded and the alignment model loaded, so only one of them takes memory at a time. To cancel, end the process. It also ends when the process named in `TTS_STUDIO_PARENT_PID` does.

## Request

A UTF-8 JSON file:

```json
{
  "protocol": 1,
  "asr_model": "C:/studio/models/asr.gguf",
  "align_model": "C:/studio/models/aligner.gguf",
  "device": "auto",
  "threads": 8,
  "items": [
    {"id": "1", "path": "C:/work/1.wav", "text": "The text to align.", "language": "en"}
  ]
}
```

| Field | Meaning |
|---|---|
| `device` | `auto` (default), `cuda:0`, `cuda:1` or `cpu`, as for the engines. |
| `threads` | CPU threads, 1 to 64; 8 when absent. |
| `items[].id` | Any text, unique in the request. |
| `items[].path` | A WAV file. |
| `items[].text` | The original text to align. When it is empty, its alignment has no words. |
| `items[].language` | Optional language code, such as `zh`, `ja` or `en`. It only decides how the text is split into words; without it the recognized language counts. The recognition always detects the language itself. |

Unknown fields are ignored.

## Events

Standard output carries one JSON object per line in UTF-8, flushed line by line. Logs go to standard error only.

| `event` | Fields |
|---|---|
| `start` | `protocol` and `device`, the device in use. When `auto` uses the CPU although the computer has an NVIDIA GPU, `fallback` holds the reason as `code` and `message`. |
| `stage` | `stage` is `recognize` or `align`, `total` the number of recordings. Sent when the model of the stage starts to load. |
| `recognized` | `id`, `text`, and `language` as a code; both are empty for a recording without speech. |
| `aligned` | `id`, `source` and `words`. `source` is `text` for the original text and `heard` for the recognized one; each is aligned once. A word has `word`, `start` and `end` in seconds; punctuation is left out. |
| `item_error` | `id`, `stage`, `code` and `message`. The other recordings go on. A recording that cannot be used is reported once and not aligned; after another recognition error only the original text is aligned. |
| `done` | The request is finished; the exit code is 0. |
| `error` | `code` and `message`. The request has failed; the exit code is not 0. |

| `code` | Meaning |
|---|---|
| `bad_request` | The request file cannot be read or has invalid values. |
| `model_missing` | A model file does not exist. |
| `model_invalid` | A model file is damaged or of another kind. |
| `audio_invalid` | The recording cannot be read, is not a WAV file, is empty or lasts longer than 115 seconds, the limit of the models. |
| `out_of_memory` | The GPU or the computer has not enough memory. |
| `device_unavailable` | The GPU cannot be used: none, no driver, or the driver or the GPU is too old. |
| `library_missing`, `library_mismatch` | A library file beside the program is missing, or is damaged or of another build. The message ends with its name. |
| `internal` | Any other failure. |

`fallback` uses `device_unavailable`, `library_missing` and `library_mismatch`.
