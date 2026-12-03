#!/usr/bin/env python3
"""Package the checked-out commit: python3 scripts/package_release.py."""

import io
import os
import re
import subprocess
import sys
import tempfile
import zipfile
from pathlib import Path, PurePosixPath

ROOT = Path(__file__).resolve().parent.parent
ADDON = "FoxFrames"
DIRECTORIES = {"Assets", "Components", "Libs", "Modules", "Settings"}
FILES = {"Core.lua", "FoxFrames.toc", "embeds.xml", "README.md", "CHANGELOG.md",
         "LICENSE", "THIRD_PARTY_NOTICES.md"}


def git(*args):
    return subprocess.check_output(["git", "-C", str(ROOT), *args])


def included(name):
    parts = PurePosixPath(name).parts
    if any(part in {".git", ".DS_Store", ".AppleDouble", ".LSOverride", "__MACOSX"}
           or part.startswith("._") for part in parts):
        return False
    if parts[-1].endswith("Dev.toc"):
        return False
    return (len(parts) > 1 and parts[0] in DIRECTORIES
            or len(parts) == 1 and (name in FILES or name.endswith(".png")))


def main():
    commit = git("rev-parse", "--verify", "HEAD^{commit}").decode().strip()
    toc = git("show", f"{commit}:{ADDON}.toc").decode("utf-8")
    versions = re.findall(r"^##[ \t]*Version:[ \t]*(\S+)[ \t\r]*$", toc, re.MULTILINE)
    if len(versions) != 1 or not re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9._-]*", versions[0]):
        raise ValueError(f"{ADDON}.toc must contain exactly one safe version")

    data = git("archive", "--format=zip", f"--prefix={ADDON}/", commit)
    with zipfile.ZipFile(io.BytesIO(data)) as source:
        entries = [item for item in source.infolist()
                   if not item.is_dir() and included(item.filename[len(ADDON) + 1:])]
        names = {item.filename[len(ADDON) + 1:] for item in entries}
        missing = FILES - names
        missing |= {directory + "/" for directory in DIRECTORIES
                    if not any(name.startswith(directory + "/") for name in names)}
        if missing:
            raise ValueError("Missing package inputs: " + ", ".join(sorted(missing)))

        builds = ROOT / "builds"
        builds.mkdir(exist_ok=True)
        destination = builds / f"{ADDON}-{versions[0]}.zip"
        with tempfile.TemporaryDirectory(dir=builds) as temporary:
            output = Path(temporary) / "package.zip"
            with zipfile.ZipFile(output, "w") as archive:
                for item in entries:
                    archive.writestr(item, source.read(item))
            os.link(output, destination)
    print(f"Packaged {commit} -> {destination}")


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, subprocess.CalledProcessError, zipfile.BadZipFile) as error:
        print(f"Packaging failed: {error}", file=sys.stderr)
        sys.exit(1)
