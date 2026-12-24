# 语音检查程序

[English](speech-check.md)

`bin/engines/speech-check.exe` 识别录音，并把文本与录音对齐。Studio 用它比较生成的语音和台词，并找出每个词的起止时间。它不是引擎：没有端口，不需要引擎在运行，只和引擎共用所在文件夹里的动态库。每个进程处理一个请求后退出。

```powershell
bin/engines/speech-check.exe --request C:\work\request.json
```

程序读取单文件 GGUF 格式的 Qwen3-ASR 和 Qwen3-ForcedAligner 模型。先识别全部录音，再卸载识别模型、加载对齐模型，所以同一时刻只有一个模型占用内存或显存。取消时直接结束进程。`TTS_STUDIO_PARENT_PID` 指定的进程退出时，它也会退出。

## 请求

一个 UTF-8 JSON 文件：

```json
{
  "protocol": 1,
  "asr_model": "C:/studio/models/asr.gguf",
  "align_model": "C:/studio/models/aligner.gguf",
  "device": "auto",
  "threads": 8,
  "items": [
    {"id": "1", "path": "C:/work/1.wav", "text": "要对齐的文本。", "language": "zh"}
  ]
}
```

| 字段 | 含义 |
|---|---|
| `device` | `auto`（默认）、`cuda:0`、`cuda:1` 或 `cpu`，与引擎相同。 |
| `threads` | CPU 线程数，1 到 64，不写时为 8。 |
| `items[].id` | 任意文本，在请求内唯一。 |
| `items[].path` | WAV 文件。 |
| `items[].text` | 要对齐的原文。为空时，它的对齐结果没有词。 |
| `items[].language` | 可选的语言代码，例如 `zh`、`ja`、`en`。它只决定文本怎样切成词，不写时按识别出的语言。识别总是自己判断语言。 |

不认识的字段会被忽略。

## 事件

标准输出每行一个 UTF-8 JSON 对象，逐行刷新。日志只写到标准错误。

| `event` | 字段 |
|---|---|
| `start` | `protocol` 和实际使用的 `device`。电脑有 NVIDIA 显卡而 `auto` 只能用 CPU 时，`fallback` 用 `code` 和 `message` 说明原因。 |
| `stage` | `stage` 是 `recognize` 或 `align`，`total` 是录音数。在开始加载这一阶段的模型时发出。 |
| `recognized` | `id`、`text` 和语言代码 `language`；录音里没有语音时后两个为空。 |
| `aligned` | `id`、`source` 和 `words`。`source` 为 `text` 表示原文，为 `heard` 表示识别出的文本，各对齐一次。每个词有 `word`，以及以秒为单位的 `start` 和 `end`；不含标点。 |
| `item_error` | `id`、`stage`、`code` 和 `message`。其他录音继续处理。用不了的录音只报告一次，不再对齐；其他识别错误之后只对齐原文。 |
| `done` | 请求已完成，退出码为 0。 |
| `error` | `code` 和 `message`。请求失败，退出码不为 0。 |

| `code` | 含义 |
|---|---|
| `bad_request` | 请求文件读不了，或其中的值无效。 |
| `model_missing` | 模型文件不存在。 |
| `model_invalid` | 模型文件已损坏，或是别的模型。 |
| `audio_invalid` | 录音读不了、不是 WAV 文件、内容为空，或超过 115 秒（模型的上限）。 |
| `out_of_memory` | 显存或内存不足。 |
| `device_unavailable` | 显卡用不了：没有显卡或驱动，或者驱动、显卡太旧。 |
| `library_missing`、`library_mismatch` | 程序旁边的动态库缺失，或已损坏、来自另一次构建。消息末尾是文件名。 |
| `internal` | 其他错误。 |

`fallback` 使用 `device_unavailable`、`library_missing` 和 `library_mismatch`。
