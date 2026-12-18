#!/usr/bin/env python3
"""Regenerates the icon font and lib/app/icons.g.dart from tool/icons.

usage: python tool/generate_ui_icons.py [--generator-root DIR] [--dart dart]

The generator runs in its own virtual environment, DIR/.venv; see tool/icon_font/README.md.
"""
from __future__ import annotations

import argparse
import shutil
import subprocess
import sys
from pathlib import Path

APP_ROOT = Path(__file__).resolve().parents[1]


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("--generator-root", type=Path, default=APP_ROOT / "tool" / "icon_font")
    parser.add_argument("--dart", default="dart")
    args = parser.parse_args()

    root = args.generator_root.resolve()
    python = next((p for p in (root / ".venv" / "Scripts" / "python.exe", root / ".venv" / "bin" / "python")
                   if p.is_file()), None)
    if python is None:
        print("Prepare the fixed tool environment first; see tool/icon_font/README.md.", file=sys.stderr)
        return 1
    dart = shutil.which(args.dart) or args.dart
    steps = [
        ("Icon generation", [
            str(python), str(root / "generate.py"), "build",
            "--source", "tool/icons/svg", "--map", "tool/icons/codepoints.csv",
            "--family", "StudioIcons", "--class-name", "StudioIcons",
            "--font", "assets/fonts/StudioIcons.ttf", "--dart", "lib/app/icons.g.dart",
            "--license", "tool/icons/LICENSE", "--review", "build/icon-review",
        ]),
        ("Generated Dart formatting", [dart, "format", "lib/app/icons.g.dart"]),
    ]
    for description, command in steps:
        if subprocess.run(command, cwd=APP_ROOT).returncode:
            print(f"{description} failed", file=sys.stderr)
            return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
