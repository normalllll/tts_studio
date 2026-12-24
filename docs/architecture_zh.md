# 代码结构

[English](architecture.md)

Studio 分为三层：Flutter 界面、运行在应用进程内的 Rust 核心（通过 flutter_rust_bridge 调用），以及运行在独立进程中的引擎。界面不直接访问引擎，所有引擎通信、校验和文件写入都由 Rust 核心完成，因此界面、网关、MCP 服务器和剪映得到的行为一致。

同一个 Rust 核心还构建成两个不带窗口的程序：`studio-server` 无头运行网关和引擎，`studio-mcp` 是 MCP 服务器，也是网关的客户端（见 [Agent](agents_zh.md)）。

## Studio 文件夹

Studio 文件夹里有 `engines/`、`bin/`（引擎程序）、`sdk/`，以及用户数据：`user/`（设置、输出和导出日志）、`library/`（资产）和 `models/`（未完成的下载在 `.download/`）。每个进程只决定一次：`studio-server` 和 `studio-mcp` 的 `--studio-dir` 参数，其次是环境变量 `TTS_STUDIO_DIR`，再其次是程序所在文件夹（其中有 `engines/` 时），最后是当前目录。发布包里的程序匹配程序所在文件夹；开发时的构建产物在别处，使用当前目录。设置中的相对路径以这个文件夹为基准。

## Rust 核心（`rust/src`）

| 模块 | 职责 |
|---|---|
| `api/` | FRB 源接口。不确定结构的数据（参数声明、参数值、设置文档）以 JSON 字符串传递，状态快照使用普通结构体和枚举 |
| `engine/spec.rs` | 参数声明的类型，以及按声明校验参数值、补全默认值 |
| `engine/manifest.rs` | 扫描并校验 `engine.json` |
| `engine/process.rs` | 托管进程：占位符替换、环境变量、日志转发、Windows job object |
| `engine/mod.rs` | 引擎注册表与生命周期、同时运行上限、健康检查、每个引擎的单并发合成队列和请求取消 |
| `audio.rs` | 引擎输出的后处理：按设置裁剪首尾静音，在结果交给任何入口之前完成 |
| `assets.rs` | [资产库](assets_zh.md)：解析 `asset.json`、筛选、校验参数值、导入和删除 |
| `bases.rs` | LoRA 等资产所属的底模，以及怎样用配置和张量识别它们 |
| `files.rs` | 读写 safetensors，读取 GGUF 文件头 |
| `models/` | 安装底模：下载清单（`catalog.json`）、可续传和换源的分段下载，以及 Irodori 原始权重的转换。模型文件在 `models/` 里且文件头描述了一个完整的模型，就算已安装。配音质检模型单独列出：它由两个文件组成，两个都完整才算已安装，也不属于任何引擎 |
| `quality/` | 配音质检。声音在这里测量；识别和对齐台词由 `bin/engines/speech-check.exe` 完成，它是单独的进程，每次检查后退出并释放内存。文字按读音比较，读音表 `readings.txt` 由 `readings.py` 从 Unihan 和 KANJIDIC2 的数据生成 |
| `training/` | 在用户选择的文件夹里查找、识别并导入训练结果，转换 PyTorch 格式的权重（`pytorch/`），以及用训练项目的 Python 运行 `export_lora.py` 提取缺少的说话人嵌入 |
| `history.rs` | 结果存储（WAV 加 JSON），以及所有入口共用的「合成并记录」流程 |
| `gateway/` | axum 网关：`/health`、`/engines`、`/assets`、`/engines/{id}/start` 和 `/stop`、`/tts`，以及剪映接口 `/jianying/*` |
| `injector.rs` | 调用 JianyingPluginHost，把内嵌的桥接 DLL 注入剪映 |
| `settings.rs` | Studio 文件夹和 `user/settings.json`：原子写入，并在锁内完成「读取—修改—写入」 |
| `headless.rs` | `studio-server` 和 `studio-mcp` 使用的部分：不带窗口地运行网关和引擎 |
| `logs.rs` | 日志环形缓冲区和广播 |
| `bin/studio-server.rs` | 无头服务器 |
| `bin/studio-mcp.rs` | 基于 stdio 的 MCP 服务器 |

下载清单固定了每个文件的版本、大小和 SHA-256，所有下载源必须提供相同的内容。下载的最后一步是校验哈希，通过后文件才得到正式名称。Irodori-TTS 的 PyTorch 编解码器按 SHA-256 识别，再按 `codec.json` 读取；它是 `tool/convert/codec_index.py` 写出的张量索引，所以不会解释其中的 pickle。转换随后运行 `tool/convert/audiocpp_gguf.exe`。

后台任务（网关、进程监控、流转发）都运行在核心自己的 tokio runtime 上，不受单次 FRB 调用生命周期的影响。引擎状态带有 generation 编号：旧的启动或监控任务完成得晚时，不会覆盖新一轮运行的状态。

合成请求绑定到某个 generation（规则见[引擎协议](engine-protocol_zh.md#请求与引擎运行)）。每个请求带一个 `CancellationToken`：界面通过 `cancel_synthesis` 取消，网关和剪映的请求在调用方的 future 被丢弃时取消。发给引擎的 HTTP 请求运行在独立任务中，并持有该引擎的并发许可，直到引擎真正作出响应；调用方取消或 generation 结束时，这个任务向引擎发送 `/cancel`，同时调用方立即得到结果。

## Flutter 界面（`lib/`）

按功能组织，每个功能目录的状态放在 `logic.dart`（Riverpod 注解和代码生成）：

| 目录 | 内容 |
|---|---|
| `app/` | 入口外壳、导航、窗口外壳（frost_window 的 `FrostWindowHost` 提供自绘标题栏和背景材质，`window_placement.dart` 保存窗口位置和大小）、全局状态（启动、网关、日志、主题） |
| `engines/` | 引擎协议的 Dart 模型（`models.dart`）、引擎状态和引擎页 |
| `params/` | 由参数声明生成表单。合成页、剪映页、引擎启动设置和设置页共用同一套控件 |
| `models/` | 安装状态、模型页，以及与引导共用的模型卡片 |
| `training/` | 导入 LoRA 模型、条件向量和从训练项目导出的对话框 |
| `guide/` | 从空的 Studio 文件夹到第一次合成的引导，显示在合成页的位置 |
| `library/` | LoRA / 参考音频页、参考音频对话框、把音频拖进窗口，以及资产列表状态；参数表单的资产下拉也读它 |
| `synthesis/` | 合成草稿（持久化）、生成状态和合成页 |
| `production/` | 配音项目：项目文件与分段（`script.dart`）、未应用的编辑（`draft.dart`）、LoRA 与参考音频的选择（`voices.dart`）、批量生成（`logic.dart`）、音频处理与导出（`audio.dart`）、质检及其报告（`lab.dart`、`inspection.dart`），以及各视图 |
| `history/` | 历史记录、全局唯一的播放器、波形和结果卡片 |
| `jianying/` | 注入器状态轮询和剪映页 |
| `settings/` | 设置文档模型、按顺序保存和设置页 |
| `logs/` | 日志面板 |
| `shared/` | 主题配色和通用组件 |
| `intl/` | 翻译：`en.i18n.yaml` 和 `zh_CN.i18n.yaml`，以及 slang 由它们生成的代码和保存的语言选择 |

界面上的每条字符串都来自 `lib/intl`。已知的错误带有代码（`api/problem.rs` 的 `Problem`），由 `shared/problem.dart` 翻译。其他消息写入日志，界面改为显示通用的建议（`errorText`）。

参数值的 JSON 中，缺少的键表示使用默认值。合成草稿和剪映设置在编辑时只记录改动过的键；「恢复默认」会清空这些键，之后就跟随引擎当前声明的默认值。

关闭窗口时，Studio 先停止引擎和网关，再关闭窗口。
