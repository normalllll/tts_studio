# Agents and the gateway

[简体中文](agents_zh.md)

Agents can use TTS Studio in two ways: through `studio-mcp`, an MCP server, or directly through the local HTTP gateway. `studio-mcp` is a thin client of the gateway, so both reach the same engines, asset library and settings.

## Renamed since 0.1.0

The old names are no longer accepted. Update scripts, prompts and notes that use them.

| Where | Old | New |
|---|---|---|
| Qwen3-TTS parameter, and the key in its metadata | `voice` | `lora`; the metadata holds `null` without a LoRA, no longer `"base"` |
| Asset `kind`, in `list_assets`, `GET /assets` and `asset.json` | `qwen3_voice` | `qwen3_lora` |
| Error code | `voice_mismatch` | `base_model_mismatch` |
| Parameter group of every engine | `voice` | `speaker` |

A synthesis request with a parameter the engine does not declare now fails, and the error lists the declared ones. Before, the parameter was ignored.

## MCP server

`studio-mcp.exe` sits in the Studio folder next to `tts_studio.exe`. It speaks MCP over stdio; the protocol uses stdout and all diagnostics go to stderr.

### Register it

Claude Code:

```
claude mcp add tts-studio -- "D:\TTS-Studio\studio-mcp.exe"
```

Codex, in `~/.codex/config.toml`:

```toml
[mcp_servers.tts-studio]
command = "D:\\TTS-Studio\\studio-mcp.exe"
```

Replace the path with your Studio folder. Other MCP clients need the same thing: a stdio server whose command is the path of `studio-mcp.exe`. The option `--studio-dir <folder>` selects another Studio folder; without it the folder is the one given by `TTS_STUDIO_DIR`, else the folder of the program if it contains `engines/`, else the current directory.

### What it does on start

1. It reads the gateway host and port from `user/settings.json` and asks `/health`.
2. If a gateway answers, it uses it. This is the case while the application or `studio-server` is running.
3. Otherwise it starts `studio-server.exe` from its own folder, hidden, and waits up to 30 seconds for the gateway. The server is tied to the `studio-mcp` process and is stopped when the MCP session ends.

The gateway port must be a fixed number. A port of 0 (any free port) makes `studio-mcp` exit with an error, because it could not find the gateway again. The default is 9880.

Only a limited number of engines run at the same time: `max_running_engines` in `user/settings.json`, 1 by default. Starting another engine over the limit is refused with an error that says which engines are running; stop one first.

Engines started through the MCP server keep running as long as the gateway does. When `studio-mcp` started the server itself, the engines stop when the session ends.

### Tools

A typical session:

1. `list_engines` shows what is installed and which engines are running.
2. `start_engine` loads one. Loading a model takes from seconds to minutes; progress notifications are sent every 10 seconds while it waits.
3. `list_engines` again lists the parameters of a running engine. `list_assets` lists LoRAs, reference audio and other assets.
4. `synthesize` writes a WAV file and returns its path.

| Tool | Input | Result |
|---|---|---|
| `list_engines` | none | One entry per installed engine: `id`, `name`, `languages` (the languages the engine speaks, as ISO 639-1 codes, whether or not it is running), `ready`, and `params`. A running engine also reports `model`, the base model it has loaded; assets with a different `base_model` do not work on it. See [Parameters](#parameters) for the fields of a parameter. `params` is `null` and `note` says to call `start_engine` for an engine that is not running, because the engine declares its parameters only once loaded. |
| `list_assets` | `engine` (optional), `kind` (optional) | The asset library: `id`, `kind`, `name`, `family`, `base_model`, `language`, `path`. With `engine`, only assets that running engine accepts. `kind` is one of the kinds in [assets.md](assets.md). |
| `start_engine` | `engine` | Waits until the engine is ready. Fails when the limit on running engines is reached; stop another engine with `stop_engine` first. |
| `stop_engine` | `engine` | Stops the engine. Stopping an engine that is not running does nothing. |
| `synthesize` | `text`, `engine` (optional), `params` (optional), `output_path` (optional), `record` (optional) | `path`, `duration_secs`, `sample_rate`, `engine`, `params` and `metadata`. `params` holds the validated request values after defaults are filled in; `null` means the engine chooses its default. `metadata` holds what the engine actually used, for example the seed. |

Details of `synthesize`:

- `engine` can be omitted when exactly one engine is running. With none or several running, the error lists the candidates.
- `params` are the keys declared by `list_engines` (see [Parameters](#parameters)); keys left out use their defaults, and undeclared keys are an error. An asset parameter takes the `path` of an asset from `list_assets`.
- `output_path` is a WAV file path, absolute or relative. A relative path resolves against the Studio folder and missing folders are created. By default the file is `user/outputs/mcp/<timestamp>.wav` in the Studio folder.
- `record: true` also stores the result in the Studio history.

Tool errors are returned as tool results with a message that names the fix: an unknown engine lists the installed ones, an engine that is not running points to `start_engine`, and an invalid parameter names the allowed range. A known problem also carries `structuredContent` `{"error": {"code": "...", "message": "..."}}` with a [code](#error-codes) from the gateway.

## LoRAs and reference audio

Reference audio, LoRAs, condition vectors and embeddings are library assets ([asset format](assets.md)). An engine takes them through `asset` parameters, and each parameter lists the asset `kinds` it accepts (and the `family` they must belong to). The parameter value is the asset's `path`.

| Engine | Asset parameters and the kinds they take |
|---|---|
| `qwen3tts` | `lora`: `qwen3_lora`; `reference`: `reference` |
| `indextts` | `reference`: `reference`; `gpt_condition`: `gpt_condition`; `s2mel_lora`: `s2mel_lora` |
| `irodori` | `lora`: `lora`; `speaker_embedding`: `speaker_embedding`; `reference`: `reference` |
| `irodori-v5` | `lora`: `lora`; `speaker_embedding`: `speaker_embedding`; `reference`: `reference`; `continuation`: `reference` |

- One speaker can exist as several assets of different kinds, each for a different engine: for example a `qwen3_lora` for Qwen3-TTS, a `lora` and a `speaker_embedding` for Irodori-TTS. They are separate entries in `list_assets`; pick the one whose `kind` the engine's parameter accepts.
- `language` is the language the asset speaks or was recorded in (see [asset format](assets.md) for the tags). Use it to choose an asset and compare it with the engine's `languages`. For a `qwen3_lora` it is also the default language: a request that leaves the `language` parameter empty speaks in it.
- `base_model` is the base model the asset was trained on. An asset that has one works only on an engine whose `model` is the same; an asset without one is not checked. `list_assets` with `engine` already leaves out assets for another model, so passing `engine` is the quickest way to get usable choices.
- A `reference` parameter also takes the absolute path of a WAV file instead of an asset.

## Parameters

Each entry of `params` (MCP) or `describe.params` (gateway) declares one parameter. Fields that do not apply to a parameter are omitted. The table lists the fields that matter to a caller; the rest (`group`, `advanced`, `step` and others) only lay out the Studio parameter panel and are described in [parameter declarations](engine-protocol.md#parameter-declarations).

| Field | Meaning |
|---|---|
| `key`, `type` | The name to pass in `params` and its type (`int`, `float`, `bool`, `string`, `enum`, `file`, `directory`, `asset`). |
| `label`, `description` | Text for people. The gateway returns `label` and `comment` as objects keyed by language tag; MCP returns one English string each. |
| `default` | The value used when the key is left out. |
| `min`, `max` | The allowed range of a number. |
| `options` | The allowed values of an `enum`, each with `value` and `label`. |
| `kinds`, `family` | For an `asset`: the accepted asset kinds and the engine family they must belong to. |
| `nullable` | `null` is a valid value and leaves the choice to the engine. |
| `visible_when` | The parameter applies only while every listed parameter holds one of the given values, for example `{"lora": ""}`. While it does not apply, the parameter is not required and an asset value is not checked. |
| `required` | Required only when visible. Hidden values are omitted if `omit_when_hidden` is true. |

Qwen3-TTS requires `reference` without `lora`. With a LoRA, only explicit `"semantic_reference":true` uses a reference. This also requires its transcript (asset text takes priority; send `ref_text` with a WAV). Do not use the target line. `metadata.mode` is `clone`, `icl`, `lora` or `lora_icl`.

## Gateway API

The gateway is started by the application (setting "Gateway", on by default) or by `studio-server` ([headless.md](headless.md)). It listens on `127.0.0.1:9880` by default and has no authentication, so keep the host on the loopback address. The host and port are in `user/settings.json` under `gateway`.

| Endpoint | Purpose |
|---|---|
| `GET /health` | `{"status": "ok", "version": "0.1.0"}` |
| `GET /engines` | `{"engines": [...]}`, one entry per installed engine: `id`, `name`, `version`, `languages` (`null` when the engine declares none), `ready`, and `describe` (the parameter declarations plus `model`; `null` unless the engine is ready). |
| `GET /assets?engine=<id>&kind=<kind>` | `{"assets": [...]}`. Both filters are optional. `engine` must be running; assets for another base model than its `model` are left out. |
| `POST /engines/{id}/start` | Starts the engine and waits until it is ready or has failed. `{"engine": "...", "ready": true}` |
| `POST /engines/{id}/stop` | Stops the engine. `{"engine": "...", "ready": false}` |
| `POST /tts` | Synthesizes speech and returns a WAV. |
| `/jianying/*` | Endpoints used by the Jianying integration; see [engine-protocol.md](engine-protocol.md#gateway). |

`POST /tts` takes a JSON body:

```json
{"engine": "qwen3tts", "text": "Hello.", "params": {"seed": 1}, "record": false}
```

`engine` and `text` are required. `params` is optional; the gateway validates it against the engine's declaration and fills in defaults; an undeclared parameter is an error. The response is `audio/wav`. The `X-TTS-Metadata` response header holds a JSON object (ASCII only) with the validated `params`, the engine's metadata (`engine`), `duration_secs` and `elapsed_secs`. With `record` true the result is also added to the history.

Requests for one engine are processed one at a time; the rest wait in a queue. If the client disconnects, the request is cancelled. If the engine is not running, the request fails unless the engine has "Start on request" enabled, in which case it is started first.

### Examples

curl:

```
curl http://127.0.0.1:9880/engines
curl -X POST http://127.0.0.1:9880/engines/qwen3tts/start
curl "http://127.0.0.1:9880/assets?engine=qwen3tts"
curl -X POST http://127.0.0.1:9880/tts -H "Content-Type: application/json" -d "{\"engine\":\"qwen3tts\",\"text\":\"Hello.\"}" -o hello.wav -D headers.txt
```

PowerShell:

```powershell
Invoke-RestMethod http://127.0.0.1:9880/engines
Invoke-RestMethod -Method Post http://127.0.0.1:9880/engines/qwen3tts/start
$body = @{ engine = 'qwen3tts'; text = 'Hello.' } | ConvertTo-Json
$response = Invoke-WebRequest -Method Post http://127.0.0.1:9880/tts -ContentType 'application/json' -Body $body -OutFile hello.wav -PassThru
$response.Headers['X-TTS-Metadata']
```

### Errors

Errors have a non-2xx status and a JSON body. Messages are in English. When `POST /engines/{id}/start` is refused because of the limit on running engines, `error` also has `code` `"engine_limit_reached"` and `detail`, the message without the advice to call the stop endpoint.

```json
{"error": {"message": "engine 'x' not found; available: qwen3tts, indextts"}}
```

| Status | Meaning |
|---|---|
| 400 | The request is malformed: invalid JSON, missing `engine` or `text`, or an unknown asset `kind`. |
| 404 | The engine id is not installed. The message lists the installed ids. |
| 409 | The request conflicts with the state: starting would exceed the limit on running engines, or `GET /assets` filtered by an engine that is not running. |
| 422 | The engine failed to start, or the synthesis failed: invalid parameters, the engine is not running and cannot be started on request, or the engine reported an error. The message says why. |
| 500 | An engine could not be stopped. |

#### Error codes

For a known problem `error` has a `code`, so a program need not read the message. A failure without a code is explained only by its message.

| Code | Meaning |
|---|---|
| `engine_limit_reached` | Starting the engine would exceed the limit on running engines. |
| `model_not_installed` | The model file the engine is set to does not exist. The engine process was not started. |
| `not_a_model`, `foreign_model`, `incomplete_model`, `wrong_engine`, `unusable_variant` | The model file exists, but the engine cannot load it. |
| `out_of_memory` | The GPU ran out of memory. |
| `driver_outdated` | The NVIDIA driver is older than the engine needs. With the device set to `auto` the engine starts on the CPU instead. |
| `gpu_unavailable` | The CUDA device chosen in the settings cannot be used. |
| `precision_unsupported` | The GPU does not support the chosen precision. |
| `base_model_mismatch` | A LoRA, condition vector or speaker embedding was trained on another base model than the loaded one. |
| `port_in_use` | The engine's local port was taken; start it again. |
| `engine_missing` | The engine's program file does not exist. |
| `engine_exited` | The engine process ended unexpectedly while starting or speaking. |
| `engine_timeout` | The engine did not become ready in time. |
| `engine_unreachable` | The engine is set to connect to a service elsewhere, which does not answer. |

```json
{"error": {"message": "the model is not installed: ...", "code": "model_not_installed"}}
```
