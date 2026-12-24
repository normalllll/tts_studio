"""Completes Qwen3-TTS LoRA training results with the Python of a training project.

Studio runs this with the project's interpreter as
`python -I -B export_lora.py <task> <request.json>`. The last line of standard
output is the result as JSON. Tasks:

  check    reports the versions of Python and the given modules
  speaker  computes the speaker embedding of a Qwen3-TTS LoRA from audio

Nothing is installed and nothing outside the output path is written.
"""

import json
import os
import sys


class Problem(Exception):
    def __init__(self, code, detail=""):
        super().__init__(code, detail)
        self.code = code
        self.detail = detail


def check(request):
    import importlib.util

    try:
        from importlib import metadata
    except ImportError:
        metadata = None
    modules = {}
    for name in request["modules"]:
        version = None
        if importlib.util.find_spec(name) is not None:
            version = "?"
            for package in (name, name.replace("_", "-")):
                try:
                    version = metadata.version(package)
                    break
                except Exception:
                    pass
        modules[name] = version
    return {"python": list(sys.version_info[:3]), "modules": modules}


def speaker(request):
    import glob

    import librosa
    import torch
    from safetensors import safe_open
    from safetensors.torch import save_file

    from qwen_tts.core.models.configuration_qwen3_tts import Qwen3TTSConfig
    from qwen_tts.core.models.modeling_qwen3_tts import Qwen3TTSSpeakerEncoder, mel_spectrogram

    # Only the speaker encoder is needed, a small part of the model.
    prefix = "speaker_encoder."
    state = {}
    for path in sorted(glob.glob(os.path.join(glob.escape(request["base"]), "*.safetensors"))):
        with safe_open(path, framework="pt") as file:
            for key in file.keys():
                if key.startswith(prefix):
                    state[key[len(prefix):]] = file.get_tensor(key)
    if not state:
        raise Problem("base", request["base"])
    with open(os.path.join(request["base"], "config.json"), encoding="utf-8") as file:
        config = Qwen3TTSConfig(**json.load(file))
    encoder = Qwen3TTSSpeakerEncoder(config.speaker_encoder_config)
    encoder.load_state_dict(state)
    encoder = encoder.to(torch.bfloat16).eval()

    try:
        audio, _ = librosa.load(request["audio"], sr=24000, mono=True)
    except Exception as error:
        print(error, file=sys.stderr)
        raise Problem("audio", os.path.basename(request["audio"]))
    if len(audio) < 2400:
        raise Problem("audio", os.path.basename(request["audio"]))
    with torch.inference_mode():
        mel = mel_spectrogram(
            torch.from_numpy(audio).unsqueeze(0),
            n_fft=1024,
            num_mels=128,
            sampling_rate=24000,
            hop_size=256,
            win_size=1024,
            fmin=0,
            fmax=12000,
        ).transpose(1, 2)
        embedding = encoder(mel.to(torch.bfloat16))[0]
    if not torch.isfinite(embedding).all():
        raise Problem("audio", os.path.basename(request["audio"]))
    embedding = embedding.contiguous().clone()
    save_file({"target_speaker_embedding": embedding}, request["output"], metadata={"format": "pt"})
    return {}


def main():
    task, path = sys.argv[1:]
    with open(path, encoding="utf-8") as file:
        request = json.load(file)
    try:
        result = {"check": check, "speaker": speaker}[task](request)
    except Problem as problem:
        result = {"problem": problem.code, "detail": problem.detail}
    except ImportError as error:
        print(error, file=sys.stderr)
        result = {"problem": "modules", "detail": error.name or str(error)}
    print("\n" + json.dumps(result), flush=True)


main()
