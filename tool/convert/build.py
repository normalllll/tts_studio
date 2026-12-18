#!/usr/bin/env python3
"""Builds the native GGUF writer, audiocpp_gguf, from the audio.cpp submodule for CPU only.

Only the model families that convert.py handles are compiled in.

usage: python tool/convert/build.py <outdir> [--jobs N]

Needs cmake, ninja and a C++17 compiler: gcc or clang on Linux, Visual Studio with the C++ tools on
Windows (its environment is entered automatically unless cl is already on PATH).
On Windows the executable and the C++ runtime DLLs it loads are written to <outdir>; on Linux the
binary links libstdc++ and libgcc statically.
"""
from __future__ import annotations

import argparse
import glob
import os
import shutil
import stat
import subprocess
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
WINDOWS = os.name == "nt"
MODELS = "qwen3_tts;index_tts2;irodori_tts;irodori_tts_v5"


def fail(message: str) -> None:
    sys.exit(f"error: {message}")


def run(command: list[str], **kwargs) -> None:
    result = subprocess.run(command, **kwargs)
    if result.returncode:
        fail(f"{command[0]} failed with exit code {result.returncode}")


def require_tools() -> None:
    for tool in ("cmake", "ninja"):
        if not shutil.which(tool):
            fail(f"{tool} is required but not found on PATH")


def audio_cpp_source() -> Path:
    source = REPO / "third_party" / "audio.cpp"
    if not (source / "CMakeLists.txt").is_file():
        run(["git", "-C", str(REPO), "submodule", "update", "--init", "third_party/audio.cpp"])
    status = subprocess.run(
        ["git", "-C", str(REPO), "submodule", "status", "third_party/audio.cpp"],
        capture_output=True, text=True,
    ).stdout
    if status.startswith("+"):
        print("warning: third_party/audio.cpp is not at the commit this repository records; "
              "using it as it is", file=sys.stderr)
    return source


def enter_msvc_environment() -> None:
    """Makes cl and the runtime redistributable folder available to this process."""
    if shutil.which("cl") and os.environ.get("VCToolsRedistDir"):
        return
    vswhere = Path(os.environ.get("ProgramFiles(x86)", r"C:\Program Files (x86)")) \
        / "Microsoft Visual Studio" / "Installer" / "vswhere.exe"
    if not vswhere.is_file():
        fail("cl is not on PATH and vswhere.exe was not found; "
             "install Visual Studio with the C++ desktop workload or run from a Developer PowerShell")
    found = subprocess.run(
        [str(vswhere), "-latest", "-products", "*",
         "-requires", "Microsoft.VisualStudio.Component.VC.Tools.x86.x64",
         "-property", "installationPath"],
        capture_output=True, text=True,
    ).stdout.strip()
    if not found:
        fail("no Visual Studio with the C++ x64 tools found; install the C++ desktop workload")
    vcvars = Path(found.splitlines()[0]) / "VC" / "Auxiliary" / "Build" / "vcvars64.bat"
    if not vcvars.is_file():
        fail(f"{vcvars} is missing")
    # cmd strips the outer quotes of the whole command line.
    dumped = subprocess.run(
        f'cmd /c ""{vcvars}" >nul && set"', capture_output=True, text=True, errors="replace",
    )
    if dumped.returncode:
        fail(f"{vcvars} failed")
    for line in dumped.stdout.splitlines():
        name, separator, value = line.partition("=")
        if separator and name:
            os.environ[name] = value
    if not shutil.which("cl") or not os.environ.get("VCToolsRedistDir"):
        fail(f"cl.exe is not available after running {vcvars}")


def copy_msvc_runtime(destination: Path) -> None:
    """Copies the C++ runtime DLLs the executable loads, so it runs without the Redistributable."""
    redist = Path(os.environ["VCToolsRedistDir"]) / "x64"
    copied = 0
    for folder in redist.glob("Microsoft.VC*.CRT"):
        for pattern in ("vcruntime140*.dll", "msvcp140*.dll"):
            for dll in folder.glob(pattern):
                shutil.copy2(dll, destination)
                copied += 1
    if not copied:
        fail(f"no C++ runtime DLLs found under {redist}")


def build(out: Path, jobs: int) -> None:
    if WINDOWS:
        enter_msvc_environment()
    require_tools()
    source = audio_cpp_source()
    build_dir = REPO / "build" / "convert" / ("windows" if WINDOWS else "linux")
    options = [
        "-DCMAKE_BUILD_TYPE=Release",
        "-DAUDIOCPP_MODEL_SET=custom", f"-DAUDIOCPP_MODELS={MODELS}",
        "-DAUDIOCPP_DEPLOYMENT_BUILD=ON", "-DAUDIOCPP_BUILD_NATIVE_MODEL_MANAGER=OFF",
        "-DENGINE_ENABLE_CUDA=OFF", "-DENGINE_ENABLE_VULKAN=OFF", "-DENGINE_ENABLE_NATIVE_CPU=OFF",
        "-DENGINE_ENABLE_OPENMP=OFF", "-DGGML_OPENMP=OFF", "-DBUILD_SHARED_LIBS=OFF",
    ]
    if WINDOWS:
        # The audio.cpp sources are UTF-8, which MSVC does not assume under every system code page.
        os.environ["CFLAGS"] = "/utf-8"
        os.environ["CXXFLAGS"] = "/utf-8"
    else:
        options.append("-DCMAKE_EXE_LINKER_FLAGS=-static-libstdc++ -static-libgcc")
    run(["cmake", "-S", str(source), "-B", str(build_dir), "-G", "Ninja", *options])
    run(["cmake", "--build", str(build_dir), "--target", "audiocpp_gguf", "--parallel", str(jobs)])

    name = "audiocpp_gguf.exe" if WINDOWS else "audiocpp_gguf"
    binary = next(
        (p for p in sorted(build_dir.rglob(name))
         if p.is_file() and (WINDOWS or os.access(p, os.X_OK))),
        None,
    )
    if binary is None:
        fail(f"the build produced no {name}")
    out.mkdir(parents=True, exist_ok=True)
    target = out / name
    shutil.copy2(binary, target)
    if WINDOWS:
        copy_msvc_runtime(out)
    else:
        target.chmod(target.stat().st_mode | stat.S_IRWXU | stat.S_IRGRP | stat.S_IXGRP
                     | stat.S_IROTH | stat.S_IXOTH)
        subprocess.run(["strip", str(target)], check=False)
    print(f"audiocpp_gguf written to {out}")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("outdir", type=Path)
    parser.add_argument("--jobs", type=int, default=8 if WINDOWS else (os.cpu_count() or 4),
                        help="parallel build jobs")
    args = parser.parse_args()
    if not 1 <= args.jobs <= 64:
        parser.error("--jobs must be between 1 and 64")
    build(args.outdir.resolve(), args.jobs)


if __name__ == "__main__":
    main()
