# 资产格式

[English](assets.md)

参考音频、LoRA、条件向量、嵌入和 Qwen3 LoRA 都是「资产」。资产库是一个文件夹（Studio 设置 `asset_dir`，默认是 Studio 根目录下的 `library/`），里面每个子文件夹是一个资产，含 `asset.json` 和它引用的文件。Studio 列出、筛选、导入和删除资产，并把资产文件夹的路径作为参数值交给引擎。引擎不扫描目录，也不维护资产列表，只读取收到的那个资产。网关和 MCP 服务器同样可以列出资产（见 [Agent](agents_zh.md)）。

## 界面叫法

界面不显示「资产」和类型名，对应关系如下。HTTP、MCP 和磁盘上的字段名不变：

| 界面 | 接口与磁盘 |
|---|---|
| LoRA / 参考音频 | 资产库：设置 `asset_dir`、文件夹 `library/`、`GET /assets`、`list_assets` |
| LoRA 模型 | `kind` 为 `qwen3_voice`、`lora` 或 `s2mel_lora` 的资产 |
| 条件向量 | `kind` 为 `gpt_condition` 的资产 |
| 说话人嵌入 | `kind` 为 `speaker_embedding` 的资产 |
| 参考音频 | `kind` 为 `reference` 的资产 |
| 参考文本 | `text` |
| 底模 | `model`，在 `GET /assets` 和 `list_assets` 里是 `base_model` |

## 资产文件夹

文件夹名是资产 id，只能使用 ASCII 字母、数字、`-` 和 `_`。以 `.` 开头的文件夹不是资产。

```json
{
  "format": 1,
  "kind": "lora",
  "name": "Sherry",
  "family": "irodori_tts",
  "model": "irodori-v4.1-small",
  "files": {"adapter": "adapter_model.safetensors", "adapter_config": "adapter_config.json"},
  "preview": "preview.wav",
  "defaults": {"lora_scale": 1.0},
  "source": {"tool": "tts-studio"}
}
```

| 字段 | 说明 |
|---|---|
| `format` | 格式版本，`1` |
| `kind` | 资产类型，见下表 |
| `name` | 界面显示的名称 |
| `family` | 能使用它的引擎族；`reference` 不填，其余类型必填且由 `kind` 决定 |
| `model` | 训练它的底模标识；缺省时引擎不做检查 |
| `files` | 用途到文件名的映射，文件都在资产文件夹内 |
| `text` | 参考音频的逐字转写（只用于 `reference`） |
| `language` | 语言标签：`zh`、`ja`、`en`、`ko`、`de`、`fr`、`ru`、`pt`、`es`、`it` |
| `preview` | 可试听的音频文件名；`reference` 缺省时试听它的音频 |
| `defaults` | 引擎在参数留空时使用的值，例如 `lora_scale` |
| `source` | 来源信息，只用于显示 |

资产里的权重只用 safetensors，音频只用 WAV。其他格式在[导入](#导入)时转换。

## 类型

| `kind` | `family` | `files` 的键与文件名 | 内容 |
|---|---|---|---|
| `reference` | 无 | `audio` | 参考音频（WAV），可带转写 |
| `qwen3_voice` | `qwen3_tts` | `adapter` = `adapter_model.safetensors`、`adapter_config` = `adapter_config.json`、`speaker_embedding` = `speaker_embedding.safetensors`、`tts_config` = `tts_config.json` | Qwen3 LoRA 模型：LoRA、说话人向量和只含一个说话人的 `custom_voice` 配置 |
| `lora` | `irodori_tts` | `adapter` = `adapter_model.safetensors`、`adapter_config` = `adapter_config.json` | PEFT LoRA |
| `speaker_embedding` | `irodori_tts` | `embedding` | Speaker Inversion 嵌入，张量 `speaker_embedding`，二维 |
| `gpt_condition` | `index_tts2` | `condition` | IndexTTS GPT 条件向量，张量 `cond`，F32 `[3,1280]` |
| `s2mel_lora` | `index_tts2` | `adapter` | IndexTTS S2Mel LoRA，元数据带 `r` 和 `alpha` |

`qwen3_voice` 和 `lora` 按文件夹加载，文件名固定；其余类型的文件名由 `files` 决定。

## 底模标识

引擎从当前加载的模型文件得出同样的标识，和资产的 `model` 不一致时拒绝合成。`GET /assets?engine=` 会去掉 `model` 与运行中引擎所报告标识（其 [`describe`](engine-protocol_zh.md#get-describe) 响应里的 `model`）不同的资产。

| `family` | 标识 |
|---|---|
| `qwen3_tts` | `qwen3-tts-12hz-1.7b-base`、`qwen3-tts-12hz-0.6b-base` |
| `irodori_tts` | `irodori-v4.1-small`、`irodori-v4-large`、`irodori-v5-small`（两个 Small 标识都含各自的 MF） |
| `index_tts2` | `index-tts-2.5` |

## 参数值

`asset` 参数（见[引擎协议](engine-protocol_zh.md#参数声明)）的值是资产文件夹的绝对路径。接受 `reference` 的参数也可以直接取一个 WAV 文件的绝对路径，文件本身不带转写（Qwen3 可另传 ref_text）；引擎按路径是文件夹还是 `.wav` 文件区分。

## 导入

导入把文件复制进资产库并写好 `asset.json`，完成后资产才出现在库里；之后原文件可以移动或删除。

参考音频可以是 WAV、MP3、M4A/AAC、FLAC 或 OGG 文件，另填转写和语言。Studio 自己解码，可以只取其中一段，存成 16 位 PCM WAV；超过两个声道时混成一个。LoRA 模型、条件向量和说话人嵌入从用户选择的文件夹、zip 或单个 `.safetensors`、`.bin`、`.pt`、`.pth` 文件里查找：Studio 列出其中每个检查点的类型、底模和判断依据，只导入用户勾选的。训练项目只会被读取。

| `kind` | 识别依据 | 底模 |
|---|---|---|
| `qwen3_voice` | Qwen3-TTS LoRA 训练脚本的检查点（`adapter_model.safetensors`、`adapter_config.json`、`speaker_embedding.safetensors`，可带 `inference.json`），或已经是资产格式的文件夹 | 训练配置和张量形状 |
| `lora` | Irodori-TTS 或 Irodori-TTS Desktop 的 PEFT 文件夹，或后者保存的版本 | 训练配置，或项目里的记录 |
| `speaker_embedding` | 含张量 `speaker_embedding` 的 safetensors | 文件里读不到 |
| `gpt_condition` | 含张量 `cond` 的 safetensors | IndexTTS 2.5 |
| `s2mel_lora` | 含 S2Mel LoRA 张量的 safetensors | IndexTTS 2.5；`r`、`alpha` 和训练步数来自元数据 |

底模无法确定时必须由用户选择。选择的底模会和张量比对，矛盾时拒绝导入。

### PyTorch 文件

用 `torch.save` 保存的 LoRA 权重（`adapter_model.bin`、`.pt`、`.pth`）由 Studio 自己读取，不需要 Python 和 PyTorch。列表里和 safetensors 一样显示，这时只读取文件结构。导入时先在临时文件夹里转成 safetensors，再加入资产库，所以取消或失败不会留下任何文件。张量的数值和类型不变。`asset.json` 的 `source.converted_from` 标识原文件，再次找到它时会显示为已导入。

这类文件里有一个 pickle，其中可以指定要运行的代码。Studio 不运行它，只执行一组固定的指令；`torch.save` 保存张量所用名称以外的，一律拒绝。以下文件不能导入，都会说明原因：

- 除权重外还有 Studio 不认识的内容，或含有代码。
- 完整的训练状态（优化器、步数等）。请在训练软件里单独导出 LoRA。
- 不含 LoRA 的权重。
- 已损坏的文件。PyTorch 1.6 起的 zip 格式有校验和；更早的格式发现不了数值被改动。
- TorchScript、压缩过或大端序的文件，稀疏、量化和 complex128 张量，以及转换结果超过 8 GB 的文件。

IndexTTS 的 LoRA 和条件向量把设置写在 safetensors 的元数据里，所以不接受 PyTorch 格式。

### 缺少说话人嵌入的 Qwen3 LoRA

缺少 `speaker_embedding.safetensors` 时，Studio 用已安装的同规格底模里的说话人编码器，从训练时的参考音频重新提取（见[引擎](engines_zh.md#提取说话人嵌入)）。训练文件夹里有 `train*.jsonl`、且其中 `ref_audio` 指向的文件存在时，会预先选好这个文件，由用户确认或另选。整段音频都会用到，Studio 能解码的格式都可以。没有底模时，同一个对话框里可以下载。训练项目只会被读取；补全后的结果在导入前放在临时文件夹里。

### 删除

删除资产会永久删除它的文件夹。
