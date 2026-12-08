#!/usr/bin/env python3
"""Fail if README.md has a broken local link or a missing anchor.

    python3 scripts/check-docs.py

Relative paths are resolved from the repo root. Anchors are compared with
GitHub's heading-to-anchor rule, enough for the ASCII headings this repo uses.
"""

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DOC = ROOT / "README.md"


def anchor(text: str) -> str:
    text = text.strip().lower()
    text = re.sub(r"[^a-z0-9 _-]", "", text)
    return text.replace(" ", "-")


def main() -> int:
    text = DOC.read_text(encoding="utf-8")

    headings = [anchor(h) for h in re.findall(r"^#+ (.+)$", text, re.M)]
    links = re.findall(r"\]\(([^)]+)\)", text)

    missing = []
    for link in links:
        if link.startswith(("http://", "https://", "mailto:")):
            continue
        if link.startswith("#"):
            if link[1:] not in headings:
                missing.append(f"anchor {link}")
            continue
        path = link.split("#", 1)[0]
        if path and not (ROOT / path).exists():
            missing.append(f"file {link}")

    if missing:
        for item in missing:
            print(f"MISSING {item}")
        return 1
    print(f"docs: OK ({len(links)} links, {len(headings)} headings)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
