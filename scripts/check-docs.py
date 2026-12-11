#!/usr/bin/env python3
"""Fail if README.md has a broken local link, a missing anchor, or the docs and
the code disagree with packages.txt.

    python3 scripts/check-docs.py

Relative paths are resolved from the repo root. Anchors are compared with
GitHub's heading-to-anchor rule, enough for the ASCII headings this repo uses.
"""

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DOC = ROOT / "README.md"
AGENTS = ROOT / "AGENTS.md"
PACKAGES = ROOT / "packages.txt"

# Package names are only allowed in packages.txt and the prose docs; scripts
# must read the manifest.
PKG_RE = re.compile(
    r"\bcom\.(?:jio|rjil|jiostb|aksys)\.[a-z0-9_]+(?:\.[a-z0-9_]+)*"
)


def anchor(text: str) -> str:
    text = text.strip().lower()
    text = re.sub(r"[^a-z0-9 _-]", "", text)
    return text.replace(" ", "-")


def read_packages() -> dict[str, set[str]]:
    groups: dict[str, set[str]] = {}
    seen: dict[str, str] = {}
    for number, raw in enumerate(PACKAGES.read_text(encoding="utf-8").splitlines(), 1):
        line = raw.split("#", 1)[0].strip()
        if not line:
            continue
        fields = line.split()
        if len(fields) != 2:
            raise ValueError(f"{PACKAGES.name}:{number}: expected 'group package'")
        group, package = fields
        if package in seen:
            raise ValueError(
                f"{PACKAGES.name}:{number}: {package} is already in '{seen[package]}'"
            )
        seen[package] = group
        groups.setdefault(group, set()).add(package)
    return groups


def check_packages() -> tuple[list[str], int]:
    errors: list[str] = []
    try:
        groups = read_packages()
    except (OSError, ValueError) as exc:
        return [f"packages: {exc}"], 0

    core = groups.get("core", set())
    strict = groups.get("strict", set())
    every = core | strict
    if not core:
        errors.append("packages: no 'core' group in packages.txt")
    if not strict:
        errors.append("packages: no 'strict' group in packages.txt")

    docs = {
        "README.md": (DOC.read_text(encoding="utf-8"), every),
        "AGENTS.md": (AGENTS.read_text(encoding="utf-8"), core),
        "llms.txt": ((ROOT / "llms.txt").read_text(encoding="utf-8"), set()),
        "windows/TESTING.md": (
            (ROOT / "windows" / "TESTING.md").read_text(encoding="utf-8"), set()
        ),
    }
    for name, (text, expected) in docs.items():
        found = set(PKG_RE.findall(text))
        for package in sorted(found - every):
            errors.append(f"packages: {name} mentions unknown package {package}")
        for package in sorted(expected - found):
            errors.append(f"packages: {name} is missing {package}")

    # The scripts must read packages.txt instead of copying the list.
    code = list((ROOT / "scripts").glob("*.sh"))
    code += list((ROOT / "scripts").glob("*.py"))
    code += list((ROOT / "windows").glob("*.ps1"))
    for path in code:
        hardcoded = set(PKG_RE.findall(path.read_text(encoding="utf-8")))
        for package in sorted(hardcoded):
            errors.append(
                f"packages: {path.relative_to(ROOT)} hardcodes {package}; "
                "read packages.txt instead"
            )
    return errors, len(every)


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

    errors = [f"MISSING {item}" for item in missing]
    package_errors, package_count = check_packages()
    errors += package_errors
    if errors:
        for item in errors:
            print(item)
        return 1
    print(f"docs: OK ({len(links)} links, {len(headings)} headings, "
          f"{package_count} packages)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
