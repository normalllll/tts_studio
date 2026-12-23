#!/usr/bin/env python3
"""Convert original model weights to the native-precision GGUF a TTS Studio engine loads.

qwen3tts needs only Python. The other conversions need an environment with torch and
safetensors (the one used for LoRA training works). Nothing is installed automatically.

  python convert.py qwen3tts --source <Qwen3-TTS-12Hz-1.7B-Base directory>
  python convert.py indextts --source <IndexTTS-2.5 checkpoints> [--campplus <campplus_cn_common.bin>]
  python convert.py irodori --source <Irodori v4 checkpoint directory> --codec <DACVAE weights.pth>
  python convert.py irodori-v5 --source <Irodori v5 checkpoint directory> --codec <DACVAE weights.pth>
"""

import sys

if sys.version_info < (3, 10):
    sys.exit("error: Python 3.10 or newer is required (this is %d.%d)" % sys.version_info[:2])

import argparse
import importlib
import os
import shutil
import subprocess
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
EXE_SUFFIX = ".exe" if os.name == "nt" else ""

DEFAULT_NAMES = {
    "qwen3tts": "qwen3-tts-12hz-1.7b-base.gguf",
    "indextts": "index-tts-2.5.gguf",
    "irodori": "irodori-tts-v4.1-small.gguf",
    "irodori-v5": "irodori-tts-v5-small.gguf",
}

# The models whose conversion runs Python scripts that import torch and safetensors.
NEEDS_TORCH = {"indextts", "irodori", "irodori-v5"}


class ConvertError(Exception):
    pass


def find_converter(explicit):
    """The native GGUF writer: --converter, else the one next to this script."""
    if explicit:
        path = Path(explicit).expanduser()
        if not path.is_file():
            raise ConvertError(f"--converter does not exist: {path}")
        return path.resolve()
    path = HERE / f"audiocpp_gguf{EXE_SUFFIX}"
    if path.is_file():
        return path
    raise ConvertError(
        f"audiocpp_gguf{EXE_SUFFIX} was not found next to convert.py; "
        "pass --converter <path>, or build it with tool/convert/build.py"
    )


def find_scripts():
    """The converter scripts: converters/ of the package, else the audio.cpp submodule of a checkout."""
    for candidate in (HERE / "converters", HERE.parent.parent / "third_party" / "audio.cpp" / "tools" / "gguf"):
        if (candidate / "index_tts2_5_convert.py").is_file():
            return candidate
    raise ConvertError("the converter scripts were not found: expected converters/ next to convert.py")


def check_python_modules(python):
    missing = []
    for name in ("torch", "safetensors"):
        try:
            importlib.import_module(name)
        except Exception:  # a broken install fails with more than ImportError
            missing.append(name)
    if missing:
        requirements = HERE / "requirements.txt"
        command = (
            f'"{python}" -m pip install -r "{requirements}"'
            if requirements.is_file()
            else f'"{python}" -m pip install torch safetensors'
        )
        raise ConvertError(
            f"this Python ({python}) cannot import: {', '.join(missing)}. Install them with:\n  {command}\n"
            "A CPU build of torch is enough."
        )


def resolve_existing(path, label):
    candidate = Path(path).expanduser()
    if not candidate.exists():
        raise ConvertError(f"{label} does not exist: {candidate}")
    return candidate.resolve()


def run(command, cwd):
    printable = " ".join(f'"{part}"' if " " in str(part) else str(part) for part in command)
    print(f"+ {printable}", flush=True)
    result = subprocess.run([str(part) for part in command], cwd=cwd)
    if result.returncode:
        raise ConvertError(f"{Path(str(command[0])).name} failed with exit code {result.returncode}")


def copy_linked_directory(directory, destination):
    """The directory itself, or a copy with real files when it holds symbolic links."""
    files = [path for path in directory.rglob("*") if path.is_file() or path.is_symlink()]
    if not any(path.is_symlink() for path in files):
        return directory
    for path in files:
        target = destination / path.relative_to(directory)
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(path, target)
    return destination


def convert(args):
    converter = find_converter(args.converter)
    source = resolve_existing(args.source, "--source")
    output = Path(args.output).expanduser() if args.output else Path("models") / DEFAULT_NAMES[args.model]
    output = Path(os.path.abspath(output))
    if output.exists() and not args.overwrite:
        raise ConvertError(f"{output} exists; pass --overwrite to replace it")

    if args.model in NEEDS_TORCH:
        check_python_modules(sys.executable)
    scripts = find_scripts() if args.model in NEEDS_TORCH else None
    codec = campplus = None
    if args.model in ("irodori", "irodori-v5"):
        if not args.codec:
            raise ConvertError(f"{args.model} needs --codec (the Semantic-DACVAE weights)")
        codec = resolve_existing(args.codec, "--codec")
    if args.model == "indextts" and args.campplus:
        campplus = resolve_existing(args.campplus, "--campplus")

    output.parent.mkdir(parents=True, exist_ok=True)
    # The working directory sits beside the output so the finished file is moved, not copied.
    # The converter searches up from it for model specs and otherwise uses the ones compiled in.
    work = Path(tempfile.mkdtemp(prefix=".convert-", dir=output.parent))
    try:
        run_conversion(args, converter, source, output, scripts, codec, campplus, work)
    finally:
        shutil.rmtree(work, ignore_errors=True)
    print(f"Wrote {output}")


def run_conversion(args, converter, source, output, scripts, codec, campplus, work):
    if args.model == "qwen3tts":
        run(
            [converter, "--family", "qwen3_tts",
             "--input", f"model_weights={source / 'model.safetensors'}",
             "--input", f"speech_tokenizer_weights={source / 'speech_tokenizer' / 'model.safetensors'}",
             "--root", source, "--type", "orig", "--output", output, "--overwrite"],
            cwd=work,
        )
    elif args.model == "indextts":
        options = ["--campplus-checkpoint", campplus] if campplus else []
        run(
            [sys.executable, scripts / "index_tts2_5_convert.py", "--model-dir", source, "--output-dir", work / "index",
             "--run-converter", converter, "--type", "orig", *options],
            cwd=work,
        )
        os.replace(work / "index" / "index-tts2_5-orig.gguf", output)
    else:
        codec_weights = codec
        # The converters read safetensors; the published codec is a PyTorch checkpoint.
        if codec.suffix != ".safetensors":
            codec_weights = work / "dacvae.safetensors"
            run(
                [sys.executable, scripts / "irodori_tts" / "irodori_tts_dacvae_prepare.py",
                 "--input", codec, "--output", codec_weights],
                cwd=work,
            )
        # The converter resolves links and then looks for the tokenizer beside the resolved
        # weights, which a Hugging Face cache snapshot keeps elsewhere.
        checkpoint = copy_linked_directory(source, work / "checkpoint")
        # The generations are separate model families with a converter each.
        family = "irodori_tts_v5" if args.model == "irodori-v5" else "irodori_tts"
        run(
            [sys.executable, scripts / family / f"{family}_convert.py",
             "--model", checkpoint / "model.safetensors", "--codec", codec_weights, "--output", output,
             "--type", "orig", "--converter", converter, "--overwrite"],
            cwd=work,
        )


def main():
    parser = argparse.ArgumentParser(
        description="Convert original model weights to the native-precision GGUF a TTS Studio engine loads.",
        epilog="Needs a Python with torch and safetensors for indextts, irodori and irodori-v5.",
    )
    parser.add_argument("model", choices=sorted(DEFAULT_NAMES), help="the model family to convert")
    parser.add_argument("--source", required=True, metavar="DIR", help="directory of the original weights")
    parser.add_argument("--codec", metavar="PATH", help="irodori, irodori-v5: the Semantic-DACVAE weights (.pth or .safetensors)")
    parser.add_argument("--campplus", metavar="PATH", help="indextts: campplus_cn_common.bin, when it is not at <source>/hf_cache/campplus/")
    parser.add_argument("--output", metavar="PATH", help="GGUF file to write (default: models/<model name>.gguf under the current directory)")
    parser.add_argument("--overwrite", action="store_true", help="replace the output file if it exists")
    parser.add_argument("--converter", metavar="PATH", help="the audiocpp_gguf executable (default: the one next to convert.py)")
    args = parser.parse_args()

    try:
        convert(args)
    except ConvertError as error:
        print(f"error: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
