#!/usr/bin/env python3
"""Sanity-checks the FoxFrames release manifest.

Checks that every file listed in FoxFrames.toc exists, that no addon source file
is missing from the TOC, and that CHANGELOG.md has an entry for the TOC version.
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TOC = ROOT / "FoxFrames.toc"
CHANGELOG = ROOT / "CHANGELOG.md"
SOURCE_DIRS = ("Modules", "Components", "Settings")
SOURCE_EXTENSIONS = {".lua", ".xml"}


def read_toc(path):
    version = None
    files = []
    for raw in path.read_text(encoding="utf-8").splitlines():
        line = raw.strip()
        if not line:
            continue
        match = re.match(r"##\s*Version:\s*(.+)", line)
        if match:
            version = match.group(1).strip()
        if line.startswith("#"):
            continue
        files.append(line.replace("\\", "/"))
    return version, files


def main():
    errors = []
    version, files = read_toc(TOC)

    if not version:
        errors.append("FoxFrames.toc has no ## Version line")

    listed = set()
    for name in files:
        listed.add(name)
        if not (ROOT / name).is_file():
            errors.append(f"Listed in TOC but missing on disk: {name}")

    # embeds.xml pulls in the libraries, so only addon-owned folders are checked.
    for folder in SOURCE_DIRS:
        for path in sorted((ROOT / folder).rglob("*")):
            if path.suffix not in SOURCE_EXTENSIONS:
                continue
            relative = path.relative_to(ROOT).as_posix()
            if relative not in listed:
                errors.append(f"On disk but not in TOC: {relative}")

    if version:
        if not CHANGELOG.is_file():
            errors.append("CHANGELOG.md is missing")
        elif f"## {version}" not in CHANGELOG.read_text(encoding="utf-8"):
            errors.append(f"CHANGELOG.md has no '## {version}' entry")

    if errors:
        print("Release check failed:")
        for error in errors:
            print(f"  - {error}")
        return 1

    print(f"Release check passed (version {version}, {len(files)} TOC entries).")
    return 0


if __name__ == "__main__":
    sys.exit(main())
