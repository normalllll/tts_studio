# Agent instructions

TTS Studio is a Windows desktop app: a Flutter UI (`lib/`), a Rust core (`rust/`) joined to it by flutter_rust_bridge, and C++ inference engines (`engines/`) built from the `third_party/audio.cpp` submodule. The application contains and runs no Python; the Python scripts in `tool/` serve development.

## Checks

- Run `python tool/check.py` before each commit. It chooses the checks from the changed files, and its plan is the required scope. `python tool/check.py --plan` prints the plan without running it.
- Run more only when asked or before a release (`--all`, or `--only <group>`).
- CI runs the same script, so a check that passes locally is the check CI runs.
- Packaging, real-model synthesis and GUI runs are acceptance work, not routine checks.
- Build folders are persistent so unchanged dependencies are not compiled again: `build/<engine>/`, `build/soxr/`, `rust/target/` and `.dart_tool/`. Reuse them. Never delete them, and never build checks in a fresh or temporary folder.

## Interface rules

- Nothing on screen moves or changes size when a state changes: loading, progress, finishing, failing, hints, selection, hover, playback, figures, enabled buttons, data that arrives later. Only what the user does moves things: scrolling, changing pages, resizing, adding or removing content. What opens on a click opens downwards, below the control that was clicked.
- Give hints, errors and progress a reserved place, or show them over the page with `NoticeHost`. Never insert a line that pushes the rest down. `Steady` and `SteadyLabel` in `lib/shared/steady.dart` keep the room of the largest state; a control that does not apply is disabled rather than removed.
- Progress figures replace each other without animation, at most four times a second, and keep the last known value when a report lacks one. Show them with `FigureText` and `padFigures`, so the words around them stay where they are.
- `test/steady_states.dart` compares positions before and after each change of state. Add new states and pages to it.

## Layout and rules

- Documents are in `docs/`. They are English, each with a Chinese companion named `<name>_zh.md`; change both together. `AGENTS.md` and `CLAUDE.md` are not documents.
- Bridge rule: after changing `rust/src/api/**`, run `flutter_rust_bridge_codegen generate` and commit the regenerated `lib/src/rust/**` and `rust/src/frb_generated.rs`. Never edit generated files by hand.
- After changing `lib/intl/*.i18n.yaml`, run `dart run slang`. Riverpod outputs (`*.g.dart`) come from `dart run build_runner build --delete-conflicting-outputs`.
- Dart tests use `RustLib.initMock`; they do not load the Rust library.
- Prefer Python scripts under `tool/` to platform-specific scripts. PowerShell is used only where a Windows toolchain needs it (engine builds, packaging).
