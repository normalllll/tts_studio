# Code structure

[简体中文](architecture_zh.md)

Studio has three layers: the Flutter interface, a Rust core that runs inside the application process (called through flutter_rust_bridge), and the engines, which run as separate processes. The interface never talks to engines directly. All engine communication, validation and file writing happens in the Rust core, so the interface, the gateway, the MCP server and Jianying get the same behavior.

The same Rust core also builds into two programs without a window: `studio-server` runs the gateway and engines headless, and `studio-mcp` is an MCP server that is a client of the gateway ([agents](agents.md)).

## Studio folder

The Studio folder holds `engines/`, `bin/` (engine programs), `sdk/`, and the user data: `user/` (settings, outputs and export logs), `library/` (assets) and `models/` (with unfinished downloads in `.download/`). It is decided once per process: the `--studio-dir` argument of `studio-server` and `studio-mcp`, else the `TTS_STUDIO_DIR` environment variable, else the folder of the executable if it contains `engines/`, else the current directory. A packaged build matches on its executable; a development build, whose executable is elsewhere, uses the current directory. Relative paths in the settings resolve against this folder.

## Rust core (`rust/src`)

| Module | Responsibility |
|---|---|
| `api/` | The flutter_rust_bridge source interface. Data without a fixed shape (parameter declarations, parameter values, the settings document) crosses as JSON strings; state snapshots use plain structs and enums |
| `engine/spec.rs` | Types of parameter declarations, and validating values and filling defaults against them |
| `engine/manifest.rs` | Scans and validates `engine.json` |
| `engine/process.rs` | Managed processes: placeholder substitution, environment, log forwarding, the Windows job object |
| `engine/mod.rs` | Engine registry and lifecycle, the limit on running engines, health checks, a single-concurrency synthesis queue per engine, and request cancellation |
| `audio.rs` | Post-processing of engine output: silence trimming, applied before a result reaches any entry point |
| `assets.rs` | The [asset library](assets.md): parsing `asset.json`, filtering, validating parameter values, importing and deleting |
| `bases.rs` | The base models that LoRAs and other assets belong to, and how configurations and tensors identify them |
| `files.rs` | Reads and writes safetensors and reads GGUF headers |
| `models/` | Installing base models: the download list (`catalog.json`), segmented downloads that resume and switch sources, and conversion of the original Irodori weights. A model counts as installed when its file is in `models/` with a header that describes a complete model. The review model is listed separately: it consists of two files, counts as installed only with both, and belongs to no engine |
| `quality/` | The review of dubbing recordings. The sound is measured here; `bin/engines/speech-check.exe` recognizes and aligns the words in a process of its own that ends after each check, so its memory is free again. Texts are compared by reading with `readings.txt`, which `readings.py` makes from the Unihan and KANJIDIC2 data |
| `training/` | Finds and recognizes training results in a folder the user chose, converts PyTorch weights (`pytorch/`), imports them, and runs `export_lora.py` with the Python of a training project to extract a missing speaker embedding |
| `history.rs` | Result storage (WAV plus JSON) and the "synthesize and record" flow shared by every entry point |
| `gateway/` | The axum gateway: `/health`, `/engines`, `/assets`, `/engines/{id}/start` and `/stop`, `/tts`, and the Jianying endpoints `/jianying/*` |
| `injector.rs` | Calls JianyingPluginHost to inject the embedded bridge DLL into Jianying |
| `settings.rs` | The Studio folder and `user/settings.json`: atomic writes, with read-modify-write under a lock |
| `headless.rs` | What `studio-server` and `studio-mcp` use: serving the gateway and engines without the window |
| `logs.rs` | Log ring buffer and broadcast |
| `bin/studio-server.rs` | Headless server |
| `bin/studio-mcp.rs` | MCP server over stdio |

The download list pins each file by revision, size and SHA-256, and every source must serve the same bytes. Hashing is the final check of a download; a file gets its final name only afterwards. The PyTorch codec of Irodori-TTS is identified by its SHA-256 and read through `codec.json`, an index of its tensors written by `tool/convert/codec_index.py`, so its pickle is never interpreted. Conversion then runs `tool/convert/audiocpp_gguf.exe`.

Background tasks (the gateway, process monitors, stream forwarders) run on the core's own tokio runtime, independent of the lifetime of any single FRB call. Engine state carries a generation number, so a start or monitor task that finishes late cannot overwrite the state of a newer run.

A synthesis request is bound to a generation (rules in the [engine protocol](engine-protocol.md#requests-and-engine-runs)). Each request carries a `CancellationToken`: the interface cancels through `cancel_synthesis`, and gateway and Jianying requests are cancelled when the caller's future is dropped. The HTTP request to the engine runs in its own task and holds the engine's concurrency permit until the engine has really answered. When the caller cancels or the generation ends, that task sends `/cancel` to the engine while the caller gets its result immediately.

## Flutter interface (`lib/`)

Organized by feature. The state of each feature is in its `logic.dart` (Riverpod annotations with code generation):

| Directory | Content |
|---|---|
| `app/` | Entry shell, navigation, the window shell (frost_window's `FrostWindowHost` provides the custom title bar and background material; `window_placement.dart` stores window position and size) and global state (startup, gateway, logs, theme) |
| `engines/` | Dart models of the engine protocol (`models.dart`), engine state and the Engines page |
| `params/` | The form generated from parameter declarations. The Synthesis page, the Jianying page, engine launch settings and the Settings page share these widgets |
| `models/` | Installation state, the Models page and the model tile it shares with the guide |
| `training/` | The dialogs that import LoRA models and condition vectors and export from training projects |
| `guide/` | The guide from an empty Studio folder to the first synthesis; it takes the place of the Synthesis page |
| `library/` | The LoRA / Reference audio page, the reference audio dialog, dropping audio into the window, and asset list state; the asset drop-downs of parameter forms read it too |
| `synthesis/` | The synthesis draft (persisted), generation state and the Synthesis page |
| `production/` | Dubbing projects: the project file and segmentation (`script.dart`), unapplied edits (`draft.dart`), the choice of LoRA and reference audio (`voices.dart`), batches (`logic.dart`), audio processing and export (`audio.dart`), the review and its reports (`lab.dart`, `inspection.dart`) and the views |
| `history/` | History, the single global player, the waveform and result cards |
| `jianying/` | Injector status polling and the Jianying page |
| `settings/` | The settings document model, ordered saving and the Settings page |
| `logs/` | The log panel |
| `shared/` | Theme colors and shared widgets |
| `intl/` | Translations: `en.i18n.yaml` and `zh_CN.i18n.yaml` with the code generated from them by slang, and the stored language choice |

Every interface string comes from `lib/intl`. Known errors carry a code (`Problem` in `api/problem.rs`) that the interface translates in `shared/problem.dart`. Any other message is written to the log, and the interface shows general advice instead (`errorText`).

In a parameter-value JSON, a missing key means "use the default". Synthesis drafts and Jianying settings record only the keys that were changed while editing; "Restore default" clears those keys, after which they follow the default the engine currently declares.

Closing the window stops the engines and the gateway first, then closes the window.
