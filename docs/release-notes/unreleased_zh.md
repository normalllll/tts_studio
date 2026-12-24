[English](unreleased.md)

# 下个版本

## 训练结果

- LoRA 的 `.bin`、`.pt` 和 `.pth` 文件可以直接导入，不需要 Python 和 PyTorch。文件夹和 zip 都可以。
- Qwen3-TTS LoRA 缺少说话人嵌入时，软件用已安装的底模重新提取，只需确认训练时用的参考音频，不再需要训练项目的 Python 环境。

## 升级

- 引擎程序现在都放在 `bin/engines/`，共用一份 CUDA 动态库，安装包和安装后的体积都小了很多。
- 把这个版本解压覆盖到旧版本后，可以删除 `bin/qwen3tts/`、`bin/indextts/` 和 `bin/irodori/` 三个文件夹。它们已不再使用，CUDA 版中约占 2 GB。设置、LoRA 模型、参考音频、历史记录和底模都不在里面。
- 从 CUDA 版换成 CPU 版时，请先删除 `bin/engines/` 再解压，否则旧版本的 CUDA 动态库会留在那里。
- 软件里不再有 Python。命令行模型转换移到单独下载的 TTS Studio 工具箱，不再提供 `tts-studio-convert-*` 压缩包；「模型」页安装模型不受影响。旧版本留下的 `tool/` 文件夹可以删除。
- 软件不再带 Python 引擎的 SDK。自己接入的 Python 引擎需要 `tts_studio_engine.py`：把它从 TTS Studio 工具箱的 `sdk/python/` 复制到引擎文件夹。缺少时，「引擎」页会说明放在哪里。旧版本留下的 `sdk/` 文件夹可以删除。
