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

## 长篇配音

1. 在「合成」选择引擎和音色。Qwen3-TTS 可打开「语义参考（语气与节奏）」并提供录音和原话。结果卡的星形按钮可试听并将整段或选区另存到资产库，校对转写后可同时保存 Qwen 风格预设。
2. 进入「配音项目」，粘贴脚本或留空沿用合成页台词，选择独立生成或连续组段。「预览分段」中每行是一次生成，斜线分隔字幕。新建时选择父目录，保留生成的整个项目文件夹，重开时选择其中的 `script.json`。每段使用分配时的参数快照，不跟随合成页的后续修改。多选可批量套用预设。
3. 「生成未完成段落」补齐缺失或文字已改的段落；「重做所选」跳过锁定段。按音色排队只重排独立 Qwen 请求，不改脚本顺序。试听不同版本，锁定满意片段。拆分已有录音时先检查字幕边界；低置信度时须先在编辑框填写原音频的分界秒数。前文续写只在同一次 Qwen 请求内部生效。纯 LoRA 段另可单次借用同角色、同音色及强度、同语言的上一段录音（最多 8 秒）和原文作为语义参考。不会覆盖固定参考或连续传递。
4. 编辑时每行一条字幕。句间停顿是额外静音；段间停顿只加一次，默认不加在结尾。目标时长含停顿，超出轻微变速范围请改词或重做。试听处理结果或导出需要 PATH 中的 FFmpeg。每次导出在新目录写入 48 kHz 单声道整轨、按顺序和角色命名的段落与分句 WAV、`mix.srt`。没有指定分界时按文本权重和低能量窗口估算，交付前请复听。

**按原文对齐字幕**：在「质检与 LoRA 训练」指定本地 Whisper，点击「检查项目录音」。对未锁定、没有分界且台词未改的多句录音，支持时间戳的 Whisper 会提供分界建议。28 秒以内且未超出模型文本窗口时，用原台词和解码器注意力做动态时间规整（DTW）；更长的录音按回识别的字词时间与原文匹配。再在附近找静音，核对文字覆盖和顺序。点击秒数可试听。仅在点击「采用字幕分界」或「采用全部高置信度分界」后才写入切点，支持撤销。低置信度或缺失的分界请在编辑框中按原录音秒数手动设置。每个版本单独保留切点。

质检结果的时间是近似位置。识别模型有字词时间时优先使用，否则按文字比例估算。可标注「正常」或「异常」，再次点击取消标注。项目标注跟随音频版本保存。「选中待复核段落」会跳过锁定段；复核后可取消选择无需重做的段落，再点「重做所选」。

**可选的质检与训练**：在项目中展开「质检与 LoRA 训练」。选择装有 NumPy、SciPy、SoundFile 和 librosa 的 Python。离线转写另需 Transformers、PyTorch 和本地 Whisper 模型目录。读法映射示例 `{"TTS":"提提艾斯"}`。可用项目录音或 WAV 文件夹（同名 TXT 为原文）；标记、试听并校对后再导出。音高、噪声、混响及回识别差异只是复核线索。选材按整条录音累计，不剪短，数据集通过绝对路径引用源文件。

音色相似度和训练使用本地 Qwen3-TTS 源码目录、其训练依赖（含 PEFT、Accelerate 和 safetensors）、`models/Qwen3-TTS-12Hz-1.7B-Base`；训练还需 `models/Qwen3-TTS-Tokenizer-12Hz` 和支持 BF16 的 CUDA 环境。先释放推理显存。数据集选择含 `train.jsonl`、`val.jsonl` 的目录，训练入口为 `finetuning/prepare_data.py` 和 `finetuning/sft_12hz_lora.py`；续训指定旧适配器，输出始终使用新目录。结合 `validation.json` 和「固定台词试音」在历史中的同语言、跨语言结果选定检查点，再导入音色包。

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
