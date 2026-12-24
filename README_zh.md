# TTS Studio

[English](README.md)

TTS Studio 是 Windows 上的语音合成软件：用你训练的 LoRA 模型，或只用一段参考音频（zero-shot），把文字读出来。合成全部在你自己的电脑上完成。

## 首次使用

1. **解压。** 打开[发布页](https://github.com/normalllll/tts_studio/releases)。有 NVIDIA 显卡（RTX 20 系、GTX 16 系或更新）下载文件名带 `cuda` 的压缩包，其他电脑下载带 `cpu` 的，后者慢得多。解压到一个你能写入的文件夹，不要直接在压缩包里打开。
2. **打开。** 双击 `tts_studio.exe`。如果 Windows 弹出蓝色提示，点「更多信息」，再点「仍要运行」。第一次打开会自动进入引导。
3. **底模。** 选一个模型，点「下载并安装」。有 LoRA 模型时必须选训练它的底模，不确定就点「从 LoRA 文件夹识别底模」。模型有几个 GB，下载时可以暂停，关掉软件后再打开也能继续。

   ![引导第 1 步：选择并安装底模](docs/images/first-voice-model-zh.png)

4. **LoRA 模型 / 参考音频。** 两者选一种，随时可以切换：
   - **LoRA 模型**：点「导入 LoRA 文件夹」，选训练的输出文件夹，勾选要用的检查点；或点「导入 LoRA 文件（.zip / .safetensors / .bin / .pt）」。IndexTTS 的条件向量也从这里导入；IndexTTS 使用 LoRA 或条件向量时仍需参考音频。
   - **参考音频（zero-shot）**：点「导入参考音频」，选一段 3 到 15 秒、只有一个人说话的清晰音频，再点「导入」。MP3、M4A、WAV、FLAC、OGG 都可以，也能直接拖进窗口；太长时可以只取一段。填上参考文本相似度更高；合成其他语言时建议不填。
5. **试听。** 点「生成并试听」。第一次要先加载模型，请稍等，之后就快了。

   ![引导第 3 步：合成完成，可以再听一遍](docs/images/first-voice-listen-zh.png)

生成成功后，点「完成」进入「合成」页，换成你自己的文字继续使用。

中途出错时，界面会说明原因，并在下面给出能直接点的按钮，例如「下载」「选择已有文件」「重试」。跳过了引导也没关系，在「设置」的「首次使用引导」里可以重新打开。

## 下载与系统要求

从 GitHub 的[发布页](https://github.com/normalllll/tts_studio/releases)下载。

| 文件 | 用途 |
|---|---|
| `tts-studio-<version>-windows-x64-cuda.zip` | 带 NVIDIA GPU 引擎的完整程序。有受支持的 NVIDIA 显卡时选它。 |
| `tts-studio-<version>-windows-x64-cpu.zip` | 只用 CPU 的完整程序。慢得多，但任何机器都能运行。 |
| `tts-studio-convert-<version>-windows-x64.zip` | 单独的模型转换工具，用于在另一台 Windows 机器上转换你自己的权重。程序包的 `tool/convert/` 里已经带有它。 |
| `tts-studio-convert-<version>-linux-x64.tar.gz` | Linux x64 的模型转换工具，例如放在训练 LoRA 的机器上使用。 |

- Windows 10 或 11，x64。
- CUDA 包：计算能力 7.5 或更高的 NVIDIA 显卡（GeForce RTX 20 系、GTX 16 系及更新的型号），驱动 580 或更新。包内带有 CUDA 运行库，不需要安装 CUDA Toolkit。
- CPU 包：支持 AVX2 的处理器。
- 存放模型的磁盘空间：每个约 5 到 8 GB，安装 Irodori-TTS 时最多需要两倍。「模型」页会显示具体大小。

程序没有代码签名，所以第一次启动时 Windows SmartScreen 可能弹出警告。

## 程序功能

- **合成**：选择引擎、输入文本、调整参数后生成。结果保存为 WAV 和一份 JSON 记录，记录里有引擎、全部参数和引擎返回的元数据（如实际随机种子），可以试听、查看和复用。
- **参数**：参数由各引擎自己声明，界面始终与引擎一致。每个引擎的参数都可以存为预设。
- **引擎**：内置 Qwen3-TTS、IndexTTS 2.5、Irodori-TTS v4 和 Irodori-TTS v5。点「生成」时会自动加载需要的引擎。也可以连接一个已在运行的服务。同时运行的引擎数有上限（默认 1）。打开「收到请求时启动」后，网关请求会自动启动未运行的引擎。
- **模型**：底模从魔搭或 Hugging Face 下载，校验后安装，不需要 Python。下载可以暂停，重启后继续。
- **LoRA / 参考音频**：LoRA 模型、条件向量、说话人嵌入和参考音频都在这里导入和管理，合成时从中选择。四个引擎都支持只用参考音频合成（zero-shot）。文件格式见 [docs/assets_zh.md](docs/assets_zh.md)。
- **配音项目**：把台词分段、分角色生成，给每个角色选 LoRA 模型或参考音频，逐段听和重做，导出整轨和字幕。质检会指出值得再听的地方，装了可选的模型还能核对台词。见 [docs/dubbing_zh.md](docs/dubbing_zh.md)。
- **裁剪静音**：可选设置，裁掉每个结果首尾的静音。
- **取消**：生成过程中可以随时取消。
- **历史**：窗口、网关和剪映生成的结果集中显示。
- **剪映**：注入器会在剪映时间线右键菜单里加一项「用 TTS Studio 朗读」。发布包不含注入器，所以不显示剪映页。

界面支持英文和简体中文，在「设置」中选择。

各引擎的细节见 [docs/engines_zh.md](docs/engines_zh.md)。

## 文件和升级

`tts_studio.exe` 所在的文件夹就是 Studio 文件夹。你的数据都放在程序旁边：

| 路径 | 内容 |
|---|---|
| `user/settings.json` | 网关、引擎设置、参数预设、剪映设置 |
| `user/outputs/` | 生成的音频：`<id>.wav` 和 `<id>.json` |
| `user/logs/` | 从训练项目导出时的日志 |
| `library/` | LoRA 模型、条件向量、说话人嵌入和参考音频 |
| `models/` | GGUF 模型；未完成的下载在 `.download/` 里 |

升级时把新包解压覆盖到旧文件夹，保留 `user/`、`library/` 和 `models/`，其余文件都会被替换。窗口位置、外观和界面语言由程序自己保存，不在 Studio 文件夹里。

## 使用自己的模型文件

已经有 GGUF 模型文件时，在「模型」页的「使用已有的模型文件」里选择它。「模型」页没有提供的权重，例如你自己完整微调的模型，用[转换工具](tool/convert/README_zh.md)转换。它在命令行里运行，也有 Linux 版，需要 Python；只有 IndexTTS 和 Irodori-TTS 的转换还需要 PyTorch，Qwen3-TTS 不需要。

## 给脚本和 Agent 使用

- `studio-mcp.exe` 是一个 MCP 服务器，Claude Code、Codex 等 Agent 可以通过它列出引擎、启动引擎并合成语音。网关本身也是一个普通的 HTTP 接口。见 [docs/agents_zh.md](docs/agents_zh.md)。
- `studio-server.exe` 不带窗口，只运行网关和引擎，与窗口版读同一份设置。见 [docs/headless_zh.md](docs/headless_zh.md)。

## 从源码构建

[docs/building_zh.md](docs/building_zh.md) 列出了构建程序、引擎、转换工具和发布包所需的环境和命令。

## 更多文档

- [长篇配音](docs/dubbing_zh.md)
- [Agent 与网关](docs/agents_zh.md)
- [不开窗口使用](docs/headless_zh.md)
- [引擎](docs/engines_zh.md)
- [引擎协议与插件编写](docs/engine-protocol_zh.md)
- [语音检查程序](docs/speech-check_zh.md)
- [资产格式](docs/assets_zh.md)
- [代码结构](docs/architecture_zh.md)
- [构建](docs/building_zh.md)
- [发布](docs/release_zh.md)
