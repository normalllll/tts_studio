# Using TTS Studio without the window

[简体中文](headless_zh.md)

This guide is for running TTS Studio only as a local HTTP service: unzip the package, set up the models once, start `studio-server.exe` and call the API from your own code. The window (`tts_studio.exe`) is never needed. The endpoints, parameters and error messages are in [agents.md](agents.md); this page covers installing, configuring and operating the server.

## What is in the package

Windows x64 only. Choose the CUDA package for an NVIDIA GPU, or the CPU package for any machine with AVX2 (see the [README](../README.md#download-and-requirements)).

| Path | Role for a headless setup |
|---|---|
| `studio-server.exe` | The server: the HTTP gateway plus the engines it starts. |
| `studio-mcp.exe` | MCP server for agents; not needed for plain HTTP use ([agents.md](agents.md)). |
| `engines/` | One folder per engine with its `engine.json` manifest. |
| `bin/` | The engine programs the manifests launch. |
| `models/` | Where the GGUF models go. Empty in the package. |
| `library/` | The asset library: LoRAs, reference audio ([assets.md](assets.md)). |
| `user/` | `settings.json` and the synthesis outputs. |
| `sdk/` | The Python SDK for writing your own engines; not needed to use the built-in ones. |
| `tool/convert/` | The model converter. |

`tts_studio.exe` and its DLLs and `data/` folder belong to the window and can be ignored.

## Set up the models

The engines load GGUF files. The easiest way to get them is the Models page of the window, on this or another machine; copy the files from its `models/` folder. Without the window, create them from the original weights with the converter in `tool/convert/`. Run it from the Studio folder so the output lands in `models/`; the command lines, the downloads each model needs and the Python requirements are in [tool/convert/README.md](../tool/convert/README.md).

Each engine reads this file by default (relative paths resolve against the Studio folder):

| Engine | Setting | Default file |
|---|---|---|
| `qwen3tts` | `base_model` | `models/qwen3-tts-12hz-1.7b-base.gguf` |
| `indextts` | `model` | `models/index-tts-2.5.gguf` |
| `irodori` | `model` | `models/irodori-tts-v4.1-small.gguf` |
| `irodori-v5` | `model` | `models/irodori-tts-v5-small.gguf` |

With these files in place no settings are needed: `user/settings.json` may be missing, and every engine starts with the defaults declared in its `engine.json`. Settings are needed to use other model files, another device or precision, a different port, or to let requests start engines on their own.

## Run the server

```powershell
.\studio-server.exe
.\studio-server.exe --studio-dir D:\TTS-Studio
```

The Studio folder is decided once per process: `--studio-dir`, else the `TTS_STUDIO_DIR` environment variable, else the folder of `studio-server.exe` if it contains `engines/`, else the current directory. It holds `engines/`, `bin/`, `models/`, `library/` and `user/`; relative paths in the settings resolve against it. The server prints the folder and the settings file it uses when it starts.

- The gateway starts on the configured host and port (default `127.0.0.1:9880`). If the settings file cannot be parsed, the server prints the error and exits instead of running on defaults. If the port is taken or reserved by Windows, the server names the address and exits as well; choose another `gateway.port`.
- Engines marked `auto_start` start with the server; the others start when you call `POST /engines/{id}/start`, or on a request when `start_on_demand` is set.
- Run it either with the window or headless, never both: they use the same port and the same settings file.
- Press Ctrl+C in its console, or close the console, to stop. The server then stops the engines and the gateway. A forced kill (`taskkill /F`, Task Manager) also ends the engines, because they run in a job object that closes with the server, but it skips the orderly shutdown.
- Logs go to the console only: the server's own lines and each engine's output, prefixed with `[engine id]`; warnings and errors go to standard error. There is no log file; redirect the output to keep one.

### Run it in the background

A console program has no service mode. To start it at logon, put a launcher next to `studio-server.exe`, for example `start-studio-server.cmd`:

```bat
@echo off
"%~dp0studio-server.exe" >> "%~dp0user\server.log" 2>&1
```

and register it with Task Scheduler:

```powershell
schtasks /Create /TN "TTS Studio Server" /SC ONLOGON /TR "\"D:\TTS-Studio\start-studio-server.cmd\""
schtasks /Run /TN "TTS Studio Server"
schtasks /End /TN "TTS Studio Server"
```

The task runs in your logon session with a console window; closing that window stops the server. `schtasks /End` is a forced stop (see above).

## Settings for headless use

`user/settings.json` is read once, when the server starts. Changes take effect after a restart. Fields you leave out use the defaults below, and a missing file means all defaults.

| Field | Default | Meaning |
|---|---|---|
| `gateway.host` | `"127.0.0.1"` | IP address the gateway listens on. Must be an IP address, not a name. Keep it on loopback (see [Security](#security)). |
| `gateway.port` | `9880` | TCP port. |
| `gateway.auto_start` | `true` | The window's switch for starting the gateway with it. `studio-server` always starts the gateway. |
| `max_running_engines` | `1` | How many engines may run at once; `0` is no limit. Engines share the GPU, so the default is one. Starting another engine over the limit is refused with an error naming the running ones; stop one first. |
| `model_source` | empty | Where the window downloads models first: `modelscope` or `huggingface`; empty tries the list in order. The server does not download. |
| `output_dir` | `"user/outputs"` | Where results recorded in the history are stored. |
| `asset_dir` | `"library"` | Root of the asset library. |
| `engine_dirs` | `["engines"]` | Folders scanned for engine manifests. |
| `trim_silence` | `false` | Cut quiet lead-in and tail from every result. |
| `engines.<id>` | none | Per-engine launch configuration, below. |

`output_dir` and `asset_dir` must not be empty; `gateway.host` must parse as an IP address. Relative paths resolve against the Studio folder.

Each entry of `engines` is keyed by the engine id:

| Field | Default | Meaning |
|---|---|---|
| `mode` | `"managed"` | `managed`: the server launches the engine from its manifest. `external`: the server connects to an engine that is already running at `url` and does not launch it. |
| `url` | `""` | Base URL of the engine in `external` mode, starting with `http://` or `https://`. |
| `auto_start` | `false` | Start the engine when the server starts. |
| `start_on_demand` | `false` | A `POST /tts` for this engine while it is stopped starts it and waits until it is ready. Without it that request fails with "engine ... is not running" and you must call `POST /engines/{id}/start` first. |
| `settings` | `{}` | Startup settings of the engine, below. |

`settings` holds values for the `settings` that the engine declares in its `engine.json`; keys you leave out take the declared default. The built-in engines declare:

| Key | Engines | Values |
|---|---|---|
| `model` / `base_model` | `model` for `indextts`, `irodori`, `irodori-v5`; `base_model` for `qwen3tts` | Path of the GGUF file. |
| `device` | all | `auto`, `cuda:0`, `cuda:1`, `cpu`. |
| `weight_precision` | all | `f32`, `bf16`, `f16`, `q8_0`, for `qwen3tts` also `auto`. The default is `auto` for `qwen3tts` (`bf16` where the GPU supports it, else `f16`) and `f32` for the others. |
| `compute_precision` | `qwen3tts` | `f32` (default) or `bf16`. FP32 is faster on CUDA; BF16 reproduces the BF16 activations of the PyTorch implementation exactly. |
| `tf32` | all | `true` or `false`; faster FP32 products on RTX 30 series and newer, with different sampled results. Applies to CUDA devices. |
| `threads` | all | CPU threads, 1 to 64, default 8. |

The values and their ranges are declared in `engines/<engine>/engine.json`; that file is the reference when it differs from this table. Memory use and speed depend on the precision: BF16 needs an RTX 30 series GPU or newer.

A typical setup for a CUDA machine, where requests start the engines they need and results have their silence trimmed:

```json
{
  "gateway": { "host": "127.0.0.1", "port": 9880 },
  "max_running_engines": 1,
  "trim_silence": true,
  "engines": {
    "qwen3tts": {
      "start_on_demand": true,
      "settings": { "device": "cuda:0", "weight_precision": "bf16" }
    },
    "irodori-v5": {
      "start_on_demand": true,
      "settings": { "model": "models/irodori-tts-v5-small.gguf", "device": "cuda:0", "weight_precision": "bf16" }
    }
  }
}
```

With `max_running_engines` at 1, a request that needs a second engine fails while the first one is running; stop it first, or raise the limit if the GPU memory allows.

The file also holds `presets` and `jianying`, which only the window uses; leave them out.

## Call the API

The API has no authentication and the default address is `http://127.0.0.1:9880`. A short session with `irodori-v5` (Windows, `cmd` quoting; use `curl.exe` in PowerShell):

```bat
curl -sS http://127.0.0.1:9880/health
curl -sS -X POST http://127.0.0.1:9880/engines/irodori-v5/start
curl -sS "http://127.0.0.1:9880/assets?engine=irodori-v5"
curl -sS -X POST http://127.0.0.1:9880/tts -H "Content-Type: application/json" -d "{\"engine\":\"irodori-v5\",\"text\":\"こんにちは。\",\"params\":{\"seed\":1}}" -o hello.wav -D headers.txt
curl -sS -X POST http://127.0.0.1:9880/engines/irodori-v5/stop
```

`start` returns when the engine is ready, which takes from seconds to minutes depending on the model. `hello.wav` is the audio; `headers.txt` holds `X-TTS-Metadata` with the parameters actually used.

The same in Python with the standard library, using the first `reference` asset:

```python
import json
import urllib.request

BASE = "http://127.0.0.1:9880"


def call(method, path, body=None):
    data = None if body is None else json.dumps(body).encode()
    request = urllib.request.Request(BASE + path, data=data, method=method,
                                     headers={"Content-Type": "application/json"})
    with urllib.request.urlopen(request, timeout=600) as response:
        return response.read(), response.headers


def call_json(method, path, body=None):
    return json.loads(call(method, path, body)[0])


print(call_json("GET", "/health"))
print(call_json("POST", "/engines/irodori-v5/start"))
assets = call_json("GET", "/assets?engine=irodori-v5")["assets"]
reference = next(a for a in assets if a["kind"] == "reference")
wav, headers = call("POST", "/tts", {
    "engine": "irodori-v5",
    "text": "こんにちは。",
    "params": {"seed": 1, "reference": reference["path"]},
})
with open("hello.wav", "wb") as out:
    out.write(wav)
print(json.loads(headers["X-TTS-Metadata"])["duration_secs"], "seconds")
print(call_json("POST", "/engines/irodori-v5/stop"))
```

A failed request returns a non-2xx status with a JSON body that names the fix. The complete endpoint list, parameters of each engine and error behaviour are in [agents.md](agents.md#gateway-api). Requests to one engine are processed one at a time; the rest wait in a queue.

## Assets

Without the window, put each asset folder into `library/` (the `asset_dir` setting) by hand: one subfolder per asset, holding `asset.json` and its files. The folder name is the asset id and may contain only ASCII letters, digits, `-` and `_`. The format, the kinds and how to write `asset.json` are in [assets.md](assets.md). `tool/convert/export_voice.py` writes a trained Qwen3 LoRA in this format.

`GET /assets` lists the assets with their `id`, `kind`, `name`, `base_model` and `path`. Pass `engine=<id>` for a running engine to get only the assets that it accepts. A request refers to an asset by that `path`: put it into the engine's asset parameter, for example `"params": {"reference": "<path>"}` or `"lora": "<path>"`. The parameters an engine takes, and the asset kinds each accepts, are in [agents.md](agents.md#loras-and-reference-audio). A `reference` parameter also accepts the absolute path of a WAV file.

Assets added while the server runs are listed by the next `GET /assets`, with no restart.

## Security

The gateway has no authentication and any program that can reach the port can start engines and synthesize. Keep `gateway.host` on `127.0.0.1`. If other machines must reach the API, put a reverse proxy that authenticates callers in front of it and let it connect to the loopback address; do not bind the gateway to `0.0.0.0` or to a public address.
