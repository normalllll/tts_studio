# Engine protocol

[简体中文](engine-protocol_zh.md)

An engine is a local HTTP service. Studio uses it to query status, fetch the parameter declarations and request synthesis. The engine can be written in any language and run inference any way it likes: a Rust program can implement the protocol itself, and a Python project can use `sdk/python/tts_studio_engine.py` from TTS Studio Tools (standard library only).

Protocol version: `1`.

## Plugin folder

Each engine is a folder inside the engine directory (by default `engines/`) with an `engine.json`:

```json
{
  "protocol": 1,
  "id": "my-engine",
  "name": "My Engine",
  "version": "0.1.0",
  "languages": ["en", "ja"],
  "description": {"en": "...", "zh": "..."},
  "homepage": "https://example.com",
  "launch": {
    "command": "uv",
    "args": ["run", "--project", "${setting.project_dir}", "--no-sync", "python", "${engine_dir}/adapter.py"],
    "cwd": "${setting.project_dir}",
    "env": {}
  },
  "startup_timeout_secs": 600,
  "setting_groups": [{"key": "model", "label": {"en": "Model"}}],
  "settings": [ /* parameter declarations, see below */ ]
}
```

- `id`: ASCII letters, digits, `-` and `_` only. Settings files and gateway requests refer to the engine by it.
- `languages`: optional list of lower-case ISO 639-1 codes of the languages the engine speaks. The gateway and the MCP server list it for every installed engine, running or not, so a caller can pick an engine before starting it.
- `launch`: the start command in managed mode. When absent, the engine can only be used as an external service. `command`, `args`, `cwd` and `env` may use these placeholders:

  | Placeholder | Value |
  |---|---|
  | `${engine_dir}` | The plugin folder |
  | `${studio_dir}` | The Studio folder |
  | `${sdk_dir}` | The plugin folder, which has to contain `tts_studio_engine.py`; without it the engine does not start and Studio asks for the file |
  | `${port}` | The port assigned to this run |
  | `${setting.<key>}` | The value of a launch setting |

  A relative `cwd` resolves against the Studio folder; when absent it is the plugin folder.
- `settings`: launch settings, edited on the Engines page before the engine starts. At start, Studio validates the values against these declarations, fills in defaults and passes them to the process.

A managed process gets these environment variables:

| Variable | Meaning |
|---|---|
| `TTS_STUDIO_PORT` | The port it must listen on (`127.0.0.1`) |
| `TTS_STUDIO_SETTINGS` | The launch settings as a JSON object |
| `TTS_STUDIO_ENGINE_DIR` | The plugin folder |
| `TTS_STUDIO_PARENT_PID` | The Studio process id; the engine should exit when Studio does |
| `PYTHONPATH` | The plugin folder first, if it contains `tts_studio_engine.py` |

On Windows a managed process is placed in a job object, so it and its children end when Studio exits. To stop an engine Studio calls `POST /shutdown` and then ends the whole process tree. stdout and stderr appear line by line in the engine log.

## HTTP interface

All JSON is UTF-8. On failure the engine returns a non-2xx status with the body `{"error": {"message": "..."}}`; the message is shown to the user unchanged, except when Studio recognizes a problem it can explain itself: a full GPU (`CUDA ... out of memory`), an outdated NVIDIA driver, or an asset trained on another base model. The engine's own text then stays in its log. Output lines are read for the same signs.

### `GET /health`

```json
{"status": "loading", "message": "Loading the Qwen3-TTS model"}
```

`status` is `loading`, `ready` or `failed`. While loading, `message` is shown in the interface. The service should start listening early and load the model in the background. Studio polls every 0.5 seconds and declares the start failed if the engine is not ready within `startup_timeout_secs`. For an external service Studio checks the connection every 5 seconds once it is ready.

### `GET /describe`

Called only after the engine is ready; returns the declaration of the synthesis parameters:

```json
{
  "protocol": 1,
  "name": "Qwen3-TTS",
  "model": "qwen3-tts-12hz-1.7b-base",
  "max_text_chars": 5000,
  "groups": [{"key": "speaker", "label": {"en": "LoRA / Reference audio", "zh": "LoRA / 参考音频"}}],
  "params": [ /* parameter declarations */ ]
}
```

`model` is the identifier of the loaded base model, the same one the engine compares with an asset's `model` ([asset format](assets.md#base-model-identifiers)). Studio uses it to leave assets trained for another model out of the choices for this engine; omit it when the engine has no base-model notion. The optional `weight_precision` (`bf16`, `f16`, ...) is the precision the weights are loaded in; Studio shows it, which helps when a setting leaves the choice to the engine.

The declarations may depend on the loaded model or on files on disk, for example by leaving out a parameter whose optional dependency is missing. Studio reads them once when the engine becomes ready, and again when the user presses "Refresh" in the parameter panel; the engine should rebuild the list each time.

### `POST /synthesize`

```json
{"text": "Text to synthesize", "params": {"mode": "clone", "seed": null}, "request_id": "9f2c..."}
```

`params` has been validated by Studio against the declarations and completed, so it contains every declared key. `request_id` is used by `POST /cancel`. The response is `audio/wav` (16-bit PCM recommended). The engine may attach a pure-ASCII JSON object in the `X-TTS-Metadata` response header (escape non-ASCII characters as `\u`); it is stored with the result and listed when the parameters are expanded. These keys have a place in the interface:

| Key | Shown as |
|---|---|
| `seed` | "Seed" in the result's info row; can be fixed when reusing the result |
| `summary` | A short status at the end of the info row, such as a quality-check verdict |
| `warning` | A warning line below the text, for results that are usable but flawed |

Studio sends one synthesis request at a time to each engine; the others wait in Studio, at most 16 of them.

### `POST /cancel`

Optional, but engines with long syntheses should implement it. The body is `{"request_id": "..."}` and the response `{"cancelled": true}`, or `false` for an unknown request. A cancelled synthesis request should end quickly with 409 and the body `{"error": {"message": "cancelled", "code": "cancelled"}}`. A cancellation can arrive before its synthesis request, so the engine should remember it.

Studio sends a cancellation when the user cancels, when the caller disconnects, and when the run the request belongs to ends (stop, restart, an external service disconnecting). Studio does not send the next request before the engine has answered the previous one; an engine without `/cancel` finishes the current request first.

### `POST /shutdown`

Optional. On receipt the engine releases its resources and exits. Studio ends the process as soon as it has the response, so remove temporary files before answering.

## Parameter declarations

Launch settings and synthesis parameters use the same format:

```json
{
  "key": "guidance_scale",
  "type": "float",
  "default": 2.0,
  "min": 0, "max": 6, "step": 0.1,
  "label": {"en": "Guidance scale", "zh": "引导强度"},
  "comment": {"en": "Classifier-free guidance strength."},
  "group": "decoding",
  "advanced": true
}
```

| Field | Meaning |
|---|---|
| `type` | `int`, `float`, `bool`, `string`, `enum`, `file`, `directory`, `asset` |
| `default` | The default value; the interface can restore it in one click |
| `label`, `comment` | A string, or an object keyed by language tag. Provide `en`; other languages are optional. The interface shows its current language, then `en` |
| `group` | The `key` of an entry in `groups` / `setting_groups`; parameters without a group are shown first |
| `advanced` | Collapsed by default |
| `nullable` | `null` leaves the choice to the engine; the interface shows an "Auto" switch |
| `required` | The field cannot be empty while it is shown |
| `omit_when_hidden` | Default false. If true, hidden values are neither validated nor sent. `visible_when` supports `{"lora":{"not":""}}` and `{"$or":[{"lora":""},{"semantic_reference":true}]}`. |
| `visible_when` | `{"mode": "clone"}` or `{"mode": ["clone", "auto"]}`: shown and validated only when all conditions hold |

Additional fields per type:

| Type | Fields |
|---|---|
| `int`, `float` | `min`, `max`, `step`. A slider is shown when both `min` and `max` are given |
| `string` | `multiline`, `max_length`, `placeholder`, `suggestions` (a list of options; clicking one adds or removes it in a comma-separated value) |
| `enum` | `options`: `[{"value": ..., "label": ..., "comment": ..., "audio": ..., "visible_when": ...}]`. `value` may be `null` (together with `nullable`); `audio` is a local audio file that can be previewed; an option with `visible_when` is offered only when the condition holds, and choosing it otherwise is rejected. When a change invalidates the current option of another enum, the interface resets that enum to its default |
| `file` | `extensions`, `kind` (previewable when `"audio"`) |
| `asset` | `kinds` (the accepted asset kinds, required), `family` (engine family) |

When Studio validates values it drops undeclared keys and turns floats that hold whole numbers into integers.

### `asset`

```json
{"key": "lora", "type": "asset", "kinds": ["lora"], "family": "irodori_tts", "default": ""}
```

User files such as reference audio, LoRAs, condition vectors and embeddings reach the engine as assets; the format is in [asset format](assets.md). The value is the absolute path of an asset folder; an empty string or `null` means none selected. When `kinds` contains `reference`, the value may also be the absolute path of a WAV file. The interface lists the choices from the library by `kinds` and `family`.

Before sending to the engine, Studio checks every non-empty value of a shown field: the path exists, `asset.json` parses, `kind` is in `kinds` and `family` matches. The engine then reads `asset.json` itself to find its files and checks kind, family and base model; this is the only external structure an engine reads.

## Python SDK

The SDK is one file, `tts_studio_engine.py`, in `sdk/python/` of TTS Studio Tools; Studio does not include it. Copy it into the plugin folder, beside `engine.json`: an engine distributed with it does not need the tools.

```python
from tts_studio_engine import Audio, Engine, EngineError, cancel_hook, serve, float_param

class MyEngine(Engine):
    def load(self, settings, report):
        report("Loading weights")
        self.model = ...
        cancel_hook(self.model)   # check for cancellation before every forward pass

    def describe(self):
        return {"params": [float_param("speed", 1.0, min=0.5, max=2.0, label="Speed")]}

    def synthesize(self, text, params):
        if not text:
            raise EngineError("The text is empty")
        samples = self.model(text, speed=params["speed"])   # float or int16 numpy array
        return Audio(samples, 24000, {"seed": 42})

serve(MyEngine())
```

`serve` starts listening before it calls `load`, and runs synthesis requests one at a time. It implements `/cancel`: a queued request that is cancelled ends immediately, and a running one raises `Cancelled` at the next cancellation checkpoint and ends. There are two kinds of checkpoint: call `check_cancelled()` between steps, or use `cancel_hook(module)` so that a torch module checks before every forward pass (right for models that run one forward pass per token or diffusion step). An engine without checkpoints can be cancelled only before its request starts executing. To run an engine by hand outside Studio (external service mode), pass the port and launch settings with `--port 8000 --settings '{...}'`.

## Gateway

The gateway uses the same error format as above. It serves scripts and agents ([agents](agents.md) describes the public API: `/health`, `/engines`, `/assets`, `/engines/{id}/start`, `/engines/{id}/stop` and `/tts`) and the Jianying integration. Gateway and Jianying requests follow the rules in "Requests and engine runs" below.

- `POST /jianying/speak`: `{"text": "..."}` (1-1000 characters). Generates with the engine and parameters chosen on the Jianying page and returns `{"path": "...", "duration_ms": 1234}`. The file is written under `jianying/` in the output folder; Jianying projects keep referencing it and Studio never deletes it. When `save_history` is true the result is also written to the history.
- `POST /jianying/tasks`: `{"text": "...", "rank": 0, "count": 2}` returns `{"id": "..."}`. The injected bridge's context menu calls it on click. `rank` and `count` appear only when several timeline segments have the same text: `count` is the number of same-text segments the menu saw, and `rank` is the clicked segment's position in time order.
- `GET /jianying/tasks/next`: the plugin page claims the next task and receives `{"id", "text", "rank", "count"}`; 204 when no task arrives within 25 seconds. Tasks are claimed one at a time in click order; a click not claimed within 60 seconds is voided, so it never inserts audio long afterwards.
- `GET /jianying/tasks/{id}`: the task's `text`, `rank`, `count`, plus `state` (`pending`, `running`, `done` or `failed`) and `message`. Tasks are kept for an hour.
- `POST /jianying/tasks/{id}/result`: `{"ok": bool, "message": "..."}`. The plugin page reports the outcome and Studio logs it.
- `GET /jianying/plugin`: the plugin page. On the first click in an editor window the menu opens it in Jianying's plugin container (`PluginApplicationContainer`) and it stays open: within one Jianying run, only the first plugin page's plugin API calls are answered in time. The page claims tasks in a loop and completes each through the Jianying plugin API: on click it locks onto the target segment by its text (with several identical texts it uses `rank`/`count`, and refuses to insert if the counts do not match), and after generating it confirms that the draft did not change and the segment is still there, then adds the audio at the start of the segment in one undoable transaction.
- `GET/PUT /jianying/settings`: reads or changes the Jianying dubbing settings; request and response are `{"engine": id, "params": {...}, "save_history": bool}`.

## Requests and engine runs

Each start of an engine is a new "run". A request is bound to the engine's current run before it is queued, and its parameters are validated against that run's `describe`:

- Engine ready: bound at once.
- Engine starting: waits until it is ready, then binds; if the start fails, the request fails.
- Engine not running: if the engine has "Start on request" enabled, it is started and awaited; otherwise the request fails at once.
- When the bound run ends (stop, restart, crash, an external service disconnecting), queued and executing requests all fail and are not moved to the next run. A restart usually means the model or settings changed, so the same parameters may no longer be valid or may sound different; the caller retries if it wants to.

The number of engines running at once is limited by the setting (default 1; 0 means no limit). When the user starts an engine by hand and the limit would be exceeded, Studio stops other engines, idle ones first; if an engine to be stopped is in use, Studio asks the user first, because stopping cancels its requests. A start triggered by a request never stops other engines; when the limit would be exceeded, the request fails.
