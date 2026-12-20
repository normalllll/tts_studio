# TTS Studio

[简体中文](README_zh.md)

TTS Studio is a Windows desktop workbench for speech synthesis. Synthesis is done by pluggable local engines; Studio starts and monitors them, builds the parameter UI from what each engine declares, keeps a library of voices and LoRAs, and exposes everything through a local HTTP gateway and an MCP server so that scripts and AI agents can synthesize speech too.

- Four engines are included: Qwen3-TTS, IndexTTS 2.5, Irodori-TTS v4 and Irodori-TTS v5. All run locally on your GPU or CPU.
- The model files are not distributed. A converter turns the original weights into single-file GGUF models.
- The interface is available in English and Simplified Chinese.

## Requirements

- Windows 10 or 11, x64.
- CUDA package: an NVIDIA GPU of compute capability 7.5 or newer (GeForce RTX 20 series, GTX 16 series, or newer) and a driver recent enough for CUDA 13 (580 or newer). The package carries the CUDA runtime libraries; no CUDA Toolkit is needed.
- CPU package: a processor with AVX2.
- Model conversion needs Python 3.10 or newer with `torch` and `safetensors`, on Windows or Linux x64. See [tool/convert/README.md](tool/convert/README.md).

## Download

Get the files from the GitHub release page.

| File | Use it for |
|---|---|
| `tts-studio-<version>-windows-x64-cuda.zip` | The application with NVIDIA GPU engines. Pick this if you have a supported NVIDIA GPU. |
| `tts-studio-<version>-windows-x64-cpu.zip` | The application with CPU-only engines. Much slower, works on any machine. |
| `tts-studio-convert-<version>-windows-x64.zip` | The model converter alone, for converting on another Windows machine. The application packages already contain it in `tool/convert/`. |
| `tts-studio-convert-<version>-linux-x64.tar.gz` | The model converter for Linux x64, for example on a machine where you train LoRAs. |

## Convert models

Engines load GGUF files, which you create once from the original model weights:

```
python tool/convert/convert.py qwen3tts --source <Qwen3-TTS-12Hz-1.7B-Base directory>
```

The output goes to `models/` under the current directory, where the engines look by default. Run it from the Studio folder, or pass `--output`. The command lines for all four engines, the required downloads, and exporting a trained Qwen3 LoRA as a voice are in [tool/convert/README.md](tool/convert/README.md).

## First run

1. Unzip the package to any folder you can write to.
2. Start `tts_studio.exe`.
3. Open the Engines page, select an engine and set its model file under "Launch settings". The default is a file in `models/` named after the model, such as `models/qwen3-tts-12hz-1.7b-base.gguf`.
4. Start the engine, then synthesize on the Synthesis page. Voices, reference audio and LoRAs are imported on the Library page.

The folder holding `tts_studio.exe` is the Studio folder. Your data lives beside the program and is never written elsewhere:

| Path | Content |
|---|---|
| `user/settings.json` | Gateway, engine settings, presets, Jianying settings |
| `user/outputs/` | Generated audio: `<id>.wav` and `<id>.json` |
| `library/` | Asset library |
| `models/` | GGUF models |

To upgrade, unzip the new package over the old folder and keep `user/`, `library/` and `models/`. Everything else is replaced.

Window position, appearance and the interface language are stored by the application itself, outside the Studio folder. The language is chosen in Settings and follows the system by default.

The programs are not code-signed. Windows SmartScreen may warn when you first start `tts_studio.exe`, `studio-server.exe` or `studio-mcp.exe`; choose "More info", then "Run anyway".

## Use from agents

`studio-mcp.exe` is an MCP server that lets Claude Code, Codex and other agents list engines, start them and synthesize speech. The gateway is also a plain HTTP API. Registration, tools and examples are in [docs/agents.md](docs/agents.md).

## Headless server

`studio-server.exe` runs the gateway and the engines without a window. It reads the same `user/settings.json` as the application.

```powershell
.\studio-server.exe
.\studio-server.exe --studio-dir D:\TTS-Studio
```

- Without `--studio-dir`, the Studio folder is taken from the `TTS_STUDIO_DIR` environment variable, else the folder of the program if it contains `engines/`, else the current directory.
- The gateway always starts, on the configured host and port (default `127.0.0.1:9880`). If the port is taken, for example by the running application, the server exits. Only one of the two can run at a time.
- Engines start according to their "Start with Studio" and "Start on request" settings. Nobody can confirm a dialog, so a request that would exceed the limit on running engines fails.
- Logs go to the console. Ctrl+C, Ctrl+Break or closing the console stops the engines and the gateway.

Setting it up without the window (models, settings, running it in the background, calling the API) is in [docs/headless.md](docs/headless.md).

## Long-form dubbing

1. Choose an engine and voice in Synthesis. For Qwen3-TTS, enable Semantic reference and supply a clip and its literal transcript. The star on a result card saves the entire recording or a range as an independent library asset, optionally with a Qwen style preset.
2. In Dubbing, paste a script or use the synthesis draft. Preview independent sentences or grouped units: each row is one request, with slashes between captions. Choose a parent folder for the new project. Keep the entire generated folder and reopen `script.json`. Units snapshot the assigned settings; later changes in Synthesis do not modify them. Apply presets to multiple units at once.
3. Generate pending units or regenerate selected, unlocked ones. Grouping by voice only reorders independent Qwen jobs, not the script. Compare takes and lock the good ones. Before splitting a recording, review the cuts; enter manual boundaries in original seconds if uncertain. Qwen continuation is confined to one request. Pure LoRA units can also explicitly borrow the previous clean take (up to 8 s, same role, voice, strength and language) as a one-off semantic reference. This does not chain or replace a fixed reference.
4. Edit captions one per line. Sentence gaps are additional silence; a unit gap is added once, by default never after the last unit. Targets include pauses. Revise or regenerate if the tempo correction would be too large. Processed previews and exports require FFmpeg on PATH. Each export creates a new folder with a 48 kHz mono mix, numbered per-role unit and sentence WAVs and `mix.srt`. Without explicit cuts, boundaries use text weights and low-energy windows. Review them before delivery.

**Align captions to speech:** choose a local Whisper model in Review and LoRA training and click Check project. Timestamp-capable models suggest cuts for unlocked multi-caption takes without existing cuts or pending text edits. For takes up to 28 seconds within the text window, the worker aligns the script to decoder attention using dynamic time warping (DTW). Longer takes use matched ASR word times. It checks text coverage, order and nearby quiet gaps. Click a time to listen. Only Use caption cuts or Apply all confident cuts changes the timeline; both support undo. Enter uncertain or missing cuts manually in original seconds. Each take keeps its own cuts.

Issue times use word intervals if available and text proportions otherwise. Annotate a take as normal or abnormal; click again to clear. Labels are saved per project take. Select flagged units skips locked takes. Deselect anything you want to keep before regenerating.

**Optional review and training:** expand Review and LoRA training in Dubbing. Choose a Python executable with NumPy, SciPy, SoundFile and librosa. Offline transcription also needs Transformers, PyTorch and a local Whisper model. Pronunciation aliases are JSON, e.g. `{"TTS":"tee tee ess"}`. Check project takes or a WAV directory with matching TXT transcripts. Review flags and correct text before exporting. Pitch, noise, reverb and ASR differences are indications only. Selection keeps whole clips and dataset files refer to absolute source paths.

Speaker comparison and training use a local Qwen3-TTS checkout with its training dependencies (including PEFT, Accelerate and safetensors) and `models/Qwen3-TTS-12Hz-1.7B-Base`. Training also requires `models/Qwen3-TTS-Tokenizer-12Hz` and BF16-capable CUDA. Free inference memory first. Choose the folder with `train.jsonl` and `val.jsonl`. The worker uses `finetuning/prepare_data.py` and `finetuning/sft_12hz_lora.py`. Resume with an existing adapter; each run gets a new output directory. Compare `validation.json` with same-language and cross-language auditions in History before importing a checkpoint.

## What the application does

- **Synthesis:** choose an engine, enter text, adjust parameters. Results are saved as WAV plus a JSON record with the engine, all parameters and the engine's metadata (such as the actual seed), and can be replayed, inspected and reused.
- **Parameters:** each engine declares its parameters, so the UI always matches the engine. Parameters can be saved as presets per engine.
- **Engines:** Studio starts, stops and monitors engine processes, or connects to a service that is already running. The number of engines running at once is limited (default 1). With "Start on request", a gateway request starts a stopped engine.
- **Library:** reference audio, LoRAs, condition vectors, embeddings and voice packs are assets that parameters pick from the library. See [docs/assets.md](docs/assets.md).
- **Silence trimming:** an optional setting cuts leading and trailing silence from every result.
- **Cancel:** generation can be cancelled at any time.
- **History:** results from the application, the gateway and Jianying are listed together.
- **Jianying:** an injector adds a "read aloud with TTS Studio" entry to the Jianying timeline menu. The release packages do not include the injector and the Jianying page then reports it as unavailable.

Engine-specific notes are in [docs/engines.md](docs/engines.md).

## Build from source

[docs/building.md](docs/building.md) lists the prerequisites and the commands for building the application, the engines, the converter and the release packages.

## More documentation

- [Agents and the gateway](docs/agents.md)
- [Using Studio without the window](docs/headless.md)
- [Engines](docs/engines.md)
- [Engine protocol and plugin authoring](docs/engine-protocol.md)
- [Asset format](docs/assets.md)
- [Code structure](docs/architecture.md)
- [Building](docs/building.md)
- [Releasing](docs/release.md)
