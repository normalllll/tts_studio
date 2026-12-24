[简体中文](unreleased_zh.md)

# Next version

## Training results

- LoRA files saved as `.bin`, `.pt` or `.pth` are imported directly, from a folder or a zip, without Python or PyTorch.
- For a Qwen3-TTS LoRA without its speaker embedding, Studio computes it with the installed base model. You only confirm the reference audio used for training; the training project's Python environment is no longer needed.

## Upgrading

- The engine programs are now together in `bin/engines/` and share one copy of the CUDA libraries, which makes the packages and the installed program much smaller.
- After extracting this version over an older one, delete the folders `bin/qwen3tts/`, `bin/indextts/` and `bin/irodori/`. Nothing uses them any more, and they take about 2 GB in the CUDA version. Settings, LoRA models, reference audio, history and models are not in them.
- To change from the CUDA package to the CPU package, delete `bin/engines/` before extracting, or the CUDA libraries of the old version remain there.
- Studio no longer contains Python. Converting models on the command line moved to TTS Studio Tools, a separate download, and there are no `tts-studio-convert-*` archives any more; installing models on the Models page is not affected. The `tool/` folder of an older version can be deleted.
- Studio no longer includes the SDK for Python engines. An engine of your own that uses it needs `tts_studio_engine.py`: copy it from `sdk/python/` in TTS Studio Tools to the engine's folder. If it is missing, the Engines page says where it goes. The `sdk/` folder of an older version can be deleted.
