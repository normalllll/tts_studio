# Releasing

[简体中文](release_zh.md)

Two GitHub Actions workflows live in `.github/workflows/`.

## Check workflow

`check.yml` runs on every push to `main` and on every pull request. A newer run for the same branch cancels the older one. The rules for which checks a change needs are in `tool/check.py` (see [building.md](building.md)); the `changes` job runs it against the pull request base (or the push's previous commit) and each job below runs only when its group is selected, with `python tool/check.py --only <group>`.

| Job | Runner | Group |
|---|---|---|
| `rust` | `windows-2025` | `rust`, plus the bridge code generation check when the bridge changed. Rust build output is cached with `Swatinem/rust-cache`; the code generator is installed at the version pinned in `pubspec.yaml`. |
| `flutter` | `windows-2025` | `flutter`. Rust compilation goes through sccache. |
| `converter-linux` | hosted Ubuntu | `converter-native`. Compilation goes through sccache. |
| `engines` | `windows-2025` | `engines`, under the Visual Studio developer shell. Compilation goes through sccache. |
| `docs` | hosted Ubuntu | `docs` |
| `tools` | hosted Ubuntu | `sdk`, `icons` and `converter`; no submodules or compiler. The icon tests run only where `tool/icon_font/.venv` exists, so they are skipped here. |

Only the converter and engine jobs check out submodules. sccache is keyed by file content, so unchanged `audio.cpp` sources are cache hits in a fresh checkout. If the base commit is unknown, every group runs.

## Release workflow

`release.yml` runs when a tag matching `v*` is pushed, and on manual dispatch with the boolean `publish_release`. A dispatch from a branch builds everything and uploads the artifacts (kept for 14 days) but publishes nothing.

| Job | Runner | Output |
|---|---|---|
| `validate` | hosted Ubuntu | The version `x.y.z` taken from the `x.y.z+n` in `pubspec.yaml`. For a tag push the tag must be `v` plus the full pubspec version. |
| `build-windows-cpu` | hosted `windows-2025` | `tts-studio-<x.y.z>-windows-x64-cpu.zip` and `tts-studio-convert-<x.y.z>-windows-x64.zip`, both from `tool/package.ps1 -Variant cpu`. |
| `build-convert-linux` | hosted Ubuntu | `tts-studio-convert-<x.y.z>-linux-x64.tar.gz`, built with `tool/convert/build.py` and `tool/convert/package.py`. The job extracts the archive and runs `audiocpp_gguf --help` and `convert.py --help` from it. |
| `publish` | hosted Ubuntu | Runs only for a tag push, or a dispatch on a tag with `publish_release` set. Checks that all three assets exist and are non-empty, then creates a **draft** GitHub Release with them. The CUDA package is added to the draft afterwards, together with the CPU package of the same build (see below). |

The release body is `docs/release-notes/<x.y.z>.md` when that file exists, otherwise a one-line placeholder. Releases are always created as drafts and published by hand.

The workflows check out with `submodules: recursive`; the relative submodule URL resolves to the `audio.cpp` fork next to this repository.

## Cutting a release

1. Set `version: x.y.z+n` in `pubspec.yaml` and the same `x.y.z` in `rust/Cargo.toml`.
2. Add `docs/release-notes/<x.y.z>.md` and `docs/release-notes/<x.y.z>_zh.md`, starting from `unreleased.md` and `unreleased_zh.md` there, which collect what users must know about the next version. Remove those two.
3. Commit and push to `main`; wait for the check workflow to pass.
4. Tag the commit `vx.y.z` and push the tag.
5. When the workflow is done, build and upload the application packages as described under "Application packages".
6. Open the draft release, check the four assets and the notes, and publish it.

To rehearse without tagging, run the release workflow from the Actions tab or with `gh workflow run release.yml -f publish_release=false`.

## Application packages

The CUDA package is built on a Windows machine, not by the workflow, whose runners have no CUDA Toolkit. The same build also gives the CPU package, which replaces the one from the workflow, so both packages have the same engine programs. After the workflow has created the draft release from the pushed tag, build and upload both from a clean checkout of that tag:

```powershell
git checkout v<x.y.z+n>
git submodule update --init --recursive
./tool/package.ps1 -Variant all -ReleaseTag v<x.y.z+n>
```

Run it in a Visual Studio Developer PowerShell. The machine needs:

- Visual Studio with the C++ x64 tools, including CMake, Ninja and `dumpbin`
- the CUDA Toolkit, with `CUDA_PATH` pointing at it (`bin/nvcc.exe` must exist)
- Flutter at the version pinned in `.github/actions/setup/action.yml`
- Rust (`rustup` and `cargo`); `rustup` fetches the toolchain named in `rust/rust-toolchain.toml`
- `git`
- Python 3.10 or newer
- the GitHub CLI `gh`, signed in with write access to the repository

With `-ReleaseTag`, `tool/package.ps1` refuses to start unless HEAD is the commit of the tag, no tracked file is modified, the tag equals `v` plus the full pubspec version, and a GitHub release with that tag exists. It builds as usual, then uploads `tts-studio-<x.y.z>-windows-x64-cuda.zip` and `tts-studio-<x.y.z>-windows-x64-cpu.zip` to that release, replacing assets of the same name. It refuses an archive over 2 GiB, the size limit of a release asset. The converter packages are not uploaded again; the workflow has attached them.
