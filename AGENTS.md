# Agent instructions

TTS Studio is a Windows desktop app: a Flutter UI (`lib/`), a Rust core (`rust/`) joined to it by flutter_rust_bridge, and C++ inference engines (`engines/`) built from the `third_party/audio.cpp` submodule. The Python converter in `tool/convert/` also builds on Linux.

## Checks

- Run `python tool/check.py` before each commit. It chooses the checks from the changed files, and its plan is the required scope. `python tool/check.py --plan` prints the plan without running it.
- Run more only when asked or before a release (`--all`, or `--only <group>`).
- CI runs the same script, so a check that passes locally is the check CI runs.
- Packaging, real-model synthesis and GUI runs are acceptance work, not routine checks.
- Build folders are persistent so unchanged dependencies are not compiled again: `build/<engine>/`, `build/soxr/`, `rust/target/` and `.dart_tool/`. Reuse them. Never delete them, and never build checks in a fresh or temporary folder.

## Layout and rules

- Documents are in `docs/`. They are English, each with a Chinese companion named `<name>_zh.md`; change both together. `AGENTS.md` and `CLAUDE.md` are not documents.
- Bridge rule: after changing `rust/src/api/**`, run `flutter_rust_bridge_codegen generate` and commit the regenerated `lib/src/rust/**` and `rust/src/frb_generated.rs`. Never edit generated files by hand.
- After changing `lib/intl/*.i18n.yaml`, run `dart run slang`. Riverpod outputs (`*.g.dart`) come from `dart run build_runner build --delete-conflicting-outputs`.
- Dart tests use `RustLib.initMock`; they do not load the Rust library.
- Prefer Python scripts under `tool/` to platform-specific scripts. PowerShell is used only where a Windows toolchain needs it (engine builds, packaging).
