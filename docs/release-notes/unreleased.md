[简体中文](unreleased_zh.md)

# Next version

## Upgrading

- The engine programs are now together in `bin/engines/` and share one copy of the CUDA libraries, which makes the packages and the installed program much smaller.
- After extracting this version over an older one, delete the folders `bin/qwen3tts/`, `bin/indextts/` and `bin/irodori/`. Nothing uses them any more, and they take about 2 GB in the CUDA version. Settings, LoRA models, reference audio, history and models are not in them.
- To change from the CUDA package to the CPU package, delete `bin/engines/` before extracting, or the CUDA libraries of the old version remain there.
