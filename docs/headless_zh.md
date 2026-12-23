# 不开窗口使用 TTS Studio

[English](headless.md)

本文面向只把 TTS Studio 当作本机 HTTP 服务的用法：解压安装包，准备一次模型，启动 `studio-server.exe`，再从自己的代码里调用 API，全程不需要窗口（`tts_studio.exe`）。端点、参数和错误信息见 [agents_zh.md](agents_zh.md)；本文讲安装、配置和运维。

## 安装包里有什么

仅支持 Windows x64。有 NVIDIA 显卡选 CUDA 包，其他支持 AVX2 的机器选 CPU 包（见 [README](../README_zh.md)）。

| 路径 | 在无头用法中的作用 |
|---|---|
| `studio-server.exe` | 服务器：HTTP 网关，加上由它启动的引擎。 |
| `studio-mcp.exe` | 给 Agent 用的 MCP 服务器；纯 HTTP 用法不需要（[agents_zh.md](agents_zh.md)）。 |
| `engines/` | 每个引擎一个文件夹，里面是它的 `engine.json` 清单。 |
| `bin/` | 清单启动的引擎程序。 |
| `models/` | 存放 GGUF 模型。安装包里是空的。 |
| `library/` | 资产库：LoRA、参考音频（[assets_zh.md](assets_zh.md)）。 |
| `user/` | `settings.json` 和合成输出。 |
| `sdk/` | 编写自己引擎的 Python SDK；使用内置引擎不需要。 |
| `tool/convert/` | 模型转换工具。 |

`tts_studio.exe` 及其 DLL 和 `data/` 文件夹属于窗口版，可以忽略。

## 准备模型

引擎加载 GGUF 文件。最简单的办法是在本机或另一台机器的窗口里用「模型」页安装，再复制它 `models/` 里的文件。不用窗口时，用 `tool/convert/` 里的转换工具从原始权重生成。请在 Studio 文件夹里运行，输出才会落在 `models/`；命令行、各模型需要下载的内容和 Python 依赖见 [tool/convert/README_zh.md](../tool/convert/README_zh.md)。

每个引擎默认读取下面的文件（相对路径以 Studio 文件夹为基准）：

| 引擎 | 设置项 | 默认文件 |
|---|---|---|
| `qwen3tts` | `base_model` | `models/qwen3-tts-12hz-1.7b-base.gguf` |
| `indextts` | `model` | `models/index-tts-2.5.gguf` |
| `irodori` | `model` | `models/irodori-tts-v4.1-small.gguf` |
| `irodori-v5` | `model` | `models/irodori-tts-v5-small.gguf` |

这些文件到位后不需要任何设置：`user/settings.json` 可以不存在，每个引擎都使用自己 `engine.json` 里声明的默认值。只有要使用别的模型文件、别的设备或精度、别的端口，或让请求自动启动引擎时，才需要设置。

## 运行服务器

```powershell
.\studio-server.exe
.\studio-server.exe --studio-dir D:\TTS-Studio
```

Studio 文件夹每个进程只决定一次：`--studio-dir`，其次是环境变量 `TTS_STUDIO_DIR`，再其次是 `studio-server.exe` 所在文件夹（其中有 `engines/` 时），最后是当前目录。其中有 `engines/`、`bin/`、`models/`、`library/` 和 `user/`；设置里的相对路径以它为基准。服务器启动时会打印所用的文件夹和设置文件。

- 网关在配置的主机和端口上启动（默认 `127.0.0.1:9880`）。设置文件无法解析时，服务器打印错误后退出，不会用默认值继续运行。端口被占用或被 Windows 保留时，服务器会写出该地址并退出，请换一个 `gateway.port`。
- 标记了 `auto_start` 的引擎随服务器启动；其余的在调用 `POST /engines/{id}/start` 时启动，设置了 `start_on_demand` 时也可由请求启动。
- 窗口版和无头版只能运行其一：它们使用同一个端口和同一个设置文件。
- 在它的控制台里按 Ctrl+C 或关闭控制台即可停止，服务器随后停止引擎和网关。强制结束（`taskkill /F`、任务管理器）也会结束引擎，因为引擎在随服务器关闭的作业对象里，但会跳过有序关闭。
- 日志只输出到控制台：服务器自己的输出和各引擎的输出（以 `[引擎 id]` 开头）；警告和错误写到标准错误。没有日志文件，需要的话请重定向输出。

### 后台运行

控制台程序没有服务模式。要在登录时启动，在 `studio-server.exe` 旁边放一个启动脚本，例如 `start-studio-server.cmd`：

```bat
@echo off
"%~dp0studio-server.exe" >> "%~dp0user\server.log" 2>&1
```

然后用任务计划程序注册：

```powershell
schtasks /Create /TN "TTS Studio Server" /SC ONLOGON /TR "\"D:\TTS-Studio\start-studio-server.cmd\""
schtasks /Run /TN "TTS Studio Server"
schtasks /End /TN "TTS Studio Server"
```

任务在你的登录会话里运行，带一个控制台窗口；关闭窗口会停止服务器。`schtasks /End` 是强制停止（见上文）。

## 无头用法的设置

`user/settings.json` 只在服务器启动时读取一次，修改后需要重启才生效。省略的字段使用下面的默认值，文件不存在就全部使用默认值。

| 字段 | 默认值 | 含义 |
|---|---|---|
| `gateway.host` | `"127.0.0.1"` | 网关监听的 IP 地址，必须是 IP 地址而不是名称。请保持在回环地址（见[安全](#安全)）。 |
| `gateway.port` | `9880` | TCP 端口。 |
| `gateway.auto_start` | `true` | 窗口版随窗口启动网关的开关。`studio-server` 总是启动网关。 |
| `max_running_engines` | `1` | 同时运行的引擎数；`0` 表示不限制。引擎共用显卡，所以默认是一个。超出上限时启动另一个引擎会被拒绝，错误信息会指出正在运行的引擎，需要先停止其中一个。 |
| `model_source` | 空 | 窗口优先从哪里下载模型：`modelscope` 或 `huggingface`；为空时按清单顺序尝试。服务器不下载模型。 |
| `output_dir` | `"user/outputs"` | 记入历史的结果的存放位置。 |
| `asset_dir` | `"library"` | 资产库根目录。 |
| `engine_dirs` | `["engines"]` | 扫描引擎清单的文件夹。 |
| `trim_silence` | `false` | 裁掉每个结果开头和结尾的静音。 |
| `engines.<id>` | 无 | 各引擎的启动配置，见下表。 |

`output_dir` 和 `asset_dir` 不能为空；`gateway.host` 必须能解析为 IP 地址。相对路径以 Studio 文件夹为基准。

`engines` 的每一项以引擎 id 为键：

| 字段 | 默认值 | 含义 |
|---|---|---|
| `mode` | `"managed"` | `managed`：服务器按清单启动引擎。`external`：服务器连接 `url` 处已经在运行的引擎，不启动它。 |
| `url` | `""` | `external` 模式下引擎的基础 URL，以 `http://` 或 `https://` 开头。 |
| `auto_start` | `false` | 服务器启动时启动这个引擎。 |
| `start_on_demand` | `false` | 引擎停止时，针对它的 `POST /tts` 会先启动它并等到就绪。不设置时该请求会失败，提示 "engine ... is not running"，需要先调用 `POST /engines/{id}/start`。 |
| `settings` | `{}` | 引擎的启动设置，见下表。 |

`settings` 里放的是引擎在 `engine.json` 的 `settings` 中声明的项；省略的键使用声明的默认值。内置引擎声明了：

| 键 | 引擎 | 取值 |
|---|---|---|
| `model` / `base_model` | `indextts`、`irodori`、`irodori-v5` 用 `model`；`qwen3tts` 用 `base_model` | GGUF 文件的路径。 |
| `device` | 全部 | `auto`、`cuda:0`、`cuda:1`、`cpu`。 |
| `weight_precision` | 全部 | `f32`、`bf16`、`f16`、`q8_0`，`qwen3tts` 还可以用 `auto`。`qwen3tts` 默认 `auto`（显卡支持时用 `bf16`，否则用 `f16`），其余默认 `f32`。 |
| `compute_precision` | `qwen3tts` | `f32`（默认）或 `bf16`。FP32 在 CUDA 上更快；BF16 逐位复现 PyTorch 实现的 BF16 激活值。 |
| `tf32` | 全部 | `true` 或 `false`；在 RTX 30 系及以后的显卡上加速 FP32 矩阵乘法，采样结果会不同。仅对 CUDA 设备有效。 |
| `threads` | 全部 | CPU 线程数，1 到 64，默认 8。 |

取值和范围声明在 `engines/<engine>/engine.json` 里；与本表不一致时以该文件为准。显存占用和速度取决于精度：BF16 需要 RTX 30 系及以后的显卡。

适合 CUDA 机器的典型配置：请求自动启动所需的引擎，结果裁掉静音：

```json
{
  "gateway": { "host": "127.0.0.1", "port": 9880 },
  "max_running_engines": 1,
  "trim_silence": true,
  "engines": {
    "qwen3tts": {
      "start_on_demand": true,
      "settings": { "device": "cuda:0", "weight_precision": "bf16" }
    },
    "irodori-v5": {
      "start_on_demand": true,
      "settings": { "model": "models/irodori-tts-v5-small.gguf", "device": "cuda:0", "weight_precision": "bf16" }
    }
  }
}
```

`max_running_engines` 为 1 时，第一个引擎还在运行，需要第二个引擎的请求就会失败；请先停止第一个，或在显存足够时调高上限。

文件里还有 `presets` 和 `jianying`，只有窗口版使用，可以省略。

## 调用 API

API 没有认证，默认地址是 `http://127.0.0.1:9880`。用 `irodori-v5` 的一次简短会话（Windows，`cmd` 引号写法；PowerShell 里请用 `curl.exe`）：

```bat
curl -sS http://127.0.0.1:9880/health
curl -sS -X POST http://127.0.0.1:9880/engines/irodori-v5/start
curl -sS "http://127.0.0.1:9880/assets?engine=irodori-v5"
curl -sS -X POST http://127.0.0.1:9880/tts -H "Content-Type: application/json" -d "{\"engine\":\"irodori-v5\",\"text\":\"こんにちは。\",\"params\":{\"seed\":1}}" -o hello.wav -D headers.txt
curl -sS -X POST http://127.0.0.1:9880/engines/irodori-v5/stop
```

`start` 在引擎就绪时返回，耗时从几秒到几分钟不等，取决于模型。`hello.wav` 是音频；`headers.txt` 里的 `X-TTS-Metadata` 是实际使用的参数。

用标准库写成的 Python 版本，以第一个 `reference` 资产作为参考音频：

```python
import json
import urllib.request

BASE = "http://127.0.0.1:9880"


def call(method, path, body=None):
    data = None if body is None else json.dumps(body).encode()
    request = urllib.request.Request(BASE + path, data=data, method=method,
                                     headers={"Content-Type": "application/json"})
    with urllib.request.urlopen(request, timeout=600) as response:
        return response.read(), response.headers


def call_json(method, path, body=None):
    return json.loads(call(method, path, body)[0])


print(call_json("GET", "/health"))
print(call_json("POST", "/engines/irodori-v5/start"))
assets = call_json("GET", "/assets?engine=irodori-v5")["assets"]
reference = next(a for a in assets if a["kind"] == "reference")
wav, headers = call("POST", "/tts", {
    "engine": "irodori-v5",
    "text": "こんにちは。",
    "params": {"seed": 1, "reference": reference["path"]},
})
with open("hello.wav", "wb") as out:
    out.write(wav)
print(json.loads(headers["X-TTS-Metadata"])["duration_secs"], "seconds")
print(call_json("POST", "/engines/irodori-v5/stop"))
```

失败的请求返回非 2xx 状态码和一个说明修复办法的 JSON 正文。完整的端点列表、各引擎的参数和错误行为见 [agents_zh.md](agents_zh.md#网关接口)。同一个引擎的请求逐个处理，其余的排队等待。

## 资产

不开窗口时，手动把每个资产文件夹放进 `library/`（即 `asset_dir` 设置）：每个资产一个子文件夹，里面是 `asset.json` 和它的文件。文件夹名就是资产 id，只能包含 ASCII 字母、数字、`-` 和 `_`。格式、种类以及 `asset.json` 的写法见 [assets_zh.md](assets_zh.md)。`tool/convert/export_voice.py` 会把训练好的 Qwen3 音色按这个格式写出来。

`GET /assets` 列出资产的 `id`、`kind`、`name`、`base_model` 和 `path`。对一个正在运行的引擎传 `engine=<id>`，只返回它接受的资产。请求通过这个 `path` 引用资产：把它放进引擎的资产参数，例如 `"params": {"reference": "<path>"}` 或 `"lora": "<path>"`。各引擎有哪些参数、每个参数接受哪些资产种类，见 [agents_zh.md](agents_zh.md#lora-与参考音频)。`reference` 参数也接受 WAV 文件的绝对路径。

服务器运行期间新增的资产，下一次 `GET /assets` 就会列出，无需重启。

## 安全

网关没有认证，任何能连到该端口的程序都能启动引擎并合成。请把 `gateway.host` 保持在 `127.0.0.1`。如果其他机器必须访问 API，请在前面放一个会验证调用方的反向代理，由它去连回环地址；不要把网关绑定到 `0.0.0.0` 或公网地址。
