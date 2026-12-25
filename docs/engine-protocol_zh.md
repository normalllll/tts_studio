# 引擎协议

[English](engine-protocol.md)

引擎是一个本地 HTTP 服务。Studio 通过它查询状态、获取参数声明并请求合成。引擎用什么语言、怎样推理都可以：Rust 程序可以自己实现协议，Python 项目可以使用 TTS Studio 工具箱里的 `sdk/python/tts_studio_engine.py`（只依赖标准库）。

协议版本：`1`。

## 插件目录

每个引擎是引擎目录（默认 `engines/`）下的一个文件夹，内含 `engine.json`：

```json
{
  "protocol": 1,
  "id": "my-engine",
  "name": "My Engine",
  "version": "0.1.0",
  "languages": ["en", "ja"],
  "description": {"zh": "……", "en": "..."},
  "homepage": "https://example.com",
  "launch": {
    "command": "uv",
    "args": ["run", "--project", "${setting.project_dir}", "--no-sync", "python", "${engine_dir}/adapter.py"],
    "cwd": "${setting.project_dir}",
    "env": {}
  },
  "startup_timeout_secs": 600,
  "setting_groups": [{"key": "model", "label": {"zh": "模型", "en": "Model"}}],
  "settings": [ /* 参数声明，见下文 */ ]
}
```

- `id`：只能使用 ASCII 字母、数字、`-` 和 `_`。设置文件和网关请求用它来指代引擎。
- `languages`：可选，引擎支持的语言，小写 ISO 639-1 代码的列表。网关和 MCP 服务器对每个已安装的引擎都会列出它，无论引擎是否在运行，所以调用方可以在启动之前选择引擎。
- `launch`：托管模式下的启动命令。省略时该引擎只能以外部服务模式使用。`command`、`args`、`cwd`、`env` 中可以使用以下占位符：

  | 占位符 | 值 |
  |---|---|
  | `${engine_dir}` | 插件文件夹 |
  | `${studio_dir}` | Studio 根目录 |
  | `${sdk_dir}` | 插件文件夹，其中要有 `tts_studio_engine.py`；没有时引擎不会启动，并提示复制它 |
  | `${port}` | 分配给本次运行的端口 |
  | `${setting.<key>}` | 某个启动设置的值 |

  相对的 `cwd` 以 Studio 根目录为基准，省略时为插件文件夹。
- `settings`：启动设置，在引擎启动前于「引擎」页编辑。启动时，Studio 先用这些声明校验设置值并补全默认值，然后传给进程。

托管进程启动时会得到以下环境变量：

| 变量 | 含义 |
|---|---|
| `TTS_STUDIO_PORT` | 必须监听的端口（`127.0.0.1`） |
| `TTS_STUDIO_SETTINGS` | 启动设置的 JSON 对象 |
| `TTS_STUDIO_ENGINE_DIR` | 插件文件夹 |
| `TTS_STUDIO_PARENT_PID` | Studio 进程 ID；Studio 退出后引擎应随之退出 |
| `PYTHONPATH` | 插件文件夹里有 `tts_studio_engine.py` 时，最前面是插件文件夹 |

在 Windows 上，托管进程加入一个 job object，Studio 退出时连同它启动的子进程一起结束。停止引擎时，Studio 先调用 `POST /shutdown`，再结束整个进程树。stdout 和 stderr 按行显示在引擎日志中。

## HTTP 接口

所有 JSON 都使用 UTF-8。出错时返回非 2xx 状态码，响应体为 `{"error": {"message": "..."}}`，其中的 message 会原样显示给用户；显存不足（`CUDA ... out of memory`）、NVIDIA 驱动过旧、LoRA 等资产与底模不符等 Studio 能识别的问题除外，这时界面显示 Studio 自己的说明，引擎的原文留在日志里。引擎的输出也按同样的特征识别。

### `GET /health`

```json
{"status": "loading", "message": "加载 Qwen3-TTS 模型"}
```

`status` 取 `loading`、`ready` 或 `failed`。加载期间 `message` 会显示在界面上。服务应尽早开始监听，再在后台加载模型。Studio 每 0.5 秒轮询一次，`startup_timeout_secs` 内仍未就绪则判定启动失败。对外部服务，就绪后 Studio 每 5 秒检查一次连接。

### `GET /describe`

只在就绪后调用，返回合成参数的声明：

```json
{
  "protocol": 1,
  "name": "Qwen3-TTS",
  "model": "qwen3-tts-12hz-1.7b-base",
  "max_text_chars": 5000,
  "groups": [{"key": "speaker", "label": {"zh": "LoRA / 参考音频", "en": "LoRA / Reference audio"}}],
  "params": [ /* 参数声明 */ ]
}
```

`model` 是已加载底模的标识，也就是引擎拿来与资产 `model` 比较的那个（[资产格式](assets_zh.md#底模标识)）。Studio 用它把针对其他模型训练的资产排除在这个引擎的候选之外；引擎没有底模的概念时可以省略。可选的 `weight_precision`（`bf16`、`f16` 等）是权重实际加载的精度，Studio 会显示它，设置把选择交给引擎时有用。

参数声明可以随加载的模型或磁盘上的文件变化，例如某个可选依赖缺失时，不声明依赖它的参数。Studio 在引擎就绪时读取一次，用户在参数面板点「刷新」时再次读取，引擎每次都应重新生成列表。

### `POST /synthesize`

```json
{"text": "要合成的文本", "params": {"mode": "clone", "seed": null}, "request_id": "9f2c…"}
```

`params` 已由 Studio 按声明校验并补全，包含每一个声明的键。`request_id` 用于 `POST /cancel`。响应为 `audio/wav`（推荐 16-bit PCM）。可以在 `X-TTS-Metadata` 响应头中附带一个纯 ASCII 的 JSON 对象（非 ASCII 字符用 `\u` 转义），它会和结果一起保存，并在展开参数时列出。以下键另有显示位置：

| 键 | 显示 |
|---|---|
| `seed` | 结果信息行中的「种子」，复用时可固定 |
| `summary` | 结果信息行末尾的一句简短状态，例如质量检查结论 |
| `warning` | 文本下方的警示行，用于结果可用但有缺陷的情况 |

Studio 对每个引擎同一时间只发出一个合成请求，其余请求在 Studio 中排队，最多 16 个。

### `POST /cancel`

可选，但长时间合成的引擎应当实现。请求体为 `{"request_id": "..."}`，响应 `{"cancelled": true}`；请求未知时返回 `false`。被取消的合成请求应尽快以 409 结束，响应体为 `{"error": {"message": "cancelled", "code": "cancelled"}}`。取消可能先于对应的合成请求到达，引擎应记住它。

用户取消、调用方断开，或者请求所属的那次运行结束（停止、重启、外部服务断开）时，Studio 都会发送取消。在引擎对合成请求作出响应之前，Studio 不会发出下一个请求；没有实现 `/cancel` 的引擎会先把当前请求做完。

### `POST /shutdown`

可选。收到后释放资源并退出。Studio 收到响应后随即结束进程，临时文件要在响应之前删除。

## 参数声明

启动设置和合成参数使用同一种格式：

```json
{
  "key": "guidance_scale",
  "type": "float",
  "default": 2.0,
  "min": 0, "max": 6, "step": 0.1,
  "label": {"zh": "引导强度", "en": "Guidance scale"},
  "comment": {"zh": "无分类器引导强度。", "en": "Classifier-free guidance strength."},
  "group": "decoding",
  "advanced": true
}
```

| 字段 | 说明 |
|---|---|
| `type` | `int`、`float`、`bool`、`string`、`enum`、`file`、`directory`、`asset` |
| `default` | 默认值；界面中可一键恢复 |
| `label`、`comment` | 字符串，或按语言标签组织的对象。请提供 `en`，其他语言可选。界面先显示当前语言，没有时显示 `en` |
| `group` | 对应 `groups` / `setting_groups` 中的 `key`；没有分组的参数显示在最前 |
| `advanced` | 默认折叠 |
| `nullable` | `null` 表示交给引擎决定，界面显示「自动」开关 |
| `required` | 字段显示时不能为空 |
| `omit_when_hidden` | 默认 false。为 true 时不校验或发送隐藏值。`visible_when` 支持 `{"lora":{"not":""}}` 和 `{"$or":[{"lora":""},{"semantic_reference":true}]}`。 |
| `visible_when` | `{"mode": "clone"}` 或 `{"mode": ["clone", "auto"]}`：只有条件全部满足时才显示和校验 |

各类型的附加字段：

| 类型 | 字段 |
|---|---|
| `int`、`float` | `min`、`max`、`step`。同时给出 `min` 和 `max` 时显示滑块 |
| `string` | `multiline`、`max_length`、`placeholder`、`suggestions`（选项列表，点击后以逗号分隔追加或移除） |
| `enum` | `options`：`[{"value": ..., "label": ..., "comment": ..., "audio": ..., "visible_when": ...}]`。`value` 可以为 `null`（需同时设置 `nullable`）；`audio` 是可试听的本地音频；带 `visible_when` 的选项只在条件满足时提供，条件不满足时选择它会被拒绝。某个改动让另一个枚举当前的选项失效时，界面会把那个枚举重置为默认值 |
| `file` | `extensions`、`kind`（为 `"audio"` 时可试听） |
| `asset` | `kinds`（接受的资产类型列表，必填）、`family`（引擎族） |

Studio 校验值时会丢弃未声明的键，并把整数值的浮点数转为整数。

### `asset`

```json
{"key": "lora", "type": "asset", "kinds": ["lora"], "family": "irodori_tts", "default": ""}
```

参考音频、LoRA、条件向量、嵌入等用户文件以资产的形式传给引擎，格式见[资产格式](assets_zh.md)。值是资产文件夹的绝对路径，空字符串或 `null` 表示不选。`kinds` 含 `reference` 时，值也可以是一个 WAV 文件的绝对路径。界面从资产库里按 `kinds` 和 `family` 列出可选项。

Studio 在发给引擎之前检查字段显示时的非空值：路径存在，`asset.json` 可解析，`kind` 在 `kinds` 中，`family` 相符。引擎收到路径后自己读 `asset.json` 取文件，并检查类型、引擎族和底模；这是引擎唯一读取的外部结构。

## Python SDK

SDK 是一个文件 `tts_studio_engine.py`，在 TTS Studio 工具箱的 `sdk/python/` 里，主软件不带。把它复制到插件文件夹，和 `engine.json` 放在一起：随插件一起分发时，用户不需要工具箱。

```python
from tts_studio_engine import Audio, Engine, EngineError, cancel_hook, serve, float_param

class MyEngine(Engine):
    def load(self, settings, report):
        report("加载权重")
        self.model = ...
        cancel_hook(self.model)   # 每次前向计算前检查取消

    def describe(self):
        return {"params": [float_param("speed", 1.0, min=0.5, max=2.0, label="语速")]}

    def synthesize(self, text, params):
        if not text:
            raise EngineError("文本为空")
        samples = self.model(text, speed=params["speed"])   # float 或 int16 numpy 数组
        return Audio(samples, 24000, {"seed": 42})

serve(MyEngine())
```

`serve` 会在调用 `load` 之前开始监听，并串行执行合成请求。它实现了 `/cancel`：排队中的请求取消后直接结束；正在执行的请求在下一个取消检查点抛出 `Cancelled` 并结束。取消检查点有两种：在步骤之间调用 `check_cancelled()`，或者用 `cancel_hook(module)` 让 torch 模块每次前向计算前都检查一次（每个 token 或每个扩散步一次前向的模型适合后者）。不设检查点的引擎只能在请求开始执行之前被取消。在 Studio 外手动运行（外部服务模式）时，使用 `--port 8000 --settings '{...}'` 传入端口和启动设置。

## 网关

网关使用与上文相同的错误格式。它服务于脚本和 Agent（公开接口 `/health`、`/engines`、`/assets`、`/engines/{id}/start`、`/engines/{id}/stop` 和 `/tts` 见 [Agent](agents_zh.md)），也服务于剪映集成。网关和剪映的请求遵循下面「请求与引擎运行」的规则。

- `POST /jianying/speak`：`{"text": "..."}`（1–1000 字），用剪映页选定的引擎和参数生成，返回 `{"path": "...", "duration_ms": 1234}`。文件写在输出目录的 `jianying/` 下，剪映工程会一直引用它，Studio 不会删除。`save_history` 为 true 时，结果另外写入历史。
- `POST /jianying/tasks`：`{"text": "...", "rank": 0, "count": 2}`，返回 `{"id": "..."}`。由注入桥接的右键菜单在点击时调用。`rank` 和 `count` 只在时间线上有多段相同文本时出现：`count` 是菜单看到的同文本片段数，`rank` 是被点击片段按时间先后的序号。
- `GET /jianying/tasks/next`：插件页领取下一个任务，返回 `{"id", "text", "rank", "count"}`；25 秒内没有新任务时返回 204。任务按点击顺序逐个领取，60 秒内没被领取的点击作废，不会在很久之后突然插入。
- `GET /jianying/tasks/{id}`：返回任务的 `text`、`rank`、`count`，以及 `state`（`pending`、`running`、`done` 或 `failed`）和 `message`。任务保留一小时。
- `POST /jianying/tasks/{id}/result`：`{"ok": bool, "message": "..."}`，插件页回报结果，Studio 记入日志。
- `GET /jianying/plugin`：插件页。菜单在编辑器窗口第一次点击时，用剪映的插件容器（`PluginApplicationContainer`）打开它，之后一直保留：同一次剪映运行中，只有第一个插件页的插件 API 调用能及时得到回应。页面循环领取任务，对每个任务通过剪映插件 API 完成插入：点击后立即按文本内容锁定目标片段（多段相同文本时按 `rank`/`count` 区分，数量对不上就拒绝插入），生成后确认草稿未切换、片段仍在，再在一个可撤销的事务里把音频加到片段起点。
- `GET/PUT /jianying/settings`：读取或修改剪映配音设置，请求和返回格式都是 `{"engine": id, "params": {...}, "save_history": bool}`。

## 请求与引擎运行

引擎每启动一次就是一次新的「运行」。请求在排队之前绑定到引擎当前的运行，并按这次运行的 `describe` 校验参数：

- 引擎已就绪：直接绑定。
- 引擎正在启动：等待它就绪后绑定；启动失败则请求失败。
- 引擎未运行：如果该引擎打开了「收到请求时启动」，就启动它并等待就绪；否则请求立即失败。
- 绑定的运行结束（停止、重启、崩溃、外部服务断开）时，排队中和执行中的请求全部失败，不会转到下一次运行。重启通常意味着模型或设置变了，同样的参数可能不再有效，或者会产生不同的声音；需要的话由调用方重试。

同时运行的引擎数量受设置中的上限限制（默认 1，0 表示不限制）。用户手动启动引擎时，如果超出上限，Studio 会停止其他引擎，优先停空闲的；要停的引擎正在使用时先请用户确认，因为停止会取消它的请求。由请求触发的启动不会停止其他引擎，超出上限时请求直接失败。
