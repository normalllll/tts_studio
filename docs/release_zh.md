# 发布

[English](release.md)

`.github/workflows/` 下有两个 GitHub Actions 工作流。

## 检查工作流

`check.yml` 在每次推送到 `main` 和每个拉取请求时运行。同一分支上较新的运行会取消较旧的运行。改动需要哪些检查由 `tool/check.py` 的规则决定（见 [building_zh.md](building_zh.md)）：`changes` job 对拉取请求的基点（或推送的上一个提交）运行它，下面每个 job 只在对应的组被选中时运行 `python tool/check.py --only <group>`。

| Job | Runner | 组 |
|---|---|---|
| `rust` | `windows-2025` | `rust`；桥接有改动时还有桥接代码生成检查。Rust 构建产物用 `Swatinem/rust-cache` 缓存；代码生成器按 `pubspec.yaml` 固定的版本安装。 |
| `flutter` | `windows-2025` | `flutter`。Rust 编译经过 sccache。 |
| `converter-linux` | GitHub 托管的 Ubuntu | `converter-native`。编译经过 sccache。 |
| `engines` | `windows-2025` | `engines`，在 Visual Studio 开发者 shell 下运行。编译经过 sccache。 |
| `docs` | GitHub 托管的 Ubuntu | `docs` |
| `tools` | GitHub 托管的 Ubuntu | `sdk`、`icons` 和 `converter`，不需要子模块和编译器。图标测试只在存在 `tool/icon_font/.venv` 时运行，所以在这里会被跳过。 |

只有转换器和引擎 job 会检出子模块。sccache 按文件内容寻址，所以全新检出后没有变化的 `audio.cpp` 源码仍会命中缓存。基点提交未知时运行所有组。

## 发布工作流

`release.yml` 在推送匹配 `v*` 的 tag 时运行，也可以手动触发，带布尔参数 `publish_release`。从分支手动触发时会构建全部内容并上传产物（保留 14 天），但不发布。

| Job | Runner | 产出 |
|---|---|---|
| `validate` | 托管 Ubuntu | 从 `pubspec.yaml` 的 `x.y.z+n` 取出版本 `x.y.z`。推送 tag 时，tag 必须等于 `v` 加完整的 pubspec 版本。 |
| `build-windows-cpu` | 托管 `windows-2025` | `tts-studio-<x.y.z>-windows-x64-cpu.zip` 和 `tts-studio-convert-<x.y.z>-windows-x64.zip`，均由 `tool/package.ps1 -Variant cpu` 产出。 |
| `build-convert-linux` | 托管 Ubuntu | `tts-studio-convert-<x.y.z>-linux-x64.tar.gz`，由 `tool/convert/build.py` 和 `tool/convert/package.py` 构建。job 会解压归档，并运行其中的 `audiocpp_gguf --help` 和 `convert.py --help`。 |
| `publish` | 托管 Ubuntu | 只在推送 tag 时运行，或在 tag 上手动触发且 `publish_release` 为真时运行。检查三个资产都存在且非空，然后用它们创建**草稿** GitHub Release。CUDA 包随后与同一次构建的 CPU 包一起加入草稿（见下文）。 |

发布正文取自 `docs/release-notes/<x.y.z>.md`（文件存在时），否则是一行占位文字。Release 一律创建为草稿，由人工发布。

工作流使用 `submodules: recursive` 检出；子模块的相对地址会解析到本仓库旁边的 `audio.cpp` fork。

## 发布步骤

1. 在 `pubspec.yaml` 中写 `version: x.y.z+n`，并在 `rust/Cargo.toml` 中写相同的 `x.y.z`。
2. 添加 `docs/release-notes/<x.y.z>.md` 和 `docs/release-notes/<x.y.z>_zh.md`，以那里的 `unreleased.md` 和 `unreleased_zh.md` 为起点（其中收集了下个版本里用户必须知道的事），然后删掉这两个文件。
3. 提交并推送到 `main`，等待检查工作流通过。
4. 给该提交打上 `vx.y.z` tag 并推送。
5. 工作流结束后，按“程序包”一节构建并上传两个程序包。
6. 打开草稿 Release，检查四个资产和说明，然后发布。

不打 tag 的演练方式：在 Actions 页面运行发布工作流，或执行 `gh workflow run release.yml -f publish_release=false`。

## 程序包

CUDA 包在 Windows 机器上本地构建，不由工作流构建，因为托管 runner 没有 CUDA Toolkit。同一次构建也产出 CPU 包，并替换工作流上传的那个，这样两个包里的引擎程序完全相同。工作流根据推送的 tag 创建草稿 Release 后，在该 tag 的干净检出中构建并上传这两个包：

```powershell
git checkout v<x.y.z+n>
git submodule update --init --recursive
./tool/package.ps1 -Variant all -ReleaseTag v<x.y.z+n>
```

在 Visual Studio Developer PowerShell 中运行。机器需要：

- 带 C++ x64 工具的 Visual Studio，包括 CMake、Ninja 和 `dumpbin`
- CUDA Toolkit，`CUDA_PATH` 指向它（必须存在 `bin/nvcc.exe`）
- Flutter，版本与 `.github/actions/setup/action.yml` 中固定的版本一致
- Rust（`rustup` 和 `cargo`）；`rustup` 会获取 `rust/rust-toolchain.toml` 指定的工具链
- `git`
- Python 3.10 或更高
- GitHub CLI `gh`，已登录且对仓库有写权限

带 `-ReleaseTag` 时，`tool/package.ps1` 只在下列条件全部满足时才开始：HEAD 是该 tag 指向的提交，没有已跟踪文件被修改，tag 等于 `v` 加完整的 pubspec 版本，且存在该 tag 的 GitHub Release。随后照常构建，再把 `tts-studio-<x.y.z>-windows-x64-cuda.zip` 和 `tts-studio-<x.y.z>-windows-x64-cpu.zip` 上传到该 Release，同名资产会被替换。归档超过 2 GiB（Release 资产的大小上限）时拒绝上传。转换器包不会重复上传，工作流已附上它们。
