#!/usr/bin/env python3
"""Decides which checks a change needs and runs them.

The rules below are the only copy: agents run this script before a commit and CI runs it to pick
its jobs. A change is the union of the commits since the merge base with the upstream branch
(origin/main when there is none), staged and unstaged edits, and untracked files that are not
ignored. Every changed file is matched against the path rules; a group runs when any file hits it.

usage: python tool/check.py [--plan] [--base REF] [--only GROUP[,GROUP...]] [--all] [--github-output]

  (no option)       plan and run the checks
  --plan            print the groups with the files that triggered each; run nothing
  --base REF        compare REF..HEAD only (CI)
  --only GROUPS     run exactly these groups, scoped by the changed files when there are any
  --all             run every group in full
  --github-output   write `<group>=true|false` lines to $GITHUB_OUTPUT; implies --plan
"""
from __future__ import annotations

import argparse
import hashlib
import os
import re
import shutil
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
WINDOWS = os.name == "nt"

GROUPS = ["bridge", "rust", "flutter", "converter", "converter-native", "engines", "docs", "sdk",
          "icons", "package"]
ENGINES = ["qwen3tts", "indextts", "irodori"]

# Path rules, matched in this order; a file may hit several groups. `**` crosses folders, `*` does
# not; a pattern starting with `!` removes matching files from its group. `all` is not a check of
# its own: it runs every group in full.
RULES: list[tuple[str, list[str]]] = [
    ("bridge", ["rust/src/api/**", "rust/src/frb_generated.rs", "lib/src/rust/**",
                "flutter_rust_bridge.yaml", "pubspec.yaml"]),
    # The Rust tests read the engine manifests; irodori-v5 has no sources, only manifests.
    ("rust", ["rust/**", "engines/*/engine.json", "engines/*/params.json", "engines/irodori-v5/**"]),
    ("flutter", ["lib/**", "test/**", "assets/**", "hook/**", "windows/**", "pubspec.yaml",
                 "analysis_options.yaml", "build.yaml", "tool/automation_entry.dart"]),
    # The Python converter needs no compiler; building audiocpp_gguf is the native group.
    ("converter", ["tool/convert/**", "!tool/convert/build.py"]),
    ("converter-native", ["tool/convert/build.py", ".gitmodules", "third_party/audio.cpp"]),
    # Engine builds depend on sources and build files only.
    ("engines", ["engines/**/*.cpp", "engines/**/*.h", "engines/**/CMakeLists.txt",
                 "engines/**/build.ps1", "engines/common/**", "engines/audio-cpp.ps1",
                 "tool/msvc.ps1", "third_party/audio.cpp", ".gitmodules"]),
    ("docs", ["**/*.md"]),
    ("sdk", ["sdk/**"]),
    ("icons", ["tool/icon_font/**", "tool/generate_ui_icons.py"]),
    ("package", ["tool/package.ps1"]),
    ("all", ["tool/check.py", ".github/workflows/check.yml", ".github/workflows/release.yml",
             ".github/actions/**", "tool/ci/**"]),
]

# Files that need no check.
IGNORED = [".gitignore", ".gitattributes", ".metadata", "tool/icons/**"]

# A bridge change implies the Rust and Flutter checks; a native converter change also runs the
# Python checks.
IMPLIES = {"bridge": ["rust", "flutter"], "converter-native": ["converter"]}


def glob_regex(pattern: str) -> re.Pattern[str]:
    out, i = "", 0
    while i < len(pattern):
        if pattern.startswith("**/", i):
            out += "(?:.*/)?"
            i += 3
        elif pattern.startswith("**", i):
            out += ".*"
            i += 2
        elif pattern[i] == "*":
            out += "[^/]*"
            i += 1
        else:
            out += re.escape(pattern[i])
            i += 1
    return re.compile(out + r"\Z")


def compile_patterns(patterns: list[str]) -> tuple[list[re.Pattern[str]], list[re.Pattern[str]]]:
    return ([glob_regex(p) for p in patterns if not p.startswith("!")],
            [glob_regex(p[1:]) for p in patterns if p.startswith("!")])


COMPILED_RULES = [(g, *compile_patterns(ps)) for g, ps in RULES]
COMPILED_IGNORED = [glob_regex(p) for p in IGNORED]


def say(text: str = "") -> None:
    print(text, flush=True)


def git(*args: str, check: bool = True) -> str:
    done = subprocess.run(["git", "-C", str(ROOT), *args], capture_output=True, text=True,
                          encoding="utf-8")
    if check and done.returncode:
        sys.exit(f"git {' '.join(args)} failed: {done.stderr.strip()}")
    return done.stdout if done.returncode == 0 else ""


def git_list(*args: str) -> list[str] | None:
    """Runs a git command that lists paths with -z; None when it fails."""
    done = subprocess.run(["git", "-C", str(ROOT), *args, "-z"], capture_output=True)
    if done.returncode:
        return None
    return [p for p in done.stdout.decode("utf-8", "surrogateescape").split("\0") if p]


def changed_files(base: str | None) -> tuple[list[str], str, str | None]:
    """Returns the changed paths, what they are compared with, and why every group must run
    instead (None when the comparison worked)."""
    diff = ["diff", "--name-only", "--no-renames"]   # a rename lists both paths
    if base:
        files = git_list(*diff, f"{base}..HEAD")
        if files is None:
            return [], f"{base}..HEAD", f"cannot compare with {base}"
        return sorted(set(files)), f"{base}..HEAD", None
    upstream = None
    for candidate in ("@{upstream}", "origin/main"):
        if git("rev-parse", "--verify", "--quiet", candidate + "^{commit}", check=False).strip():
            upstream = candidate
            break
    if not upstream:
        return [], "nothing", "there is no upstream branch and no origin/main"
    merge_base = git("merge-base", "HEAD", upstream, check=False).strip()
    if not merge_base:
        return [], upstream, f"no merge base with {upstream} (shallow history or unrelated branches)"
    parts = [git_list(*diff, f"{merge_base}..HEAD"), git_list(*diff, "HEAD"),
             git_list("ls-files", "--others", "--exclude-standard")]
    if any(part is None for part in parts):
        return [], upstream, "git could not list the changed files"
    files = {path for part in parts for path in part}
    return sorted(files), f"merge base with {upstream} plus the working tree", None


class Plan:
    def __init__(self) -> None:
        self.files: dict[str, list[str]] = {g: [] for g in GROUPS}
        self.implied: dict[str, list[str]] = {g: [] for g in GROUPS}
        self.full: set[str] = set()   # groups that must run in full
        self.unmatched: list[str] = []
        self.ignored: list[str] = []
        self.changed: list[str] = []
        self.all_files: list[str] = []

    @property
    def groups(self) -> list[str]:
        return [g for g in GROUPS if self.files[g] or self.implied[g]]


def make_plan(files: list[str], everything: bool) -> Plan:
    plan = Plan()
    plan.changed = files
    run_all = everything
    for path in files:
        hit = [g for g, include, exclude in COMPILED_RULES
               if any(p.match(path) for p in include) and not any(p.match(path) for p in exclude)]
        # Markdown is documentation wherever it sits; no build or test reads it.
        if path.lower().endswith(".md"):
            hit = ["docs"]
        matched_all = "all" in hit
        if matched_all:
            run_all = True
            hit.remove("all")
            plan.all_files.append(path)
        for g in hit:
            plan.files[g].append(path)
        if not hit and not matched_all:
            if any(p.match(path) for p in COMPILED_IGNORED):
                plan.ignored.append(path)
            else:
                plan.unmatched.append(path)
    for g, implied in IMPLIES.items():
        if plan.files[g]:
            for other in implied:
                plan.implied[other].append(g)
    if plan.unmatched:
        run_all = True
    if run_all:
        for g in GROUPS:
            plan.implied[g].append("all")
            plan.full.add(g)
    return plan


def describe(plan: Plan) -> None:
    if not plan.changed:
        say("No changed files.")
    for g in GROUPS:
        if not (plan.files[g] or plan.implied[g]):
            continue
        reasons = [f"implied by {', '.join(plan.implied[g])}"] if plan.implied[g] else []
        if plan.files[g]:
            reasons.append(f"{len(plan.files[g])} file(s)")
        say(f"{g}: " + "; ".join(reasons))
        for path in plan.files[g][:20]:
            say(f"    {path}")
        if len(plan.files[g]) > 20:
            say(f"    ... and {len(plan.files[g]) - 20} more")
    if plan.all_files:
        say("all: " + ", ".join(plan.all_files))
    if plan.unmatched:
        say("Files that match no rule, so every group runs:")
        for path in plan.unmatched:
            say(f"    {path}")
    if plan.ignored:
        say(f"Files that need no check: {len(plan.ignored)}")


# ---- Checks -------------------------------------------------------------------------------------

class Failure(Exception):
    pass


class Skip(Exception):
    pass


def run(command: list[str], cwd: Path = ROOT) -> None:
    resolved = shutil.which(command[0]) or command[0]
    say(f"$ {' '.join(command)}")
    code = subprocess.run([resolved, *command[1:]], cwd=cwd).returncode
    if code:
        raise Failure(f"`{' '.join(command)}` exited with {code}")


def content_hash(path: Path) -> str:
    """Hashes a file without line endings and the generator timestamp line."""
    text = path.read_bytes().replace(b"\r\n", b"\n")
    kept = [line for line in text.split(b"\n") if not line.startswith(b"/// Built on ")]
    return hashlib.sha256(b"\n".join(kept)).hexdigest()


def listing(paths: list[str]) -> list[Path]:
    found: list[Path] = []
    for item in paths:
        target = ROOT / item
        if target.is_file():
            found.append(target)
        elif target.is_dir():
            found.extend(sorted(p for p in target.rglob("*") if p.is_file()))
    return found


def regenerate_and_compare(patterns: list[str], what: str, command: list[str]) -> None:
    """Runs a generator and fails when its output differs from the files on disk. The files are
    always put back as they were, bytes and modification times, so the check never leaves the tree
    dirty and never makes a later build see changed inputs."""
    def files_now() -> list[Path]:
        found: list[Path] = []
        for pattern in patterns:
            found.extend(listing([pattern]) if "*" not in pattern
                         else sorted(ROOT.glob(pattern)))
        return found

    original = {f: (f.read_bytes(), f.stat().st_mtime_ns) for f in files_now()}
    before = {f.relative_to(ROOT).as_posix(): content_hash(f) for f in original}
    drift: list[str] = []
    try:
        run(command)
        after = {f.relative_to(ROOT).as_posix(): content_hash(f) for f in files_now()}
        drift = sorted(p for p in before.keys() | after.keys() if before.get(p) != after.get(p))
    finally:
        for f in files_now():
            if f not in original:
                f.unlink()
        for f, (data, mtime) in original.items():
            if not f.exists() or f.read_bytes() != data:
                f.write_bytes(data)
            os.utime(f, ns=(mtime, mtime))
    if drift:
        raise Failure(f"{what} differ from the generator output; regenerate them with "
                      f"`{' '.join(command)}` and commit:\n    " + "\n    ".join(drift))


def pinned_bridge_version() -> str:
    text = (ROOT / "pubspec.yaml").read_text(encoding="utf-8")
    match = re.search(r"^\s*flutter_rust_bridge:\s*([^\s#]+)", text, re.M)
    if not match:
        raise Failure("pubspec.yaml does not pin flutter_rust_bridge")
    return match.group(1).strip("'\"")


def check_bridge(plan: Plan) -> None:
    version = pinned_bridge_version()
    install = f"cargo install flutter_rust_bridge_codegen --version {version} --locked"
    if not shutil.which("flutter_rust_bridge_codegen"):
        raise Failure(f"flutter_rust_bridge_codegen is not installed; run: {install}")
    reported = subprocess.run(["flutter_rust_bridge_codegen", "--version"], capture_output=True,
                              text=True).stdout
    if version not in reported:
        raise Failure(f"flutter_rust_bridge_codegen is `{reported.strip()}`, pubspec.yaml pins "
                      f"{version}; run: {install}")
    regenerate_and_compare(["lib/src/rust", "rust/src/frb_generated.rs"], "generated bridge files",
                           ["flutter_rust_bridge_codegen", "generate"])


def check_rust(plan: Plan) -> None:
    manifest = ["--manifest-path", "rust/Cargo.toml"]
    failures = []
    for command in (["cargo", "fmt", *manifest, "--check"],
                    ["cargo", "clippy", *manifest, "--all-targets", "--locked", "--", "-D", "warnings"],
                    ["cargo", "test", *manifest, "--locked"]):
        try:
            run(command)
        except Failure as error:
            failures.append(str(error))
    if failures:
        raise Failure("; ".join(failures))


def pid_alive(pid: int) -> bool:
    """True when the process exists and is a Python interpreter."""
    if WINDOWS:
        done = subprocess.run(["tasklist", "/FI", f"PID eq {pid}", "/FO", "CSV", "/NH"],
                              capture_output=True, text=True)
        return "python" in done.stdout.lower()
    done = subprocess.run(["ps", "-p", str(pid), "-o", "comm="], capture_output=True, text=True)
    return "python" in done.stdout.lower()


SKIP_MARKER = ROOT / ".dart_tool" / "skip-rust-build"


def remove_stale_marker() -> None:
    """The marker makes the Native Assets hook skip the Rust build while its owner is running;
    one whose owner is gone must not outlive it."""
    try:
        owner = int(SKIP_MARKER.read_text().strip())
    except (OSError, ValueError):
        owner = 0
    if SKIP_MARKER.exists() and not (owner and pid_alive(owner)):
        SKIP_MARKER.unlink(missing_ok=True)


def check_flutter(plan: Plan) -> None:
    if any(p.startswith("lib/intl/") for p in plan.files["flutter"]):
        # `dart run slang` reads build.yaml like the build_runner builder and does not rewrite the
        # Riverpod outputs.
        regenerate_and_compare(["lib/intl/translations*.g.dart"], "generated translations",
                               ["dart", "run", "slang"])
    failures = []
    try:
        run(["flutter", "analyze"])
    except Failure as error:
        failures.append(str(error))
    # Dart tests use a mock bridge, so the Native Assets hook skips the Rust build for them unless
    # Rust or the hook changed. hook/build.dart treats the marker as a dependency, so removing it
    # makes the next real build run the hook again from Cargo's incremental state.
    skip = "rust" not in plan.groups and not any(p.startswith("hook/") for p in plan.files["flutter"])
    if skip:
        SKIP_MARKER.parent.mkdir(parents=True, exist_ok=True)
        SKIP_MARKER.write_text(str(os.getpid()))
        say("Rust did not change: the Native Assets hook skips the Rust build for the Dart tests.")
    try:
        run(["flutter", "test"])
    except Failure as error:
        failures.append(str(error))
    finally:
        SKIP_MARKER.unlink(missing_ok=True)
    if failures:
        raise Failure("; ".join(failures))


def check_converter(plan: Plan) -> None:
    files = sorted((ROOT / "tool/convert").glob("*.py"))
    run([sys.executable, "-m", "py_compile", *(f.relative_to(ROOT).as_posix() for f in files)])
    run([sys.executable, "tool/convert/convert.py", "--help"])


def check_converter_native(plan: Plan) -> None:
    out = "build/convert-out"
    run([sys.executable, "tool/convert/build.py", out])
    exe = f"{out}/audiocpp_gguf" + (".exe" if WINDOWS else "")
    run([exe, "--help"])
    run([sys.executable, "tool/convert/convert.py", "--converter", exe, "--help"])


def affected_engines(plan: Plan) -> list[str]:
    if "engines" in plan.full:
        return list(ENGINES)
    found: set[str] = set()
    for path in plan.files["engines"]:
        parts = path.split("/")
        if parts[0] == "engines" and len(parts) > 2 and parts[1] in ENGINES + ["irodori-v5"]:
            found.add("irodori" if parts[1] == "irodori-v5" else parts[1])
        else:
            return list(ENGINES)   # shared code, the audio.cpp submodule or an unknown folder
    return [e for e in ENGINES if e in found] or list(ENGINES)


def check_engines(plan: Plan) -> None:
    if not WINDOWS:
        raise Skip("the engine build scripts are PowerShell scripts for Windows")
    pwsh = shutil.which("pwsh")
    if not pwsh:
        raise Failure("pwsh (PowerShell 7) is required to build the engines")
    failures = []
    for engine in affected_engines(plan):
        say(f"Engine: {engine}")
        script = (f". '{ROOT / 'tool/ci/vs-shell.ps1'}' | Out-Null; "
                  f"& '{ROOT / 'engines' / engine / 'build.ps1'}' -PortableCpu "
                  f"-InstallDir 'build/check/{engine}'; exit $LASTEXITCODE")
        try:
            run(["pwsh", "-NoProfile", "-NonInteractive", "-Command", script])
        except Failure as error:
            failures.append(f"{engine}: {error}")
    if failures:
        raise Failure("; ".join(failures))


def check_docs(plan: Plan) -> None:
    run([sys.executable, "tool/ci/check_doc_pairs.py"])


def check_sdk(plan: Plan) -> None:
    files = sorted((ROOT / "sdk").rglob("*.py"))
    run([sys.executable, "-m", "py_compile", *(f.relative_to(ROOT).as_posix() for f in files)])


def check_icons(plan: Plan) -> None:
    run([sys.executable, "-m", "py_compile", "tool/generate_ui_icons.py"])
    folder = ROOT / "tool" / "icon_font"
    python = folder / ".venv" / ("Scripts/python.exe" if WINDOWS else "bin/python")
    if not python.exists():
        raise Skip("tool/icon_font/.venv does not exist (see tool/icon_font/README.md)")
    run([str(python), "-m", "unittest", "discover", "-s", "tool/icon_font"])


def check_package(plan: Plan) -> None:
    say("Packaging is verified by the release workflow, or locally with "
        "`pwsh tool/package.ps1 -Variant cpu`.")
    raise Skip("verified by the release workflow")


RUNNERS = {
    "bridge": check_bridge,
    "rust": check_rust,
    "flutter": check_flutter,
    "converter": check_converter,
    "converter-native": check_converter_native,
    "engines": check_engines,
    "docs": check_docs,
    "sdk": check_sdk,
    "icons": check_icons,
    "package": check_package,
}


def run_groups(plan: Plan, groups: list[str]) -> int:
    results: list[tuple[str, str, float]] = []
    for g in groups:
        say(f"\n=== {g} ===")
        started = time.monotonic()
        try:
            RUNNERS[g](plan)
            status = "passed"
        except Skip as skip:
            status = f"skipped ({skip})"
        except Failure as failure:
            say(f"FAILED: {failure}")
            status = "failed"
        except Exception as error:  # a broken tool must not hide the other groups
            say(f"FAILED: {error}")
            status = "failed"
        results.append((g, status, time.monotonic() - started))
    say("\n=== Summary ===")
    width = max(len(g) for g, _, _ in results)
    for g, status, seconds in results:
        say(f"{g:<{width}}  {status:<40}  {seconds:7.1f}s")
    return 1 if any(s == "failed" for _, s, _ in results) else 0


def main() -> int:
    parser = argparse.ArgumentParser(description="Plan and run the checks a change needs.")
    parser.add_argument("--plan", action="store_true", help="print the plan and run nothing")
    parser.add_argument("--base", help="compare REF..HEAD only")
    parser.add_argument("--only", help="comma separated groups to run: " + ", ".join(GROUPS))
    parser.add_argument("--all", action="store_true", help="run every group in full")
    parser.add_argument("--github-output", action="store_true",
                        help="write <group>=true|false to $GITHUB_OUTPUT; implies --plan")
    args = parser.parse_args()

    only = [g for g in (args.only or "").split(",") if g]
    unknown = [g for g in only if g not in GROUPS]
    if unknown:
        parser.error(f"unknown group(s): {', '.join(unknown)}")

    remove_stale_marker()
    fallback = None
    if args.all:
        files, compared = [], "every group (--all)"
    else:
        files, compared, fallback = changed_files(args.base)
    plan = make_plan(files, args.all or fallback is not None)
    if fallback:
        say(f"Every group runs: {fallback}.")
    say(f"Compared with: {compared}")
    describe(plan)

    selected = [g for g in GROUPS if g in only] if only else plan.groups

    if args.github_output:
        target = os.environ.get("GITHUB_OUTPUT")
        text = "".join(f"{g}={'true' if g in plan.groups else 'false'}\n" for g in GROUPS)
        if target:
            with open(target, "a", encoding="utf-8") as handle:
                handle.write(text)
        else:
            say(text.rstrip())
        return 0
    if args.plan:
        say("Plan: " + (", ".join(selected) if selected else "nothing to run"))
        return 0
    if not selected:
        say("No checks needed.")
        return 0
    say("Plan: " + ", ".join(selected))
    return run_groups(plan, selected)


if __name__ == "__main__":
    sys.exit(main())
