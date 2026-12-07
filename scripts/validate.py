#!/usr/bin/env python3
"""Validate the addon manifest, source list, and optional release tag."""

from __future__ import annotations

import argparse
import re
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
TOC = ROOT / "ResourceGlow.toc"
VERSION_PATTERN = re.compile(r"^\d+\.\d+\.\d+$")


def fail(message: str) -> int:
    print(f"ERROR: {message}", file=sys.stderr)
    return 1


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--tag", help="also require a tag exactly matching vX.Y.Z")
    parser.add_argument("--require-lua", action="store_true", help="fail if Lua 5.1 compiler is unavailable")
    args = parser.parse_args()

    if not TOC.is_file():
        return fail("ResourceGlow.toc is missing")
    toc = TOC.read_text(encoding="utf-8")
    version_match = re.search(r"(?m)^## Version:\s*(\S+)\s*$", toc)
    interface_match = re.search(r"(?m)^## Interface:\s*(\d+)\s*$", toc)
    if not version_match or not VERSION_PATTERN.fullmatch(version_match.group(1)):
        return fail("TOC version must use X.Y.Z")
    version = version_match.group(1)
    if not interface_match or interface_match.group(1) != "16001":
        return fail("TOC must declare the currently checked WoW Forever interface 16001")
    if args.tag and args.tag != f"v{version}":
        return fail(f"tag {args.tag!r} does not match declared version v{version}")

    changelog = (ROOT / "CHANGELOG.md").read_text(encoding="utf-8") if (ROOT / "CHANGELOG.md").is_file() else ""
    if not re.search(rf"(?m)^## {re.escape(version)}(?:\s|—|$)", changelog):
        return fail(f"CHANGELOG.md has no release notes for version {version}")

    lua_files = []
    for entry in re.findall(r"(?m)^(?!##)([^\s].*\.lua)\s*$", toc):
        path = ROOT / entry.replace("\\", "/")
        if not path.is_file():
            return fail(f"TOC source is missing: {entry}")
        lua_files.append(path)
    if not lua_files:
        return fail("TOC does not list any Lua source files")

    compiler = shutil.which("luac5.1") or shutil.which("luac")
    if args.require_lua and not compiler:
        return fail("Lua 5.1 compiler (luac5.1) is required")
    if compiler:
        for path in lua_files:
            try:
                subprocess.run([compiler, "-p", str(path)], check=True, capture_output=True, text=True)
            except subprocess.CalledProcessError as error:
                return fail(f"Lua syntax error in {path.name}: {error.stderr.strip()}")
        print(f"Lua syntax: {len(lua_files)} files passed ({Path(compiler).name})")
    else:
        print("Lua syntax: skipped (luac5.1 not installed)")

    for required in ("README.md", "CHANGELOG.md", "LICENSE", "AGENTS.md"):
        if not (ROOT / required).is_file():
            return fail(f"required project file is missing: {required}")

    print(f"ResourceGlow {version}: manifest and source files valid")
    if args.tag:
        print(f"Release tag {args.tag} matches the addon version")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
