#!/usr/bin/env python3
"""Create a deterministic, install-ready ResourceGlow ZIP archive."""

from __future__ import annotations

import re
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DIST = ROOT / "dist"
ARCHIVE_TIME = (2024, 1, 1, 0, 0, 0)


def main() -> int:
    toc = (ROOT / "ResourceGlow.toc").read_text(encoding="utf-8")
    match = re.search(r"(?m)^## Version:\s*(\d+\.\d+\.\d+)\s*$", toc)
    if not match:
        raise SystemExit("Could not read X.Y.Z version from ResourceGlow.toc")
    version = match.group(1)
    archive = DIST / f"ResourceGlow-{version}.zip"
    DIST.mkdir(parents=True, exist_ok=True)

    # Explicit allowlist: no Git metadata, scripts, caches, or build outputs ship.
    files = [
        "ResourceGlow.toc", "Core.lua", "Visuals.lua", "Options.lua",
        "Media/Glow.tga", "Media/GlowHigh.tga", "Media/GlowBody.tga", "Media/Ember.tga", "Media/Star.tga",
        "Media/Lightning.tga", "Media/Wave.tga",
        "README.md", "CHANGELOG.md", "LICENSE",
    ]
    for relative in files:
        source = ROOT / relative
        if not source.is_file():
            raise SystemExit(f"Required package file is missing: {relative}")

    with zipfile.ZipFile(archive, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=9) as output:
        for relative in sorted(files):
            source = ROOT / relative
            info = zipfile.ZipInfo(f"ResourceGlow/{relative}", date_time=ARCHIVE_TIME)
            info.compress_type = zipfile.ZIP_DEFLATED
            info.external_attr = 0o100644 << 16
            output.writestr(info, source.read_bytes(), compress_type=zipfile.ZIP_DEFLATED, compresslevel=9)
    print(f"Built {archive.relative_to(ROOT)} ({archive.stat().st_size} bytes)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
