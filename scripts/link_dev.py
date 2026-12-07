#!/usr/bin/env python3
"""Generate this addon's Dev TOC and link it into the WoW AddOns folders."""

import argparse
import os
import re
import sys
import uuid
from pathlib import Path


ADDON = "FoxFrames"
CLIENTS = ("_retail_", "_forever_")
FOX_ADDONS = {"FoxFrames", "FoxBar", "FoxAuras"}


def dev_toc(manifest):
    source = manifest.read_text(encoding="utf-8")
    source, titles = re.subn(r"(?m)^(##\s*Title:\s*)([^\r\n]+)", r"\g<1>\g<2> |cffff5555[Dev]|r", source)
    source, versions = re.subn(r"(?m)^(##\s*Version:\s*)([^\r\n]+)", r"\g<1>\g<2>-dev", source)
    if titles != 1 or versions != 1:
        raise ValueError(f"{manifest} must have exactly one title and version")
    source = source.replace(f"AddOns\\{ADDON}\\", f"AddOns\\{ADDON}Dev\\")
    source = re.sub(r"(?m)^##\s*X-Curse-Project-ID:.*\n?", "", source)

    def add_dev_dependencies(match):
        names = [name.strip() for name in match.group(2).split(",")]
        return match.group(1) + ", ".join(names + [f"{name}Dev" for name in names if name in FOX_ADDONS])

    return re.sub(r"(?m)^(##\s*OptionalDeps:\s*)([^\r\n]+)", add_dev_dependencies, source)


def setup(project, wow_dir, check=False):
    project = project.expanduser().resolve()
    wow_dir = wow_dir.expanduser().resolve()
    manifest = project / f"{ADDON}.toc"
    if not manifest.is_file():
        raise ValueError(f"Project or {manifest.name} not found at {project}")
    dev_manifest = project / f"{ADDON}Dev.toc"
    if dev_manifest.is_symlink() or (dev_manifest.exists() and not dev_manifest.is_file()):
        raise ValueError(f"Refusing to overwrite non-file Dev TOC: {dev_manifest}")
    contents = dev_toc(manifest)
    bases = (project.parent, project.parent.parent)
    old_targets = {project, *(base / ADDON for base in bases)}
    allowed_targets = old_targets | {base / f"{ADDON}Dev" for base in bases}
    allowed_targets = {target.resolve() for target in allowed_targets}
    old_targets = {target.resolve() for target in old_targets}
    links, obsolete = [], []
    for client in CLIENTS:
        addon_dir = wow_dir / client / "Interface" / "AddOns"
        if not addon_dir.is_dir():
            raise ValueError(f"AddOns directory not found: {addon_dir}")
        link = addon_dir / f"{ADDON}Dev"
        if link.is_symlink():
            if link.resolve() not in allowed_targets:
                raise ValueError(f"Symlink points to an unexpected location: {link} -> {os.readlink(link)}")
        elif link.exists():
            raise ValueError(f"Refusing to replace a non-symlink: {link}")
        links.append(link)
        old_link = addon_dir / ADDON
        if old_link.is_symlink() and old_link.resolve() in old_targets:
            obsolete.append(old_link)
    if check:
        return
    temporary = dev_manifest.with_name(f".{dev_manifest.name}.{uuid.uuid4().hex}.tmp")
    try:
        temporary.write_text(contents, encoding="utf-8")
        os.replace(temporary, dev_manifest)
    finally:
        if temporary.exists():
            temporary.unlink()
    print(f"Generated {dev_manifest}")
    for link in links:
        if link.is_symlink() and link.resolve() == project:
            print(f"Already linked: {link} -> {project}")
            continue
        temporary = link.with_name(f".{link.name}.{uuid.uuid4().hex}.tmp")
        try:
            temporary.symlink_to(project, target_is_directory=True)
            os.replace(temporary, link)
        finally:
            if temporary.is_symlink():
                temporary.unlink()
        print(f"Linked {link} -> {project}")
    for link in obsolete:
        link.unlink()
        print(f"Removed old addon link: {link}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--project-dir", type=Path, default=Path(__file__).resolve().parent.parent)
    parser.add_argument("--wow-dir", type=Path, default=Path("/Applications/World of Warcraft"))
    parser.add_argument("--check", action="store_true", help="validate without making changes")
    args = parser.parse_args()
    try:
        setup(args.project_dir, args.wow_dir, args.check)
    except (OSError, ValueError) as error:
        print(f"Failed to set up {ADDON} Dev: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
