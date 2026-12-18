# TTS Studio

[English](README.md)

TTS Studio 是 Windows 桌面语音合成工作台。语音由可插拔的本地引擎合成：Studio 负责启动和监控引擎，按引擎声明的参数生成界面，管理音色和 LoRA 资产库，并通过本地 HTTP 网关和 MCP 服务器把这些能力开放给脚本和 AI Agent。

- 内置四个引擎：Qwen3-TTS、IndexTTS 2.5、Irodori-TTS v4 和 Irodori-TTS v5，全部在本机用 GPU 或 CPU 运行。
- 模型文件不随软件分发。转换工具把原始权重转换成单文件 GGUF 模型。
- 界面支持英文和简体中文。

## 系统要求

- Windows 10 或 11，x64。
- CUDA 包：计算能力 7.5 或更高的 NVIDIA 显卡（GeForce RTX 20 系、GTX 16 系及更新的型号），驱动要支持 CUDA 13（580 或更新）。包内带有 CUDA 运行库，不需要安装 CUDA Toolkit。
- CPU 包：支持 AVX2 的处理器。
- 转换模型需要 Python 3.10 或更高版本，并安装 `torch` 和 `safetensors`，Windows 或 Linux x64 均可，见 [tool/convert/README_zh.md](tool/convert/README_zh.md)。

## 下载

从 GitHub 的发布页下载。

| 文件 | 用途 |
|---|---|
| `tts-studio-<version>-windows-x64-cuda.zip` | 带 NVIDIA GPU 引擎的完整程序。有受支持的 NVIDIA 显卡时选它。 |
| `tts-studio-<version>-windows-x64-cpu.zip` | 只用 CPU 的完整程序。慢得多，但任何机器都能运行。 |
| `tts-studio-convert-<version>-windows-x64.zip` | 单独的模型转换工具，用于在另一台 Windows 机器上转换。程序包的 `tool/convert/` 里已经带有它。 |
| `tts-studio-convert-<version>-linux-x64.tar.gz` | Linux x64 的模型转换工具，例如放在训练 LoRA 的机器上使用。 |

## 转换模型

引擎加载 GGUF 文件，需要你用原始模型权重转换一次：

```
python tool/convert/convert.py qwen3tts --source <Qwen3-TTS-12Hz-1.7B-Base 目录>
```

输出写到当前目录的 `models/` 下，正是引擎默认查找的位置。请在 Studio 文件夹里运行，或者用 `--output` 指定路径。四个引擎的完整命令、需要下载的文件，以及把训练好的 Qwen3 LoRA 导出为音色，都写在 [tool/convert/README_zh.md](tool/convert/README_zh.md)。

## 首次运行

1. 把压缩包解压到任意有写入权限的文件夹。
2. 启动 `tts_studio.exe`。
3. 打开「引擎」页，选中一个引擎，在「启动设置」里选择它的模型文件。默认值是 `models/` 下按模型命名的文件，例如 `models/qwen3-tts-12hz-1.7b-base.gguf`。
4. 启动引擎，然后在「合成」页生成语音。音色、参考音频和 LoRA 在「资产库」页导入。

`tts_studio.exe` 所在的文件夹就是 Studio 文件夹。你的数据都放在程序旁边，不会写到别处：

| 路径 | 内容 |
|---|---|
| `user/settings.json` | 网关、引擎设置、参数预设、剪映设置 |
| `user/outputs/` | 生成的音频：`<id>.wav` 和 `<id>.json` |
| `library/` | 资产库 |
| `models/` | GGUF 模型 |

升级时把新包解压覆盖到旧文件夹，保留 `user/`、`library/` 和 `models/`，其余文件都会被替换。

窗口位置、外观和界面语言由程序自己保存，不在 Studio 文件夹里。语言在「设置」中选择，默认跟随系统。

程序没有代码签名。第一次启动 `tts_studio.exe`、`studio-server.exe` 或 `studio-mcp.exe` 时 Windows SmartScreen 可能弹出警告，选择「更多信息」，再点「仍要运行」。

## 给 Agent 使用

`studio-mcp.exe` 是一个 MCP 服务器，Claude Code、Codex 等 Agent 可以通过它列出引擎、启动引擎并合成语音。网关本身也是一个普通的 HTTP 接口。注册方法、工具和示例见 [docs/agents_zh.md](docs/agents_zh.md)。

## 无头服务

`studio-server.exe` 不带窗口，运行网关和引擎，与窗口版读同一个 `user/settings.json`。

```powershell
.\studio-server.exe
.\studio-server.exe --studio-dir D:\TTS-Studio
```

- 不带 `--studio-dir` 时，Studio 文件夹依次取环境变量 `TTS_STUDIO_DIR`、程序所在文件夹（其中有 `engines/` 时）和当前目录。
- 网关总是启动，使用设置中的主机和端口（默认 `127.0.0.1:9880`）。端口被占用时（例如窗口版正在运行）服务器退出，两者不能同时运行。
- 引擎按各自的「随 Studio 启动」和「收到请求时启动」运行。没有人能确认对话框，所以会超出同时运行上限的请求直接失败。
- 日志输出到控制台。Ctrl+C、Ctrl+Break 或关闭控制台时，先停止引擎和网关再退出。

不开窗口的完整用法（模型、设置、后台运行、调用 API）见 [docs/headless_zh.md](docs/headless_zh.md)。

## 程序功能

- **合成**：选择引擎、输入文本、调整参数后生成。结果保存为 WAV 和一份 JSON 记录，记录里有引擎、全部参数和引擎返回的元数据（如实际随机种子），可以试听、查看和复用。
- **参数**：参数由各引擎自己声明，界面始终与引擎一致。每个引擎的参数都可以存为预设。
- **引擎**：Studio 启动、停止并监控引擎进程，也可以连接一个已在运行的服务。同时运行的引擎数有上限（默认 1）。打开「收到请求时启动」后，网关请求会自动启动未运行的引擎。
- **资产库**：参考音频、LoRA、条件向量、嵌入和音色包都是资产，参数从库中选择。见 [docs/assets_zh.md](docs/assets_zh.md)。
- **裁剪静音**：可选设置，裁掉每个结果首尾的静音。
- **取消**：生成过程中可以随时取消。
- **历史**：窗口、网关和剪映生成的结果集中显示。
- **剪映**：注入器会在剪映时间线右键菜单里加一项「用 TTS Studio 朗读」。发布包不含注入器，剪映页会显示它不可用。

各引擎的细节见 [docs/engines_zh.md](docs/engines_zh.md)。

## 从源码构建

[docs/building_zh.md](docs/building_zh.md) 列出了构建程序、引擎、转换工具和发布包所需的环境和命令。

## 更多文档

- [Agent 与网关](docs/agents_zh.md)
- [不开窗口使用](docs/headless_zh.md)
- [引擎](docs/engines_zh.md)
- [引擎协议与插件编写](docs/engine-protocol_zh.md)
- [资产格式](docs/assets_zh.md)
- [代码结构](docs/architecture_zh.md)
- [构建](docs/building_zh.md)
- [发布](docs/release_zh.md)
