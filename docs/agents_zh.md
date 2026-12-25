# Agent 与网关

[English](agents.md)

Agent 有两种方式使用 TTS Studio：通过 MCP 服务器 `studio-mcp`，或直接调用本地 HTTP 网关。`studio-mcp` 只是网关的一个轻量客户端，两种方式访问的是同一批引擎、同一个资产库和同一份设置。

## 0.1.0 之后改过的名字

旧名不再接受。脚本、提示词和笔记里用到旧名的地方都需要改。

| 位置 | 旧名 | 新名 |
|---|---|---|
| Qwen3-TTS 的参数，以及它返回的元数据里的键 | `voice` | `lora`；没有用 LoRA 时元数据里是 `null`，不再是 `"base"` |
| 资产的 `kind`（`list_assets`、`GET /assets` 和 `asset.json`） | `qwen3_voice` | `qwen3_lora` |
| 错误代码 | `voice_mismatch` | `base_model_mismatch` |
| 各引擎的参数分组 | `voice` | `speaker` |

合成请求里有引擎没有声明的参数时，现在会失败，错误信息列出可用的参数；以前这样的参数会被忽略。

## MCP 服务器

`studio-mcp.exe` 位于 Studio 文件夹，与 `tts_studio.exe` 在一起。它通过 stdio 使用 MCP 协议：stdout 只传协议消息，所有诊断信息都写到 stderr。

### 注册

Claude Code：

```
claude mcp add tts-studio -- "D:\TTS-Studio\studio-mcp.exe"
```

Codex，写入 `~/.codex/config.toml`：

```toml
[mcp_servers.tts-studio]
command = "D:\\TTS-Studio\\studio-mcp.exe"
```

把路径换成你的 Studio 文件夹。其他 MCP 客户端的要求相同：一个 stdio 服务器，命令是 `studio-mcp.exe` 的路径。参数 `--studio-dir <文件夹>` 指定另一个 Studio 文件夹；不带它时，依次取环境变量 `TTS_STUDIO_DIR`、程序所在文件夹（其中有 `engines/` 时）和当前目录。

### 启动时做什么

1. 从 `user/settings.json` 读取网关的主机和端口，请求 `/health`。
2. 如果有网关应答就直接使用，窗口版或 `studio-server` 正在运行时就是这种情况。
3. 否则从自己所在的文件夹启动隐藏窗口的 `studio-server.exe`，最多等待 30 秒让网关就绪。服务器与 `studio-mcp` 进程绑定，MCP 会话结束时随之停止。

网关端口必须是固定数字。端口为 0（任意空闲端口）时，`studio-mcp` 会报错退出，因为它之后无法再找到网关。默认是 9880。

同时运行的引擎数有上限：`user/settings.json` 里的 `max_running_engines`，默认 1。超出上限时再启动引擎会被拒绝，错误信息说明哪些引擎在运行；需要先停止其中一个。

通过 MCP 启动的引擎会一直运行，直到网关停止。如果服务器是 `studio-mcp` 自己启动的，会话结束时引擎也一并停止。

### 工具

典型的调用顺序：

1. `list_engines` 查看已安装的引擎以及哪些正在运行。
2. `start_engine` 加载一个引擎。加载模型需要几秒到几分钟，等待期间每 10 秒发送一次进度通知。
3. 再次 `list_engines` 可以看到运行中引擎的参数。`list_assets` 列出 LoRA、参考音频等资产。
4. `synthesize` 生成 WAV 文件并返回路径。

| 工具 | 输入 | 结果 |
|---|---|---|
| `list_engines` | 无 | 每个已安装引擎一项：`id`、`name`、`languages`（引擎支持的语言，ISO 639-1 代码，无论是否在运行）、`ready` 和 `params`。运行中的引擎还有 `model`，即它加载的底模；`base_model` 与之不同的资产不能在它上面使用。参数各字段见[参数](#参数)。未运行引擎的 `params` 为 `null`，并用 `note` 提示先调用 `start_engine`，因为引擎加载完成后才会声明参数。 |
| `list_assets` | `engine`（可选）、`kind`（可选） | 资产库内容：`id`、`kind`、`name`、`family`、`base_model`、`language`、`path`。给出 `engine` 时只返回这个运行中引擎接受的资产。`kind` 取值见 [assets_zh.md](assets_zh.md) 中的类型。 |
| `start_engine` | `engine` | 等到引擎就绪。同时运行的引擎数达到上限时失败，需要先用 `stop_engine` 停止另一个引擎。 |
| `stop_engine` | `engine` | 停止引擎。停止一个没有运行的引擎不会有任何效果。 |
| `synthesize` | `text`，可选的 `engine`、`params`、`output_path`、`record` | `path`、`duration_secs`、`sample_rate`、`engine`、`params` 和 `metadata`。`params` 是校验并补全默认值之后的请求值，`null` 表示由引擎取默认；`metadata` 是引擎实际使用的值，例如种子。 |

`synthesize` 的细节：

- 只有一个引擎在运行时可以省略 `engine`。没有或有多个引擎在运行时，错误信息会列出候选。
- `params` 使用 `list_engines` 声明的键（见[参数](#参数)），没写的键取默认值，没有声明的键会报错。资产类参数填 `list_assets` 返回的资产 `path`。
- `output_path` 是 WAV 文件路径，可以是绝对路径或相对路径。相对路径以 Studio 文件夹为基准，缺少的文件夹会被创建。默认写到 Studio 文件夹的 `user/outputs/mcp/<时间戳>.wav`。
- `record: true` 时，结果同时写入 Studio 历史。

工具出错时，结果里带有说明如何修正的消息：引擎不存在时列出已安装的引擎，引擎没运行时提示调用 `start_engine`，参数无效时指出允许的范围。已知的问题还带有 `structuredContent`：`{"error": {"code": "...", "message": "..."}}`，其中的 `code` 来自网关，见[错误代码](#错误代码)。

## LoRA 与参考音频

参考音频、LoRA、条件向量和嵌入都是资产库里的资产（[资产格式](assets_zh.md)）。引擎通过 `asset` 类参数使用它们，每个参数都写明接受的资产类型 `kinds`（以及资产必须属于的 `family`）。参数的值是资产的 `path`。

| 引擎 | 资产类参数及其接受的类型 |
|---|---|
| `qwen3tts` | `lora`：`qwen3_lora`；`reference`：`reference` |
| `indextts` | `reference`：`reference`；`gpt_condition`：`gpt_condition`；`s2mel_lora`：`s2mel_lora` |
| `irodori` | `lora`：`lora`；`speaker_embedding`：`speaker_embedding`；`reference`：`reference` |
| `irodori-v5` | `lora`：`lora`；`speaker_embedding`：`speaker_embedding`；`reference`：`reference`；`continuation`：`reference` |

- 同一个说话人可以有几个不同类型的资产，各给不同的引擎用：例如 Qwen3-TTS 用 `qwen3_lora`，Irodori-TTS 用 `lora` 和 `speaker_embedding`。它们在 `list_assets` 里是各自独立的条目，选引擎参数接受其 `kind` 的那一个。
- `language` 是资产所说或录制的语言（标签见[资产格式](assets_zh.md)）。用它挑选资产，并与引擎的 `languages` 对照。对 `qwen3_lora` 来说它还是默认语言：请求中 `language` 参数留空时就用这种语言。
- `base_model` 是资产训练所用的底模。带有 `base_model` 的资产只能用在 `model` 与之相同的引擎上；没有的不检查。带 `engine` 的 `list_assets` 已经去掉了对应其他模型的资产，所以传入 `engine` 是得到可用选项的最快办法。
- `reference` 参数也可以填 WAV 文件的绝对路径，代替资产。

## 参数

`params`（MCP）或 `describe.params`（网关）的每一项声明一个参数。不适用于该参数的字段会被省略。下表列出调用方需要的字段；其余字段（`group`、`advanced`、`step` 等）只用于 Studio 参数面板的布局，见[参数声明](engine-protocol_zh.md#参数声明)。

| 字段 | 含义 |
|---|---|
| `key`、`type` | 在 `params` 里传的名字，及类型（`int`、`float`、`bool`、`string`、`enum`、`file`、`directory`、`asset`）。 |
| `label`、`description` | 给人看的文字。网关把 `label` 和 `comment` 返回为按语言标签索引的对象；MCP 各返回一个英文字符串。 |
| `default` | 省略该键时使用的值。 |
| `min`、`max` | 数值的允许范围。 |
| `options` | `enum` 的允许取值，每项有 `value` 和 `label`。 |
| `kinds`、`family` | 对 `asset`：接受的资产类型，以及资产必须属于的引擎家族。 |
| `nullable` | `null` 是合法值，表示交给引擎决定。 |
| `visible_when` | 只有列出的每个参数都取给定值之一时，该参数才适用，例如 `{"lora": ""}`。不适用时，该参数不是必填项，资产值也不做检查。 |
| `required` | 只在可见时要求有值。`omit_when_hidden` 为 true 时隐藏值不发送。 |

Qwen3-TTS：没有 `lora` 时必须提供 `reference`。有 LoRA 时，只有显式设置 `"semantic_reference":true` 才使用参考，还必须有转写（优先使用资产转写，直接选 WAV 时传 `ref_text`）。不要填目标台词。`metadata.mode` 为 `clone`、`icl`、`lora` 或 `lora_icl`。

## 网关接口

网关由窗口版（设置里的「网关」，默认开启）或 `studio-server`（[headless_zh.md](headless_zh.md)）启动。默认监听 `127.0.0.1:9880`，没有认证，所以主机应保持在回环地址。主机和端口在 `user/settings.json` 的 `gateway` 下。

| 接口 | 用途 |
|---|---|
| `GET /health` | `{"status": "ok", "version": "0.1.0"}` |
| `GET /engines` | `{"engines": [...]}`，每个已安装引擎一项：`id`、`name`、`version`、`languages`（引擎未声明时为 `null`）、`ready` 和 `describe`（参数声明加上 `model`；引擎未就绪时为 `null`）。 |
| `GET /assets?engine=<id>&kind=<kind>` | `{"assets": [...]}`。两个筛选条件都可选，`engine` 必须在运行；底模与它的 `model` 不同的资产会被去掉。 |
| `POST /engines/{id}/start` | 启动引擎并等到它就绪或失败。`{"engine": "...", "ready": true}` |
| `POST /engines/{id}/stop` | 停止引擎。`{"engine": "...", "ready": false}` |
| `POST /tts` | 合成语音，返回 WAV。 |
| `/jianying/*` | 剪映集成使用的接口，见 [engine-protocol_zh.md](engine-protocol_zh.md#网关)。 |

`POST /tts` 的请求体是 JSON：

```json
{"engine": "qwen3tts", "text": "你好。", "params": {"seed": 1}, "record": false}
```

`engine` 和 `text` 必填。`params` 可选，网关按引擎的声明校验并补全默认值，没有声明的参数会报错。响应是 `audio/wav`。响应头 `X-TTS-Metadata` 是一个纯 ASCII 的 JSON 对象，包含校验后的 `params`、引擎元数据（`engine`）、`duration_secs` 和 `elapsed_secs`。`record` 为 true 时，结果同时写入历史。

同一个引擎的请求逐个处理，其余的排队等待。客户端断开连接时请求被取消。引擎没有运行时请求失败；如果该引擎打开了「收到请求时启动」，则先启动它。

### 示例

curl：

```
curl http://127.0.0.1:9880/engines
curl -X POST http://127.0.0.1:9880/engines/qwen3tts/start
curl "http://127.0.0.1:9880/assets?engine=qwen3tts"
curl -X POST http://127.0.0.1:9880/tts -H "Content-Type: application/json" -d "{\"engine\":\"qwen3tts\",\"text\":\"Hello.\"}" -o hello.wav -D headers.txt
```

PowerShell：

```powershell
Invoke-RestMethod http://127.0.0.1:9880/engines
Invoke-RestMethod -Method Post http://127.0.0.1:9880/engines/qwen3tts/start
$body = @{ engine = 'qwen3tts'; text = 'Hello.' } | ConvertTo-Json
$response = Invoke-WebRequest -Method Post http://127.0.0.1:9880/tts -ContentType 'application/json' -Body $body -OutFile hello.wav -PassThru
$response.Headers['X-TTS-Metadata']
```

### 错误

出错时返回非 2xx 状态码和 JSON 响应体，其中的信息是英文。`POST /engines/{id}/start` 因运行中引擎数达到上限而被拒绝时，`error` 还带有 `code`（`"engine_limit_reached"`）和 `detail`（去掉了“调用停止接口”建议的信息）：

```json
{"error": {"message": "engine 'x' not found; available: qwen3tts, indextts"}}
```

| 状态码 | 含义 |
|---|---|
| 400 | 请求格式有误：JSON 无效、缺少 `engine` 或 `text`，或资产 `kind` 未知。 |
| 404 | 引擎 id 未安装，信息中列出已安装的 id。 |
| 409 | 请求与当前状态冲突：启动会超出同时运行的引擎上限，或 `GET /assets` 按一个没在运行的引擎筛选。 |
| 422 | 引擎启动失败或合成失败：参数无效、引擎没有运行且不能按请求启动，或引擎报告了错误。信息说明原因。 |
| 500 | 引擎无法停止。 |

#### 错误代码

已知的问题在 `error` 里带有 `code`，程序不需要解析信息。没有 `code` 的失败只能看信息。

| 代码 | 含义 |
|---|---|
| `engine_limit_reached` | 启动该引擎会超出同时运行的上限。 |
| `model_not_installed` | 引擎设置的模型文件不存在，引擎进程没有启动。 |
| `not_a_model`、`foreign_model`、`incomplete_model`、`wrong_engine`、`unusable_variant` | 模型文件存在，但引擎无法加载。 |
| `out_of_memory` | 显存不足。 |
| `driver_outdated` | NVIDIA 驱动低于引擎需要的版本。设备设为 `auto` 时引擎会改用 CPU 启动。 |
| `gpu_unavailable` | 设置里选择的 CUDA 设备不可用。 |
| `precision_unsupported` | 显卡不支持所选的精度。 |
| `base_model_mismatch` | LoRA、条件向量或说话人嵌入的底模与引擎加载的底模不同。 |
| `port_in_use` | 引擎的本地端口被占用，请重新启动引擎。 |
| `engine_missing` | 引擎的程序文件不存在。 |
| `engine_exited` | 引擎进程在启动或合成途中意外退出。 |
| `engine_timeout` | 引擎没有在限定时间内就绪。 |
| `engine_unreachable` | 引擎设置为连接外部服务，但该服务没有响应。 |

```json
{"error": {"message": "the model is not installed: ...", "code": "model_not_installed"}}
```
