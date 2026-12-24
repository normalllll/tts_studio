# Building

[简体中文](building_zh.md)

This page builds TTS Studio on Windows x64 from source. Release packages are produced by `tool/package.ps1`, described below.

## Prerequisites

| Tool | Version |
|---|---|
| Flutter | 3.50.2, with Windows desktop support |
| Rust | The toolchain pinned in `rust/rust-toolchain.toml` (1.99.1); `rustup` fetches it. Targets: `x86_64-pc-windows-msvc`. |
| Visual Studio | The "Desktop development with C++" workload, including CMake and Ninja |
| PowerShell | 7 or newer |
| Git | With submodule support |
| CUDA Toolkit | 13, only for CUDA engines; `CUDA_PATH` points at it, or pass `-CudaRoot` |
| Python | 3.10 or newer, for `tool/package.ps1` and the converter |

Run the engine and packaging scripts from a Visual Studio Developer PowerShell (`Launch-VsDevShell.ps1 -Arch amd64 -HostArch amd64`) so the MSVC tools are on `PATH`.

## Get the source

```
git clone --recursive <repository URL>
```

or run `git submodule update --init` after cloning. The submodule `third_party/audio.cpp` holds the inference code the engines are built from. Its URL is relative, so it is fetched from the same account and with the same kind of URL (HTTPS or SSH) that you cloned this repository with.

## Build the application

```powershell
flutter pub get
flutter build windows --debug
```

`hook/build.dart` builds the Rust crate in `rust/` through the flutter_rust_bridge native-assets hook as part of the Flutter build. `flutter run -d windows` works the same way.

The Studio folder is found from the executable's folder when that folder contains `engines/`. A build output does not, so a development run falls back to the current directory: start it from the repository root, or set `TTS_STUDIO_DIR`.

`studio-server` and `studio-mcp` are plain Cargo binaries and do not need Flutter:

```powershell
cargo build --release --manifest-path rust/Cargo.toml --bin studio-server --bin studio-mcp
```

The programs are written to `rust/target/release/`. Both use the Studio folder rules above, so run them from the repository root during development, or pass `--studio-dir`.

## Checks

```powershell
python tool/check.py
```

`tool/check.py` picks the checks from the files you changed (commits since the merge base with the upstream branch, staged and unstaged edits, and untracked files) and runs them. CI uses the same rules. `--plan` prints the plan without running it, `--only <group,...>` runs the named groups and `--all` runs every group.

| Group | Triggered by | Runs |
|---|---|---|
| `bridge` | `rust/src/api/`, the generated bridge files, `flutter_rust_bridge.yaml`, `pubspec.yaml` | `flutter_rust_bridge_codegen generate`, then fails if the generated files differ. Also runs `rust` and `flutter`. |
| `rust` | `rust/`, engine `engine.json` and `params.json` manifests | `cargo fmt --check`, `cargo clippy -D warnings`, `cargo test` |
| `flutter` | `lib/`, `test/`, `assets/`, `hook/`, `windows/`, `pubspec.yaml` and the analysis and build configuration | `flutter analyze` and `flutter test`; the translations are regenerated and compared first when `lib/intl/` changed |
| `converter` | `tool/convert/` except `build.py` | `py_compile` and `convert.py --help`; needs no compiler or submodule |
| `converter-native` | `tool/convert/build.py`, `.gitmodules`, `third_party/audio.cpp` | builds the native writer and smoke-tests it. Also runs `converter`. |
| `engines` | engine sources, `engines/CMakeLists.txt`, `engines/build.ps1`, `engines/common/`, `engines/audio-cpp.ps1`, `tool/msvc.ps1`, `.gitmodules`, `third_party/audio.cpp` | CPU build of the engine programs (Windows only) |
| `docs` | `*.md` | `tool/ci/check_doc_pairs.py` |
| `sdk` | `sdk/` | `py_compile` over the SDK sources |
| `icons` | `tool/icon_font/`, `tool/generate_ui_icons.py` | `py_compile` of `tool/generate_ui_icons.py`, then the icon font generator's tests, with the interpreter in `tool/icon_font/.venv`; skipped when that environment does not exist |
| `package` | `tool/package.ps1` | nothing locally; verified by the release workflow |

A change to the check script, either workflow or the CI actions, or to a file that no rule covers, runs every group. Dart tests use a mock bridge, so the Rust library is not built for them unless Rust or `hook/` changed. If the changed files cannot be determined (no upstream branch and no `origin/main`, or shallow history), every group runs. Engine builds reuse `build/<engine>/` and `build/soxr/`, so unchanged sources are not compiled again.

### Local audio acceptance

`rust/examples/speech-check.rs` stands in for the program that recognizes speech, so `cargo test` covers the review without any model. To compare the review with annotated recordings, set `TTS_STUDIO_QUALITY_SAMPLES` to a folder of them, described in `rust/src/quality/tests.rs`, and run `cargo test --manifest-path rust/Cargo.toml --lib -- --ignored agrees_with_annotated_recordings --nocapture`. It fails below its limits; `TTS_STUDIO_QUALITY_REPORT` names a file for the list of differences.

For real synthesis timings, build the Qwen3-TTS engine and provide its default model. Substitute two LoRA directories, a reference WAV and its reference text below. Use a new output directory for each run.

```powershell
cargo build --release --locked --manifest-path rust/Cargo.toml --bin studio-server --bin studio-mcp
python tool/studio_benchmark.py VOICE_A VOICE_B REFERENCE.wav "TRANSCRIPT" --release --schedule --repeat 3 --output build/acceptance
```

The benchmark uses isolated local gateway settings. `--schedule` starts both alternating and grouped queues with the same active LoRA, checks seeds and WAVs by script position, and reports first response, total time and audio seconds per wall second. In `metrics.json`, `activate_ms` measures engine activation, not the full request. `gpu.csv` samples the whole device. Add `--irodori` to test installed v4/v5 or `--irodori-binary PATH` to test a candidate without replacing the installation.

## Generated code

Generated files are committed. Regenerate them after changing the inputs, and do not edit them by hand.

| Input | Output | Command |
|---|---|---|
| Rust API in `rust/src/api` | `lib/src/rust` and the Rust glue | `flutter_rust_bridge_codegen generate` (configured by `flutter_rust_bridge.yaml`) |
| Riverpod annotations | `*.g.dart` | `dart run build_runner build --delete-conflicting-outputs` |
| `lib/intl/*.i18n.yaml` | `lib/intl/translations*.g.dart` | `dart run slang` |

`flutter_rust_bridge_codegen` must match the `flutter_rust_bridge` version in `pubspec.yaml`.

## Translations

The interface strings are in `lib/intl/en.i18n.yaml` (the base language) and `lib/intl/zh_CN.i18n.yaml`, generated with [slang](https://pub.dev/packages/slang) as configured in `build.yaml`. To add a string:

1. Add the key to `lib/intl/en.i18n.yaml`, grouped with the screen that uses it.
2. Add the same key to `lib/intl/zh_CN.i18n.yaml`.
3. Run `dart run slang`.
4. Use it as `t.group.key` in Dart. Parameters in a string are written `$name` and passed as named arguments.
5. Run `dart run slang analyze --full`; it reports missing and unused keys.

A missing translation falls back to English. Engine names, descriptions and parameter labels come from each engine's `engine.json` and `params.json`, which carry text per language; `en` is required there and other languages are optional. Messages from the Rust core, the gateway and the engines are English only.

## Build the engines

`engines/build.ps1` builds the programs `qwen3tts`, `indextts` and `irodori` (which also runs `irodori-v5`) and the libraries they share: ggml with its CPU and CUDA backends, cuBLAS and libsoxr. It uses CMake and Ninja against the `third_party/audio.cpp` submodule and installs everything into `bin/engines/`.

```powershell
./engines/build.ps1
./engines/build.ps1 -Cuda
./engines/build.ps1 -Cuda -CudaArchitectures "75;80;86;89;120" -InstallDir D:\out\engines
```

The programs accept only the library files of their own build: `engines/common/library_list.cmake` compiles the size and the PE header fields of every file into them, and `engines/common/libraries.cpp` compares them before loading anything. Replace the whole folder, never single files. `<program>.exe --check-libraries` verifies the files and prints `cuda` or `cpu`.

A CUDA build also runs on the CPU. Without `ggml-cuda.dll`, `cublas64_13.dll` and `cublasLt64_13.dll` its folder is the CPU version.

| Option | Meaning |
|---|---|
| `-Cuda` | Build the NVIDIA CUDA backend. Uses the toolkit in `CUDA_PATH` or `-CudaRoot`. |
| `-CudaArchitectures` | CUDA architectures to compile for, as a CMake list. The default `native` targets the GPU in the build machine. |
| `-CudaRoot` | CUDA Toolkit root, the folder that contains `bin/nvcc.exe`. |
| `-InstallDir` | Install folder. Defaults to `bin/engines` under the repository. |
| `-PortableCpu` | Build the CPU kernels for generic x86-64 with AVX2 instead of for the build machine, so the binaries run on other machines. |
| `-Jobs` | Parallel build jobs. |
| `-AudioCppDir` | Build from another audio.cpp tree instead of the submodule. |

If the submodule is checked out at a different commit than the repository records, the script builds it as it is and warns.

## Build the model converter

`python tool/convert/build.py tool/convert` builds the native `audiocpp_gguf` writer (needs CMake, Ninja and a C++17 compiler; on Windows it finds Visual Studio itself) next to `convert.py`. Usage is in [tool/convert/README.md](../tool/convert/README.md).

## Release packages

```powershell
./tool/package.ps1 -Variant cpu
./tool/package.ps1 -Variant all
```

The script builds the application, `studio-server`, `studio-mcp`, the engine programs and the converter, copies the MSVC runtime beside every executable, checks with `dumpbin` that every dependency is in the package (only Windows system libraries and the NVIDIA driver may be missing), lets the engine programs verify their libraries, and writes these archives to `build/package/`:

- `tts-studio-<version>-windows-x64-cpu.zip`
- `tts-studio-<version>-windows-x64-cuda.zip` (`-Variant all`)
- `tts-studio-convert-<version>-windows-x64.zip`

Options include `-Version` (default: from `pubspec.yaml`), `-OutDir`, `-CudaArchitectures` (default `75;80;86;89;120`), `-CudaRoot`, `-Jobs`, `-Python` and `-KeepStaging`. Engines are built with `-PortableCpu`. `-Variant all` needs the CUDA Toolkit and makes both packages from one build; they differ only by the three CUDA files. Compiling the CUDA kernels takes most of its time. CI runs the same script; see [release.md](release.md).

## Jianying injector

The Jianying integration needs a native injector from the separate JianyingTtsBridge project. `rust/build.rs` looks for `JianyingTtsBridge.dll` and `JianyingPluginHost.lib` in `JIANYING_NATIVE_DIR`, by default `build/native/x64/Release` inside a `JianyingTtsBridge` folder two levels above this repository. Build that project first:

```powershell
../../JianyingTtsBridge/build.ps1 -Configuration Release
```

Without those two files the build still succeeds; the injector is disabled and the Jianying page shows it as unavailable. `tool/package.ps1` always builds without the injector.
