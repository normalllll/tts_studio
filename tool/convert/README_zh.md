# 模型转换工具

[English](README.md)

TTS Studio 的引擎加载原生精度的单文件 GGUF 模型。常用模型在软件的「模型」页就能安装，不需要 Python；这个工具用于自己转换原始权重，例如「模型」页没有提供的模型，或在另一台机器上转换。它支持 Windows x64 和 Linux x64，直接使用你训练时已有的 Python 环境，不会安装任何东西。

## 要求

- Python 3.10 或更新，并装有 `torch` 和 `safetensors`。CPU 版 torch 就够了，不会用到 GPU。LoRA 训练环境里本来就有这两个包。`qwen3tts` 的转换两者都不需要。
- 输出文件所需的磁盘空间（Qwen3-TTS 1.7B Base 转成 GGUF 约 4.5 GB），输出文件旁还要有同样大小的临时空间。
- Linux：glibc 不低于构建包时使用的版本（Ubuntu 24.04）。

缺少模块时，`convert.py` 会打印对应的 `pip install` 命令并停止。

## 目录

| 路径 | 用途 |
|---|---|
| `convert.py` | 转换一个模型。 |
| `export_voice.py` | 把 Qwen3-TTS 的 LoRA 训练检查点导出为 LoRA 资产。 |
| `audiocpp_gguf`（Windows 上是 `.exe`） | 原生 GGUF 写入器。 |
| `converters/` | `convert.py` 调用的转换脚本。 |
| `requirements.txt` | Python 依赖：`torch` 和 `safetensors`。 |

源码检出中没有 `converters/` 文件夹，脚本取自 `third_party/audio.cpp/tools/gguf/`。在 `convert.py` 旁构建 `audiocpp_gguf`：运行 `python tool/convert/build.py tool/convert`。需要 cmake、ninja 和支持 C++17 的编译器（Linux 用 gcc 或 clang；Windows 用带 C++ 工具的 Visual Studio，脚本会自行找到）。

## 转换模型

用训练环境的 Python 运行脚本。先激活环境，或直接调用它的解释器：

```
python convert.py <模型> --source <目录> [选项]
```

`--output` 默认是当前目录下的 `models/<名称>.gguf`，在 Studio 文件夹中运行就会把文件放到引擎查找的位置。目标文件已存在时不会覆盖，除非加上 `--overwrite`。`--converter <路径>` 可指定另一个 `audiocpp_gguf`。

| 模型 | 命令 | 默认输出 |
|---|---|---|
| Qwen3-TTS 12Hz Base | `python convert.py qwen3tts --source <Qwen3-TTS-12Hz-1.7B-Base 目录>` | `models/qwen3-tts-12hz-1.7b-base.gguf` |
| IndexTTS 2.5 | `python convert.py indextts --source <IndexTTS-2.5 checkpoints 目录> [--campplus <campplus_cn_common.bin>]` | `models/index-tts-2.5.gguf` |
| Irodori-TTS v4 / v4.1 | `python convert.py irodori --source <模型目录> --codec <weights.pth>` | `models/irodori-tts-v4.1-small.gguf` |
| Irodori-TTS v5 | `python convert.py irodori-v5 --source <模型目录> --codec <weights.pth>` | `models/irodori-tts-v5-small.gguf` |

输入：

- **Qwen3-TTS：**Hugging Face 上的 `Qwen/Qwen3-TTS-12Hz-1.7B-Base`（或 0.6B Base）模型目录，里面有 `model.safetensors` 和 `speech_tokenizer/model.safetensors`。
- **IndexTTS 2.5：**官方的 `checkpoints` 目录。辅助模型从它的 `hf_cache/` 读取（`w2v-bert-2.0`、`bigvgan`、`campplus/campplus_cn_common.bin`）；CampPlus 在别处时用 `--campplus` 指定。
- **Irodori-TTS：**Hugging Face 上的模型目录，例如 `Aratako/Irodori-TTS-v4.1-Small`、`Aratako/Irodori-TTS-v4.1-Small-MF`、`Aratako/Irodori-TTS-v4-Large` 或 `Aratako/Irodori-TTS-v5-Small`，其中要有 `model.safetensors` 和 `tokenizer/tokenizer.json`。`--codec` 是 `Aratako/Semantic-DACVAE-Japanese-32dim` 的 `weights.pth`；已经是 `.safetensors` 的编解码器权重直接使用。v4 和 v4.1 模型用 `irodori`，v5 模型用 `irodori-v5`：每个引擎只加载自己那一代的模型。

变体请使用各自的文件名，例如：

```
python convert.py irodori --source <v4.1 Small MF 目录> --codec <weights.pth> --output models/irodori-tts-v4.1-small-mf.gguf
python convert.py irodori --source <v4 Large 目录> --codec <weights.pth> --output models/irodori-tts-v4-large.gguf
python convert.py irodori-v5 --source <v5 Small MF 目录> --codec <weights.pth> --output models/irodori-tts-v5-small-mf.gguf
```

然后在 TTS Studio 中把引擎的模型设置指向生成的文件。

## 导出 Qwen3 LoRA

「LoRA / 参考音频」页可以直接导入 Qwen3-TTS LoRA 训练脚本的检查点。不用窗口时，这样生成相同的 `qwen3_voice` 资产：

```
python export_voice.py <LoRA 检查点目录> <输出目录>
```

检查点目录里有 `config.json`、`adapter_model.safetensors`、`adapter_config.json` 和 `speaker_embedding.safetensors`，还可以有记录说话人、语言和 LoRA 强度的 `inference.json`。输出目录名只能用 ASCII 字母、数字、`-` 和 `_`。在「LoRA / 参考音频」页导入这个文件夹，或把它复制到 `library/`。

## 在训练 LoRA 的环境里使用

工具只需要解释器和那两个包，所以在两种操作系统上都可以在训练环境里原地运行：

```
# Windows (PowerShell)
& <训练环境>\Scripts\python.exe convert.py qwen3tts --source <模型目录> --output <Studio 文件夹>\models\qwen3-tts-12hz-1.7b-base.gguf

# Linux
<训练环境>/bin/python convert.py qwen3tts --source <模型目录> --output <Studio 文件夹>/models/qwen3-tts-12hz-1.7b-base.gguf
```

转换出的 GGUF 是普通文件：可以在放权重的机器上转换，再把文件复制到运行引擎的机器。
