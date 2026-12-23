"""Completes LoRA training results with the Python of a training project.

Studio runs this with the project's interpreter as
`python -I -B export_lora.py <task> <request.json>`. The last line of standard
output is the result as JSON. Tasks:

  check    reports the versions of Python and the given modules
  adapter  writes PyTorch LoRA weights as safetensors
  speaker  computes the speaker embedding of a Qwen3-TTS LoRA from audio

Nothing is installed and nothing outside the output path is written. PyTorch
files are read with `weights_only`, which runs no code they contain.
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


def load_tensors(path):
    import pickle

    import torch

    try:
        value = torch.load(path, map_location="cpu", weights_only=True)
    except pickle.UnpicklingError as error:
        print(error, file=sys.stderr)
        raise Problem("unsafe", os.path.basename(path))
    except (EOFError, RuntimeError) as error:
        print(error, file=sys.stderr)
        raise Problem("damaged", os.path.basename(path))
    if not isinstance(value, dict) or not value:
        raise Problem("not_lora", os.path.basename(path))
    if not all(isinstance(k, str) and isinstance(v, torch.Tensor) for k, v in value.items()):
        raise Problem("not_lora", os.path.basename(path))
    if not any("lora_" in key for key in value):
        raise Problem("not_lora", os.path.basename(path))
    return value


def save(tensors, path):
    from safetensors.torch import save_file

    # Copies, because safetensors refuses tensors that share memory.
    tensors = {k: v.detach().cpu().contiguous().clone() for k, v in tensors.items()}
    save_file(tensors, path, metadata={"format": "pt"})


def adapter(request):
    save(load_tensors(request["source"]), request["output"])
    return {}


def speaker(request):
    import glob

    import librosa
    import torch
    from safetensors import safe_open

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
    save({"target_speaker_embedding": embedding}, request["output"])
    return {}


def main():
    task, path = sys.argv[1:]
    with open(path, encoding="utf-8") as file:
        request = json.load(file)
    try:
        result = {"check": check, "adapter": adapter, "speaker": speaker}[task](request)
    except Problem as problem:
        result = {"problem": problem.code, "detail": problem.detail}
    except ImportError as error:
        print(error, file=sys.stderr)
        result = {"problem": "modules", "detail": error.name or str(error)}
    print("\n" + json.dumps(result), flush=True)


main()
