# Engines

[简体中文](engines_zh.md)

The four built-in engines are independent C++ programs built on audio.cpp (GGML) and need no Python at run time. The programs and the libraries they share are in `bin/engines/`; each engine still runs in a process of its own. Each one loads a single-file GGUF model in native precision, installed on the Models page or created with the [converter](../tool/convert/README.md). The engine's launch settings (model file, device, precision) are edited on the Engines page before starting it. Parameters are declared by the engines themselves, so this page describes behavior rather than listing them.

Engines read reference audio, LoRAs and other user files as library assets ([asset format](assets.md)). An asset whose kind, family or base model does not match the engine is rejected with an explanation. Parameters that accept reference audio also accept a plain WAV file.

Precision options are common to all engines: "Weight precision" (FP32, BF16, FP16, Q8_0, for Qwen3-TTS also Auto; the default differs per engine), and "TF32", off by default. A LoRA is merged into the weights in native precision before they are converted to the chosen precision. BF16 and TF32 need an RTX 30 series GPU or newer; if the GPU lacks support the engine fails to start and names the options that work.

With the device set to Auto an engine uses the first supported NVIDIA GPU and otherwise the CPU. When the computer has an NVIDIA GPU that cannot be used, for example because the driver is too old or a CUDA file is missing, the engine still starts on the CPU and Studio shows why. A GPU chosen explicitly must work, or the engine does not start.

## Qwen3-TTS (`qwen3tts`)

Runs the [Qwen3-TTS](https://github.com/QwenLM/Qwen3-TTS) 12Hz Base models.

- **LoRA model:** choosing a `qwen3_voice` asset needs no reference audio. It is imported from a checkpoint of the Qwen3-TTS LoRA training script ([asset format](assets.md#importing)). It carries a speaker, a default language and a default LoRA scale, which a request can override. The engine reuses the Base weights and creates an inference session per LoRA and scale.
- **Semantic reference:** off by default with a LoRA. Combines LoRA, the trained speaker embedding, reference codes and the transcript. A clip can influence accent as well as phrasing. Use its actual words, not the target line. Experimental continuation can reuse or re-encode the previous complete short chunk (up to 8 seconds); newlines, capped chunks and new requests reset it.
- **Reference audio (zero-shot):** without a LoRA, the engine clones from reference audio. With a transcript it continues the reference's phrasing (ICL); without one it uses only the speaker embedding. Reference assets bring their own transcript; for a plain WAV file the `ref_text` parameter ("Reference text") is used. When Japanese reference audio speaks Chinese, the transcript garbles words and leaving it out gives correct speech; English reference audio speaking Chinese is not affected. This is a trait of the model: the official implementation does the same. Reference audio that is not 24 kHz is resampled with the `soxr.dll` next to the engine programs.
- **Base model id:** `qwen3-tts-12hz-1.7b-base` or `qwen3-tts-12hz-0.6b-base`, following the loaded model. A LoRA must have been trained on the same Base model as the engine.
- **Long text:** text is split into segments no longer than the "segment length" parameter. Each segment's generation limit is estimated from its character count; a generation that does not stop is cut at the limit and the result card says which segment.
- **Precision:** weight precision (Auto by default, BF16 native, FP32, FP16, Q8_0), compute precision (FP32 by default, BF16) and TF32. Auto reads the compute capability of the GPU from the driver: BF16 from 8.0 (RTX 30 series) and on the CPU, FP16 below; `describe` reports the result as `weight_precision`. FP32 compute is the faster mode on CUDA. BF16 compute reproduces the BF16 activations of the PyTorch implementation exactly and is slower, because every intermediate result is rounded separately. GGML enables TF32 for cuBLAS by default, which changes the sampled codes, so the engine sets `NVIDIA_TF32_OVERRIDE=0` while TF32 is off. FP32 weights and compute with TF32 off give a fully FP32 pipeline that is closest to the reference Python implementation; FP32 weights take about twice the memory of BF16 weights and are slower.
- **Cancel:** checked between frames.

### Extracting a speaker embedding

A Qwen3-TTS LoRA needs the speaker embedding it was trained with. When a training result lacks `speaker_embedding.safetensors`, the engine program computes it from the reference audio of the training, using the speaker encoder in the installed Base model. It runs on the CPU, needs no GPU or CUDA library, opens no port and reads only the encoder's weights.

```powershell
bin/engines/qwen3tts.exe --extract-speaker --request C:\work\request.json
```

The request is a UTF-8 JSON file with full paths; unknown fields are ignored:

```json
{
  "protocol": 1,
  "model": "C:/studio/models/qwen3-tts-12hz-1.7b-base.gguf",
  "audio": "C:/work/reference.wav",
  "output": "C:/work/speaker_embedding.safetensors"
}
```

- **Audio:** a WAV file of any sample rate, used from beginning to end like in training, with a minimum of 0.1 seconds. Channels are averaged, and rates other than 24 kHz are resampled with soxr HQ, as librosa does. The training script itself accepts only 24 kHz.
- **Output:** what the training script saves: the tensor `target_speaker_embedding`, BF16, one dimension of 2048 values with the 1.7B model and 1024 with the 0.6B model. Importing the LoRA renames the tensor to `speaker_embedding`, the name the engine reads. The folder must exist. An existing file is replaced, and only once the new one is complete.
- **Base model:** must be the size the LoRA was trained on. The program does not know the LoRA; `dimension` in the result tells the size.

Standard output has one UTF-8 JSON object; logs go to standard error. Success is `{"event":"done","seconds":7.49,"dimension":2048}` with the length of the audio and exit code 0. Failure is `{"event":"error","code":"...","message":"..."}` with another exit code:

| `code` | Meaning |
|---|---|
| `bad_request` | The request file cannot be read or a value in it is invalid. |
| `model_missing` | The model file does not exist. |
| `model_invalid` | The model file is damaged or not a Qwen3-TTS Base model. |
| `audio_invalid` | The audio cannot be read, is not a WAV file or gives no usable embedding. |
| `audio_too_short` | The audio is shorter than 0.1 seconds. |
| `write_failed` | The output cannot be written. |
| `library_missing`, `library_mismatch` | A library beside the program is missing, or damaged or from another build. |
| `internal` | Anything else, such as too little memory. |

To cancel, end the process. It also ends when the process named in `TTS_STUDIO_PARENT_PID` does.

## IndexTTS 2.5 (`indextts`)

Runs [IndexTTS 2.5](https://github.com/index-tts/index-tts). The GGUF contains the emotion model.

- **LoRA and reference audio:** base model id `index-tts-2.5`. Reference audio alone is enough (zero-shot); a LoRA or condition vector still needs it.
  - Reference audio (required): a reference asset or a WAV file. It sets the voice and manner of speaking; audio beyond 15 seconds is not used.
  - Condition vector: a `gpt_condition` asset (a trained safetensors with the tensor `cond`, F32 `[3,1280]`). It replaces the GPT conditioning prefix entirely, so emotion settings have no effect and the result card says so. The acoustic part still uses the reference audio's spectrum and timbre.
  - S2Mel LoRA: an `s2mel_lora` asset (an acoustic-model adapter with `r` and `alpha` in its metadata). Strength 1 is alpha/r; empty uses the asset's default strength, or 1. It can be combined with a condition vector. Changing the LoRA or strength rebuilds the inference session; changing the condition vector does not.
- **Emotion:** follow the reference audio, infer it from the text (the emotion model loads on first use), pick one of eight emotions, or take it from another audio file. "Emotion strength" is a mixing ratio for another audio, the weight scaled by the official bias factors (capped at 0.8) for a chosen emotion, and a multiplier of the inferred weights (truncated to four decimals) for text inference.
- **Language:** detected automatically: kana means Japanese, Han characters mean Chinese, otherwise English.
- **Long text:** split by sentence, then merged into groups of at most 60 text tokens; a long sentence over the "maximum text length per segment" is split again. Silence is inserted between groups and segments, and the end gets a 20 ms fade-out.
- **Reference trimming:** silence at the edges of the reference audio is cut before synthesis, leaving a small margin. A pause at the end of the reference makes the model produce seconds of silence at the start of short sentences.
- **Runaway generation:** for Chinese and Japanese the duration is estimated from the text (Japanese Han characters count two beats). A generation longer than twice the estimate is treated as runaway and redone with a new seed, at most twice; if it still runs away, one more attempt is made with a new seed and only the model's limit of 1500 codes. Long pauses at the start of a sentence also reach the estimate, and cutting there would discard the speech that follows. Reaching 1500 reports which group was truncated. English and Spanish have only the 1500-code limit. A fixed seed reproduces the whole process, retries included.
- **Cancel:** takes effect between generations. There is no recognition-based quality check.
- **Differences from the official Python implementation:** Japanese text is not tokenized into words, and Spanish text is not normalized for numbers and symbols.
- **Precision:** weight precision FP32 (native, default), BF16, FP16, Q8_0. Convolution weights use FP16 when FP16 is chosen and FP32 otherwise.

## Irodori-TTS v4 (`irodori`)

Runs [Irodori-TTS](https://github.com/Aratako/Irodori-TTS) Japanese models: v4.1 Small (default), v4.1 Small MF and v4 Large. The "model file" launch setting selects the model. MF models use a fixed 4 steps with guidance distilled into the model, so step count and guidance strength are not shown.

- **LoRA and reference audio:** pick from the library. Reference audio alone works (zero-shot), and so does choosing nothing.
  - LoRA: a `lora` asset (PEFT adapter). Strength 1 is the training alpha/r; empty uses the asset's default, or 1. It works only with the architecture it was trained for (Small with Small, Large with Large); a Small LoRA also works on MF. Changing the LoRA or strength rebuilds the inference session.
  - Speaker embedding: a `speaker_embedding` asset (a Speaker Inversion safetensors) in place of reference audio.
  - Reference audio: a reference asset or a WAV file; beyond the model's reference length limit only the beginning is used.
- **Base model id:** `irodori-v4.1-small` (including MF) or `irodori-v4-large`.
- **Long text:** text over about 120 characters is split by sentence, and long sentences by comma. A pause is inserted between segments, the seed of each segment is the previous one plus one, and a requested duration does not apply to split text. A segment lasts at most 30 seconds. Cancel takes effect between segments.
- **Precision:** FP32 (native, default), BF16, FP16, Q8_0; the codec follows, and uses FP32 when BF16 is chosen. A short sentence takes about 6 GB of GPU memory with v4.1 Small (FP32) and about 5 GB with v4 Large (Q8_0). Longer audio is encoded and decoded in windows to limit memory.
- **Differences from Irodori-TTS-Desktop:** no speaker strength and no multiple candidates; reference audio takes one file; no watermark.

## Irodori-TTS v5 (`irodori-v5`)

Runs v5 Small (default) and v5 Small MF. It shares the program `bin/engines/irodori.exe` with the v4 engine: its `engine.json` passes its own parameter declaration with `--params`, as every engine does, and selects the generation with `--generation v5`. In audio.cpp the generations are separate model families (`irodori_tts` and `irodori_tts_v5`). Each engine accepts only models of its own generation; a wrong choice fails to start and names the engine to use. The published MF model does not support voice descriptions.

- **LoRA and reference audio:** reference audio alone works (zero-shot). At most one of reference audio, speaker embedding and voice description; with none, the voice is unconstrained. Reference audio and speaker embedding work as in v4. A voice description describes the voice itself in Japanese; it is hidden and ignored when a reference or embedding is selected. LoRAs must be trained for v5; a Small LoRA also works on MF.
- **Style description:** describes tone, emotion and speed in Japanese, and can be combined with any of these.
- **Text tags:** bracket tags such as `[笑い]` stand for non-verbal sounds or events. Range tags such as `<whisper>…</whisper>` change how the enclosed text is read: `whisper`, `emphasis`, `soft`, `fast`, `slow`, `stress`, `forceful`.
- **Continuation:** with a reference asset that has a transcript, generated speech continues after it and the output contains only the new content. The target audio is at most 59 seconds.
- **Guidance:** text, voice description, style description, speaker and tags each have a guidance strength. Voice description, style description and tag guidance apply only to diffusion steps at or after their own starting time.
- **Long text:** split as in v4 but never inside a tag; a segment lasts at most 60 seconds. Continuation applies to the first segment only.
- **Base model id:** `irodori-v5-small` (including MF).
- **Model file:** only files converted with `irodori-v5`.
