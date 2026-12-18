#!/usr/bin/env python3
"""Fails when a Markdown document lacks its Chinese companion or the reverse.

Every tracked `<name>.md` needs a `<name>_zh.md` in the same folder, and every `<name>_zh.md`
needs a `<name>.md`. Third-party sources, build output, the icon tool folders and the root agent
instructions (`AGENTS.md`, `CLAUDE.md`) are skipped.
Run it from anywhere inside the repository.
"""
from __future__ import annotations

import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SKIPPED = re.compile(r"^(third_party/|build/|tool/icon_font/|tool/icons/|(AGENTS|CLAUDE)\.md$)")


def main() -> int:
    listing = subprocess.run(
        ["git", "-C", str(ROOT), "ls-files", "-z", "--cached", "--others", "--exclude-standard",
         "--", "*.md"],
        capture_output=True, text=True, encoding="utf-8",
    )
    if listing.returncode:
        print("git ls-files failed", file=sys.stderr)
        return 1
    documents = sorted({p for p in listing.stdout.split("\0") if p and not SKIPPED.match(p)})
    known = {d.lower() for d in documents}
    problems = []
    for document in documents:
        if document.endswith("_zh.md"):
            partner = document[: -len("_zh.md")] + ".md"
            if partner.lower() not in known:
                problems.append(f"{document} has no English document {partner}")
        else:
            partner = document[: -len(".md")] + "_zh.md"
            if partner.lower() not in known:
                problems.append(f"{document} has no Chinese companion {partner}")
    if problems:
        for problem in problems:
            print(problem, file=sys.stderr)
        print(f"{len(problems)} document(s) are not paired", file=sys.stderr)
        return 1
    print(f"All {len(documents)} documents are paired")
    return 0


if __name__ == "__main__":
    sys.exit(main())
