# 构建

[English](building.md)

本页说明如何在 Windows x64 上从源码构建 TTS Studio。发布包由 `tool/package.ps1` 生成，见下文。

## 环境要求

| 工具 | 版本 |
|---|---|
| Flutter | 3.50.2，已启用 Windows 桌面支持 |
| Rust | `rust/rust-toolchain.toml` 固定的工具链（1.99.1），由 `rustup` 自动获取。目标：`x86_64-pc-windows-msvc` |
| Visual Studio | 「使用 C++ 的桌面开发」工作负载，包含 CMake 和 Ninja |
| PowerShell | 7 或更高版本 |
| Git | 需要支持子模块 |
| CUDA Toolkit | 13，仅构建 CUDA 引擎时需要；用 `CUDA_PATH` 指向它，或传 `-CudaRoot` |
| Python | 3.10 或更高版本，用于 `tool/package.ps1` 和转换工具 |

引擎和打包脚本要在 Visual Studio Developer PowerShell（`Launch-VsDevShell.ps1 -Arch amd64 -HostArch amd64`）里运行，这样 MSVC 工具才在 `PATH` 中。

## 获取源码

```
git clone --recursive <仓库地址>
```

或者克隆后执行 `git submodule update --init`。子模块 `third_party/audio.cpp` 是引擎使用的推理代码。它的地址是相对地址，所以会从克隆本仓库时的同一个账号、用同一种地址（HTTPS 或 SSH）拉取。

## 构建程序

```powershell
flutter pub get
flutter build windows --debug
```

`hook/build.dart` 在 Flutter 构建过程中通过 flutter_rust_bridge 的 native assets 钩子构建 `rust/` 里的 Rust crate。`flutter run -d windows` 同样如此。

当程序所在文件夹里有 `engines/` 时，Studio 文件夹取该文件夹。构建产物所在的文件夹没有它，所以开发时程序退回到当前目录：请在仓库根目录启动，或设置 `TTS_STUDIO_DIR`。

`studio-server` 和 `studio-mcp` 是普通的 Cargo 程序，不需要 Flutter：

```powershell
cargo build --release --manifest-path rust/Cargo.toml --bin studio-server --bin studio-mcp
```

程序输出在 `rust/target/release/`。它们遵循上面的 Studio 文件夹规则，所以开发时要在仓库根目录运行，或传 `--studio-dir`。

## 检查

```powershell
python tool/check.py
```

`tool/check.py` 根据你改动的文件（与上游分支合并基点之后的提交、已暂存和未暂存的修改、未跟踪的文件）选出需要的检查并运行。CI 使用同一套规则。`--plan` 只打印计划，`--only <group,...>` 运行指定的组，`--all` 运行所有组。

| 组 | 触发条件 | 运行内容 |
|---|---|---|
| `bridge` | `rust/src/api/`、生成的桥接文件、`flutter_rust_bridge.yaml`、`pubspec.yaml` | `flutter_rust_bridge_codegen generate`，生成文件与现有文件不同则失败。同时运行 `rust` 和 `flutter` |
| `rust` | `rust/`、引擎的 `engine.json` 和 `params.json` 清单 | `cargo fmt --check`、`cargo clippy -D warnings`、`cargo test` |
| `flutter` | `lib/`、`test/`、`assets/`、`hook/`、`windows/`、`pubspec.yaml` 及分析和构建配置 | `flutter analyze` 和 `flutter test`；`lib/intl/` 有改动时先重新生成翻译并比较 |
| `converter` | `tool/convert/`（`build.py` 除外） | `py_compile` 和 `convert.py --help`；不需要编译器和子模块 |
| `converter-native` | `tool/convert/build.py`、`.gitmodules`、`third_party/audio.cpp` | 构建原生写入器并做冒烟测试。同时运行 `converter` |
| `engines` | 引擎源码、`engines/CMakeLists.txt`、`engines/build.ps1`、`engines/common/`、`engines/audio-cpp.ps1`、`tool/msvc.ps1`、`.gitmodules`、`third_party/audio.cpp` | 对引擎程序做 CPU 构建（仅 Windows） |
| `docs` | `*.md` | `tool/ci/check_doc_pairs.py` |
| `sdk` | `sdk/` | 对 SDK 源码运行 `py_compile` |
| `icons` | `tool/icon_font/`、`tool/generate_ui_icons.py` | 对 `tool/generate_ui_icons.py` 运行 `py_compile`，然后用 `tool/icon_font/.venv` 里的解释器运行图标字体生成器的测试；该环境不存在时跳过 |
| `package` | `tool/package.ps1` | 本地不运行；由发布工作流验证 |

改动检查脚本、任一工作流或 CI actions，或没有任何规则覆盖的文件时，会运行所有组。Dart 测试使用模拟桥接，所以除非 Rust 或 `hook/` 有改动，否则不会为它们构建 Rust 库。无法确定改动的文件时（没有上游分支也没有 `origin/main`，或历史被截断），运行所有组。引擎构建复用 `build/<engine>/` 和 `build/soxr/`，没有变化的源码不会重新编译。

### 本地音频验收

`rust/examples/speech-check.rs` 代替识别语音的程序，所以 `cargo test` 不需要模型就能覆盖质检。要用标注过的音频核对质检结果，把 `TTS_STUDIO_QUALITY_SAMPLES` 设为存放它们的文件夹（格式见 `rust/src/quality/tests.rs`），再运行 `cargo test --manifest-path rust/Cargo.toml --lib -- --ignored agrees_with_annotated_recordings --nocapture`。低于限值时测试失败；`TTS_STUDIO_QUALITY_REPORT` 指定写出差异清单的文件。

要在本机比较实际合成速度，先构建 Qwen3-TTS 引擎并备好默认模型。替换以下命令中的两个 LoRA 目录、参考音频 WAV 和参考文本，每次使用新的输出目录。

```powershell
cargo build --release --locked --manifest-path rust/Cargo.toml --bin studio-server --bin studio-mcp
python tool/studio_benchmark.py VOICE_A VOICE_B REFERENCE.wav "TRANSCRIPT" --release --schedule --repeat 3 --output build/acceptance
```

测试使用独立的本地网关和设置。`--schedule` 以相同的初始 LoRA分别执行交替与分组队列，按脚本位置核对种子和 WAV，输出首句等待、总耗时和音频时长与耗时之比。`metrics.json` 中的 `activate_ms` 是引擎激活时间，不是完整请求耗时。`gpu.csv` 是整张显卡的采样。可加 `--irodori` 测试已安装的 v4/v5，或用 `--irodori-binary PATH` 测试候选可执行文件而不替换安装版本。

## 生成的代码

生成的文件都提交在仓库里。输入变化后需要重新生成，不要手动修改。

| 输入 | 输出 | 命令 |
|---|---|---|
| `rust/src/api` 中的 Rust 接口 | `lib/src/rust` 和 Rust 侧的胶水代码 | `flutter_rust_bridge_codegen generate`（配置在 `flutter_rust_bridge.yaml`） |
| Riverpod 注解 | `*.g.dart` | `dart run build_runner build --delete-conflicting-outputs` |
| `lib/intl/*.i18n.yaml` | `lib/intl/translations*.g.dart` | `dart run slang` |

`flutter_rust_bridge_codegen` 的版本必须与 `pubspec.yaml` 里的 `flutter_rust_bridge` 一致。

## 翻译

界面字符串在 `lib/intl/en.i18n.yaml`（基础语言）和 `lib/intl/zh_CN.i18n.yaml` 中，由 [slang](https://pub.dev/packages/slang) 生成，配置在 `build.yaml`。添加一条字符串：

1. 在 `lib/intl/en.i18n.yaml` 中加入键，放在使用它的界面所属的分组里。
2. 在 `lib/intl/zh_CN.i18n.yaml` 中加入同样的键。
3. 运行 `dart run slang`。
4. 在 Dart 中写成 `t.分组.键`。字符串里的参数写成 `$name`，以命名参数传入。
5. 运行 `dart run slang analyze --full`，它会报告缺失和未使用的键。

缺失的翻译回退到英文。引擎的名称、说明和参数标签来自各引擎的 `engine.json` 和 `params.json`，那里按语言给出文本，`en` 必填，其他语言可选。Rust 核心、网关和引擎的消息只有英文。

## 构建引擎

`engines/build.ps1` 构建 `qwen3tts`、`indextts`、`irodori`（也运行 `irodori-v5`）三个程序，以及它们共用的动态库：ggml 及其 CPU、CUDA 后端，cuBLAS 和 libsoxr。脚本用 CMake 和 Ninja 基于子模块 `third_party/audio.cpp` 构建，全部安装到 `bin/engines/`。

```powershell
./engines/build.ps1
./engines/build.ps1 -Cuda
./engines/build.ps1 -Cuda -CudaArchitectures "75;80;86;89;120" -InstallDir D:\out\engines
```

程序只接受同一次构建的动态库：`engines/common/library_list.cmake` 把每个文件的大小和 PE 头字段编译进程序，`engines/common/libraries.cpp` 在加载前逐一比对。更新时要替换整个文件夹，不能只换个别文件。`<程序>.exe --check-libraries` 校验这些文件，并输出 `cuda` 或 `cpu`。

CUDA 构建也能用 CPU 运行。去掉 `ggml-cuda.dll`、`cublas64_13.dll` 和 `cublasLt64_13.dll` 后，这个文件夹就是 CPU 版。

| 选项 | 含义 |
|---|---|
| `-Cuda` | 构建 NVIDIA CUDA 后端。使用 `CUDA_PATH` 或 `-CudaRoot` 指向的工具包。 |
| `-CudaArchitectures` | 要编译的 CUDA 架构，写成 CMake 列表。默认的 `native` 只针对构建机上的显卡。 |
| `-CudaRoot` | CUDA Toolkit 根目录，即包含 `bin/nvcc.exe` 的文件夹。 |
| `-InstallDir` | 安装文件夹，默认是仓库下的 `bin/engines`。 |
| `-PortableCpu` | CPU 内核按通用 x86-64 加 AVX2 构建，而不是针对构建机，生成的程序可以在其他机器上运行。 |
| `-Jobs` | 并行构建数。 |
| `-AudioCppDir` | 改用另一份 audio.cpp 源码，而不是子模块。 |

子模块不在仓库记录的提交上时，脚本照常构建并给出警告。

## 构建模型转换工具

`python tool/convert/build.py tool/convert` 会在 `convert.py` 旁边构建原生的 `audiocpp_gguf`（需要 CMake、Ninja 和支持 C++17 的编译器；Windows 上会自行找到 Visual Studio）。用法见 [tool/convert/README_zh.md](../tool/convert/README_zh.md)。

## 发布包

```powershell
./tool/package.ps1 -Variant cpu
./tool/package.ps1 -Variant all
```

脚本构建程序、`studio-server`、`studio-mcp`、引擎程序和转换工具，把 MSVC 运行库复制到每个可执行文件旁边，用 `dumpbin` 检查每个依赖都在包里（只允许缺少 Windows 系统库和 NVIDIA 驱动），让引擎程序校验各自的动态库，然后把下面的压缩包写到 `build/package/`：

- `tts-studio-<version>-windows-x64-cpu.zip`
- `tts-studio-<version>-windows-x64-cuda.zip`（`-Variant all`）
- `tts-studio-convert-<version>-windows-x64.zip`

可用选项有 `-Version`（默认取自 `pubspec.yaml`）、`-OutDir`、`-CudaArchitectures`（默认 `75;80;86;89;120`）、`-CudaRoot`、`-Jobs`、`-Python` 和 `-KeepStaging`。引擎使用 `-PortableCpu` 构建。`-Variant all` 需要 CUDA Toolkit，从同一次构建得到两个包，它们只差三个 CUDA 文件；大部分时间用于编译 CUDA 内核。CI 运行的是同一个脚本，见 [release_zh.md](release_zh.md)。

## 剪映注入器

剪映集成需要独立项目 JianyingTtsBridge 的原生注入器。`rust/build.rs` 在 `JIANYING_NATIVE_DIR` 里查找 `JianyingTtsBridge.dll` 和 `JianyingPluginHost.lib`，默认位置是本仓库上两级目录下 `JianyingTtsBridge` 文件夹中的 `build/native/x64/Release`。先构建那个项目：

```powershell
../../JianyingTtsBridge/build.ps1 -Configuration Release
```

找不到这两个文件时构建照常成功，只是注入器被禁用，剪映页显示它不可用。`tool/package.ps1` 总是在没有注入器的情况下构建。
