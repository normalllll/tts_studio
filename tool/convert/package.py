#!/usr/bin/env python3
"""Build the model converter package: a zip (Windows) or tar.gz (Linux) of the converter.

  python package.py --converter-dir <dir with audiocpp_gguf> --version 0.1.0 --platform windows-x64 --out <dir>

--converter-dir is the output of build.py: audiocpp_gguf(.exe) and the runtime
libraries it loads. The package holds convert.py, export_voice.py, the converter scripts of the
four supported model families, requirements.txt and the READMEs.
"""

import argparse
import io
import re
import sys
import tarfile
import zipfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
REPO = HERE.parent.parent
GGUF_SCRIPTS = REPO / "third_party" / "audio.cpp" / "tools" / "gguf"

# Converter scripts of the supported models, relative to tools/gguf of audio.cpp.
CONVERTER_SCRIPTS = [
    "index_tts2_5_convert.py",
    "irodori_tts/irodori_tts_convert.py",
    "irodori_tts/irodori_tts_dacvae_prepare.py",
    "irodori_tts_v5/irodori_tts_v5_convert.py",
]
OWN_FILES = ["convert.py", "export_voice.py", "requirements.txt", "README.md", "README_zh.md"]
EXECUTABLE = {"convert.py", "audiocpp_gguf"}
TEXT_SUFFIXES = {".py", ".md", ".txt", ".sh"}


def read_bytes(path):
    data = path.read_bytes()
    # Scripts must run on Linux whatever line endings the working tree has.
    return data.replace(b"\r\n", b"\n") if path.suffix in TEXT_SUFFIXES else data


def collect(converter_dir, windows):
    """(archive path, bytes, executable) for every file of the package."""
    executable_name = "audiocpp_gguf.exe" if windows else "audiocpp_gguf"
    if not (converter_dir / executable_name).is_file():
        raise SystemExit(f"error: {converter_dir} has no {executable_name}")
    entries = []
    for name in OWN_FILES:
        path = HERE / name
        if not path.is_file():
            raise SystemExit(f"error: missing {path}")
        entries.append((name, read_bytes(path), name in EXECUTABLE))
    for relative in CONVERTER_SCRIPTS:
        path = GGUF_SCRIPTS / relative
        if not path.is_file():
            raise SystemExit(f"error: missing {path}; fetch the audio.cpp submodule")
        entries.append((f"converters/{relative}", read_bytes(path), False))
    for path in sorted(converter_dir.iterdir()):
        if path.is_file():
            entries.append((path.name, read_bytes(path), path.name in EXECUTABLE))
    return entries


def write_zip(target, folder, entries):
    with zipfile.ZipFile(target, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as archive:
        for name, data, executable in entries:
            info = zipfile.ZipInfo(f"{folder}/{name}", date_time=(2000, 1, 1, 0, 0, 0))
            info.compress_type = zipfile.ZIP_DEFLATED
            info.external_attr = (0o755 if executable else 0o644) << 16
            archive.writestr(info, data)


def write_tar(target, folder, entries):
    with tarfile.open(target, "w:gz", format=tarfile.PAX_FORMAT) as archive:
        for name, data, executable in entries:
            info = tarfile.TarInfo(f"{folder}/{name}")
            info.size = len(data)
            info.mode = 0o755 if executable else 0o644
            info.mtime = 946684800
            info.uname = info.gname = "root"
            archive.addfile(info, io.BytesIO(data))


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--converter-dir", required=True, type=Path, help="directory holding audiocpp_gguf and its runtime libraries")
    parser.add_argument("--version", required=True, help="x.y.z")
    parser.add_argument("--platform", required=True, choices=["windows-x64", "linux-x64"])
    parser.add_argument("--out", required=True, type=Path, help="directory to write the archive to")
    args = parser.parse_args()
    if not re.fullmatch(r"\d+\.\d+\.\d+", args.version):
        parser.error("--version must look like 0.1.0")

    windows = args.platform == "windows-x64"
    folder = f"tts-studio-convert-{args.version}-{args.platform}"
    entries = collect(args.converter_dir.resolve(), windows)
    args.out.mkdir(parents=True, exist_ok=True)
    target = args.out / (folder + (".zip" if windows else ".tar.gz"))
    (write_zip if windows else write_tar)(target, folder, entries)
    print(f"Wrote {target} ({target.stat().st_size} bytes)")


if __name__ == "__main__":
    sys.exit(main())
