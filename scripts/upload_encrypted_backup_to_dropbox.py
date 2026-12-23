#!/usr/bin/env python3
"""Upload encrypted TIMOVO backup artifacts to the approved Dropbox folder."""
import json
import os
import sys
import urllib.error
import urllib.request
from pathlib import Path

ROOT = "/TIMOVO-BACKUP-2026-12-08/"
CHUNK = 8 * 1024 * 1024


def call(url, token, data, api_arg=None):
    headers = {"Authorization": f"Bearer {token}"}
    if api_arg is not None:
        headers["Dropbox-API-Arg"] = json.dumps(api_arg, separators=(",", ":"))
        headers["Content-Type"] = "application/octet-stream"
    else:
        headers["Content-Type"] = "application/json"
    req = urllib.request.Request(url, data=data, headers=headers, method="POST")
    try:
        with urllib.request.urlopen(req, timeout=180) as response:
            return response.read()
    except urllib.error.HTTPError as exc:
        # Avoid printing response bodies, request headers, or token material.
        raise RuntimeError(f"Dropbox upload failed with HTTP {exc.code}") from None


def main():
    if len(sys.argv) != 3:
        raise SystemExit("Usage: upload_encrypted_backup_to_dropbox.py FILE DROPBOX_PATH")
    token = os.environ.get("DROPBOX_TOKEN", "")
    source = Path(sys.argv[1])
    target = sys.argv[2]
    if not token or not source.is_file() or source.stat().st_size == 0:
        raise SystemExit("Missing Dropbox token or non-empty source file.")
    if not target.startswith(ROOT) or ".." in Path(target).parts:
        raise SystemExit("Target must remain inside the approved TIMOVO backup folder.")
    if not (target.endswith(".gpg") or target.endswith(".gpg")):
        raise SystemExit("Refusing to upload an unencrypted backup artifact.")
    size = source.stat().st_size
    with source.open("rb") as stream:
        first = stream.read(CHUNK)
        if size <= CHUNK:
            arg = {"path": target, "mode": "add", "autorename": False,
                   "mute": True, "strict_conflict": True}
            result = call("https://content.dropboxapi.com/2/files/upload",
                          token, first, arg)
        else:
            started = json.loads(call(
                "https://content.dropboxapi.com/2/files/upload_session/start",
                token, first, {"close": False}
            ))
            session_id = started["session_id"]
            offset = len(first)
            while size - offset > CHUNK:
                chunk = stream.read(CHUNK)
                if not chunk:
                    raise RuntimeError("Unexpected end of backup file during upload")
                call("https://content.dropboxapi.com/2/files/upload_session/append_v2",
                     token, chunk, {"cursor": {"session_id": session_id, "offset": offset},
                                    "close": False})
                offset += len(chunk)
            final_chunk = stream.read()
            if offset + len(final_chunk) != size:
                raise RuntimeError("Backup file size changed during upload")
            result = call(
                "https://content.dropboxapi.com/2/files/upload_session/finish",
                token, final_chunk,
                {"cursor": {"session_id": session_id, "offset": offset},
                 "commit": {"path": target, "mode": "add", "autorename": False,
                            "mute": True, "strict_conflict": True}}
            )
    metadata = json.loads(result)
    if metadata.get("path_lower", "").lower() != target.lower():
        raise RuntimeError("Dropbox confirmed an unexpected destination path")
    if metadata.get("size") != size:
        raise RuntimeError("Dropbox-reported file size does not match local archive")
    print(f"Encrypted backup uploaded and confirmed: {metadata.get('size')} bytes")


if __name__ == "__main__":
    try:
        main()
    except Exception as exc:
        print(f"Dropbox backup upload failed: {exc}", file=sys.stderr)
        raise SystemExit(1)
