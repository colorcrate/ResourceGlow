#!/usr/bin/env python3
"""Upload a tagged release through CurseForge's documented upload API."""

from __future__ import annotations

import json
import os
import re
import sys
import uuid
from pathlib import Path
from urllib.error import HTTPError, URLError
from urllib.request import Request, urlopen

ROOT = Path(__file__).resolve().parents[1]
API = "https://wow.curseforge.com/api"


def request_json(url: str, token: str) -> object:
    request = Request(url, headers={"X-Api-Token": token, "Accept": "application/json"})
    with urlopen(request, timeout=45) as response:
        return json.loads(response.read().decode("utf-8"))


def main() -> int:
    token = os.environ.get("CF_API_TOKEN", "").strip()
    project_id = os.environ.get("CURSEFORGE_PROJECT_ID", "").strip()
    if not token or not project_id:
        print("CurseForge upload skipped: set CF_API_TOKEN and CURSEFORGE_PROJECT_ID.")
        return 0
    if not project_id.isdigit():
        print("CURSEFORGE_PROJECT_ID must be the numeric ID from the approved project URL.", file=sys.stderr)
        return 2

    toc = (ROOT / "ResourceGlow.toc").read_text(encoding="utf-8")
    version = next(line.split(":", 1)[1].strip() for line in toc.splitlines() if line.startswith("## Version:"))
    archive = ROOT / "dist" / f"ResourceGlow-{version}.zip"
    if not archive.is_file():
        print(f"Release archive is missing: {archive}", file=sys.stderr)
        return 2

    try:
        versions = request_json(f"{API}/game/versions", token)
        if isinstance(versions, dict):
            versions = versions.get("data", versions)
        if not isinstance(versions, list):
            raise RuntimeError("CurseForge returned an unexpected game versions response")
        current = [item for item in versions if isinstance(item, dict) and item.get("name") == "1.60.1"]
        if len(current) != 1:
            raise RuntimeError(
                f"Expected one CurseForge WoW Forever version named 1.60.1; found {len(current)}. "
                "Review the game's current version mapping before enabling uploads."
            )

        changelog = (ROOT / "CHANGELOG.md").read_text(encoding="utf-8")
        sections = re.split(r"(?m)^## ", changelog)
        current_notes = next(
            ("## " + section).strip()
            for section in sections
            if section.splitlines() and section.splitlines()[0].startswith(version + " ")
        )
        metadata = {
            "changelog": current_notes,
            "changelogType": "markdown",
            "displayName": f"ResourceGlow {version}",
            "gameVersions": [current[0]["id"]],
            "releaseType": "release",
        }
        boundary = "----ResourceGlow" + uuid.uuid4().hex
        body = bytearray()

        def field(name: str, value: bytes, content_type: str | None = None) -> None:
            body.extend(f"--{boundary}\r\n".encode())
            body.extend(f'Content-Disposition: form-data; name="{name}"'.encode())
            if content_type:
                body.extend(f"\r\nContent-Type: {content_type}".encode())
            body.extend(b"\r\n\r\n")
            body.extend(value)
            body.extend(b"\r\n")

        field("metadata", json.dumps(metadata, separators=(",", ":")).encode(), "application/json")
        field(
            "file",
            archive.read_bytes(),
            "application/zip",
        )
        # Include the filename on the file part as required by multipart upload APIs.
        marker = f'Content-Disposition: form-data; name="file"'.encode()
        body = body.replace(marker, marker + f'; filename="{archive.name}"'.encode(), 1)
        body.extend(f"--{boundary}--\r\n".encode())
        upload = Request(
            f"{API}/projects/{project_id}/upload-file",
            data=bytes(body),
            headers={
                "X-Api-Token": token,
                "Accept": "application/json",
                "Content-Type": f"multipart/form-data; boundary={boundary}",
            },
            method="POST",
        )
        with urlopen(upload, timeout=120) as response:
            result = json.loads(response.read().decode("utf-8"))
        print(f"CurseForge accepted ResourceGlow {version}: {json.dumps(result, separators=(',', ':'))}")
        print("Check the project file page for review or moderation status.")
        return 0
    except (HTTPError, URLError, RuntimeError, KeyError, ValueError) as error:
        print(f"CurseForge upload failed: {error}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
