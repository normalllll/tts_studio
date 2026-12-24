# TTS Studio

[简体中文](README_zh.md)

TTS Studio is a Windows application that reads text aloud with a LoRA model you trained, or from reference audio alone (zero-shot). Everything runs on your own computer.

## Getting started

1. **Unzip.** Open the [release page](https://github.com/normalllll/tts_studio/releases). With an NVIDIA graphics card (RTX 20 series, GTX 16 series or newer) download the file with `cuda` in its name; for any other computer take the one with `cpu`, which is much slower. Unzip it to a folder you can write to; do not open the program inside the zip file.
2. **Open.** Double-click `tts_studio.exe`. If Windows shows a blue warning, choose "More info", then "Run anyway". The first time, a guide opens by itself.
3. **Base model.** Pick a model and click "Download and install". A LoRA model needs the base model it was trained on; if you are not sure which, click "Read the base model from a LoRA folder". A model has several gigabytes. You can pause the download, and it continues after you close and reopen the program.

   ![Step 1 of the guide: choose and install a base model](docs/images/first-voice-model.png)

4. **LoRA model / Reference audio.** Choose one of the two; you can switch at any time:
   - **LoRA model:** click "Import LoRA folder", pick the output folder of the training and tick the checkpoint to use, or click "Import LoRA file (.zip / .safetensors / .bin / .pt)". IndexTTS condition vectors are imported here too; with a LoRA or condition vector, IndexTTS still needs reference audio.
   - **Reference audio (zero-shot):** click "Import reference audio", pick clear audio of 3 to 15 seconds with one speaker and click "Import". MP3, M4A, WAV, FLAC and OGG all work, and you can drop the file into the window; from longer audio you choose a part. A reference text gives a closer match; leave it empty to synthesize another language.
5. **Listen.** Click "Generate and listen". The first time the model has to load, so give it a moment; after that it is faster.

   ![Step 3 of the guide: the sentence was spoken and can be played again](docs/images/first-voice-listen.png)

Once it is generated, click "Done" to go to the Synthesis page and use your own text.

If something fails, the window says why and shows buttons for what to do next, such as "Download", "Choose an existing file" or "Retry". If you skipped the guide, "Getting started" in Settings opens it again.

## Download and requirements

Get the files from the GitHub [release page](https://github.com/normalllll/tts_studio/releases).

| File | Use it for |
|---|---|
| `tts-studio-<version>-windows-x64-cuda.zip` | The application with NVIDIA GPU engines. Pick this if you have a supported NVIDIA GPU. |
| `tts-studio-<version>-windows-x64-cpu.zip` | The application with CPU-only engines. Much slower, works on any machine. |
| `tts-studio-convert-<version>-windows-x64.zip` | The model converter alone, for converting your own weights on another Windows machine. The application packages already contain it in `tool/convert/`. |
| `tts-studio-convert-<version>-linux-x64.tar.gz` | The model converter for Linux x64, for example on a machine where you train LoRAs. |

- Windows 10 or 11, x64.
- CUDA package: an NVIDIA GPU of compute capability 7.5 or newer (GeForce RTX 20 series, GTX 16 series, or newer) with driver 580 or newer. The package carries the CUDA runtime libraries; no CUDA Toolkit is needed.
- CPU package: a processor with AVX2.
- Free disk space for the models: about 5 to 8 GB each, and up to twice that while an Irodori-TTS model is being installed. The Models page shows the amounts.

The programs are not code-signed, so Windows SmartScreen may warn when you first start them.

## What the application does

- **Synthesis:** choose an engine, enter text, adjust parameters. Results are saved as WAV plus a JSON record with the engine, all parameters and the engine's metadata (such as the actual seed), and can be replayed, inspected and reused.
- **Parameters:** each engine declares its parameters, so the UI always matches the engine. Parameters can be saved as presets per engine.
- **Engines:** Qwen3-TTS, IndexTTS 2.5, Irodori-TTS v4 and Irodori-TTS v5 are included. "Generate" loads the engine it needs. Studio can also connect to a service that is already running. The number of engines running at once is limited (default 1). With "Start on request", a gateway request starts a stopped engine.
- **Models:** base models are downloaded from ModelScope or Hugging Face, checked and installed; no Python is needed. A download can be paused and continues after a restart.
- **LoRA / Reference audio:** LoRA models, condition vectors, speaker embeddings and reference audio are imported and managed here, to choose from when synthesizing. All four engines can synthesize from reference audio alone (zero-shot). The file format is in [docs/assets.md](docs/assets.md).
- **Dubbing:** a script is generated segment by segment with a LoRA model or reference audio for each role; listen, redo, and export one track with captions. A review points out recordings worth hearing; an optional model also checks their words. See [docs/dubbing.md](docs/dubbing.md).
- **Silence trimming:** an optional setting cuts leading and trailing silence from every result.
- **Cancel:** generation can be cancelled at any time.
- **History:** results from the application, the gateway and Jianying are listed together.
- **Jianying:** an injector adds a "read aloud with TTS Studio" entry to the Jianying timeline menu. The release packages do not include the injector, so the Jianying page is hidden.

The interface is available in English and Simplified Chinese; choose the language in Settings.

Engine-specific notes are in [docs/engines.md](docs/engines.md).

## Files and upgrades

The folder holding `tts_studio.exe` is the Studio folder. Your data lives beside the program:

| Path | Content |
|---|---|
| `user/settings.json` | Gateway, engine settings, presets, Jianying settings |
| `user/outputs/` | Generated audio: `<id>.wav` and `<id>.json` |
| `user/logs/` | Logs of exports from training projects |
| `library/` | LoRA models, condition vectors, speaker embeddings and reference audio |
| `models/` | GGUF models, and unfinished downloads in `.download/` |

To upgrade, unzip the new package over the old folder and keep `user/`, `library/` and `models/`. Everything else is replaced. Window position, appearance and the interface language are stored by the application itself, outside the Studio folder.

## Your own model files

A model you already have as a GGUF file is chosen under "Use a model file you have" on the Models page. To convert weights that the page does not offer, such as your own full fine-tune, use the [converter](tool/convert/README.md). It runs on the command line, also on Linux, and needs Python; only the IndexTTS and Irodori-TTS conversions need PyTorch as well, the Qwen3-TTS one does not.

## Scripts and agents

- `studio-mcp.exe` is an MCP server with which agents such as Claude Code and Codex list engines, start them and synthesize speech. The gateway itself is a plain HTTP API. See [docs/agents.md](docs/agents.md).
- `studio-server.exe` runs the gateway and the engines without a window, with the same settings. See [docs/headless.md](docs/headless.md).

## Build from source

[docs/building.md](docs/building.md) lists the prerequisites and the commands for building the application, the engines, the converter and the release packages.

## More documentation

- [Long-form dubbing](docs/dubbing.md)
- [Agents and the gateway](docs/agents.md)
- [Using Studio without the window](docs/headless.md)
- [Engines](docs/engines.md)
- [Engine protocol and plugin authoring](docs/engine-protocol.md)
- [Speech check program](docs/speech-check.md)
- [Asset format](docs/assets.md)
- [Code structure](docs/architecture.md)
- [Building](docs/building.md)
- [Releasing](docs/release.md)
