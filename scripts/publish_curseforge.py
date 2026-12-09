#!/usr/bin/env python3
"""Upload a tagged release through CurseForge's documented upload API."""

from __future__ import annotations

import argparse
import json
import os
import re
import sys
import uuid
from pathlib import Path
from urllib.error import HTTPError, URLError
from urllib.request import HTTPRedirectHandler, Request, build_opener
from zipfile import BadZipFile, ZipFile

ROOT = Path(__file__).resolve().parents[1]
API = "https://wow.curseforge.com/api"
FOREVER_VERSION = "1.60.1"
FOREVER_VERSION_TYPE = 88568


class NoRedirects(HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        return None


def request_json(path: str, token: str, data: bytes | None = None, content_type: str | None = None) -> object:
    headers = {"X-Api-Token": token, "Accept": "application/json", "User-Agent": "ResourceGlow-release"}
    if content_type:
        headers["Content-Type"] = content_type
    request = Request(API + path, data=data, headers=headers)
    with build_opener(NoRedirects).open(request, timeout=120) as response:
        return json.load(response)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="validate the archive and release notes without uploading")
    args = parser.parse_args()

    token = os.environ.get("CF_API_TOKEN", "").strip()
    project_id = os.environ.get("CURSEFORGE_PROJECT_ID", "").strip()

    try:
        toc = (ROOT / "ResourceGlow.toc").read_text(encoding="utf-8")
        version_match = re.search(r"(?m)^## Version: (\d+\.\d+\.\d+)$", toc)
        if not version_match or not re.search(r"(?m)^## Interface: 16001$", toc):
            raise ValueError(f"Publishing requires a valid TOC version and WoW Forever {FOREVER_VERSION}")
        version = version_match.group(1)
        archive = ROOT / "dist" / f"ResourceGlow-{version}.zip"
        with ZipFile(archive) as package:
            packaged_toc = package.read("ResourceGlow/ResourceGlow.toc").decode("utf-8")
            if package.testzip() is not None or packaged_toc.replace("\r\n", "\n") != toc:
                raise ValueError(f"{archive.name} is corrupt or has an outdated TOC")

        changelog = (ROOT / "CHANGELOG.md").read_text(encoding="utf-8")
        current_notes = re.search(rf"(?ms)^## {re.escape(version)}[^\S\n]*\n(.*?)(?=^## |\Z)", changelog)
        if not current_notes or not current_notes.group(1).strip():
            raise ValueError(f"Add release notes under the {version} heading in CHANGELOG.md")
        if args.check:
            print(f"Validated {archive.name} and its release notes for WoW Forever {FOREVER_VERSION}.")
            return 0

        if not token or not re.fullmatch(r"[1-9][0-9]*", project_id):
            raise ValueError("Set the CF_API_TOKEN Actions secret and numeric CURSEFORGE_PROJECT_ID Actions variable before publishing")

        versions = request_json("/game/wow/versions", token)
        if isinstance(versions, dict):
            versions = versions.get("data", versions)
        if not isinstance(versions, list):
            raise RuntimeError("CurseForge returned an unexpected game versions response")
        current = [
            item for item in versions
            if isinstance(item, dict) and item.get("gameVersionTypeID") == FOREVER_VERSION_TYPE
            and item.get("name") == FOREVER_VERSION
        ]
        if len(current) != 1 or type(current[0].get("id")) is not int:
            raise RuntimeError(f"CurseForge did not return a unique WoW Forever {FOREVER_VERSION} version")
        metadata = {
            "changelog": current_notes.group(1).strip(),
            "changelogType": "markdown",
            "displayName": f"ResourceGlow {version}",
            "gameVersions": [current[0]["id"]],
            "releaseType": "release",
        }
        boundary = "----ResourceGlow" + uuid.uuid4().hex
        body = bytearray()

        def field(name: str, value: bytes, content_type: str, filename: str | None = None) -> None:
            body.extend(f"--{boundary}\r\n".encode())
            disposition = f'Content-Disposition: form-data; name="{name}"'
            if filename:
                disposition += f'; filename="{filename}"'
            body.extend(f"{disposition}\r\nContent-Type: {content_type}".encode())
            body.extend(b"\r\n\r\n")
            body.extend(value)
            body.extend(b"\r\n")

        field("metadata", json.dumps(metadata, separators=(",", ":")).encode(), "application/json")
        field("file", archive.read_bytes(), "application/zip", archive.name)
        body.extend(f"--{boundary}--\r\n".encode())
        result = request_json(
            f"/projects/{project_id}/upload-file", token, bytes(body), f"multipart/form-data; boundary={boundary}"
        )
        if not isinstance(result, dict) or type(result.get("id")) is not int:
            raise RuntimeError("Upload outcome is unclear. Check the CurseForge Files page before retrying")
        print(f"CurseForge accepted ResourceGlow {version} as file {result['id']}.")
        print("Check the project file page for review or moderation status.")
        return 0
    except HTTPError as error:
        print(f"CurseForge API returned HTTP {error.code}. Check the project Files page before retrying.", file=sys.stderr)
        return 1
    except (URLError, TimeoutError, json.JSONDecodeError):
        print("CurseForge response unavailable. Check the project Files page before retrying.", file=sys.stderr)
        return 1
    except (RuntimeError, OSError, KeyError, ValueError, BadZipFile) as error:
        print(f"CurseForge upload failed: {error}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
