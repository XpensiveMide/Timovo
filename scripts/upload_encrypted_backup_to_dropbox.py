#!/usr/bin/env python3
"""Upload one encrypted backup artifact to Dropbox using upload sessions."""
import json
import os
import sys
from pathlib import Path
from urllib.request import Request, urlopen
from urllib.error import HTTPError, URLError

TOKEN = os.environ.get("DROPBOX_TOKEN") or os.environ.get("TIMOVO_DROPBOX_ACCESS_TOKEN")
CHUNK = 8 * 1024 * 1024

def call(endpoint, token, arg, data=b""):
    headers = {"Authorization": f"Bearer {token}", "Content-Type": "application/octet-stream"}
    if arg is not None:
        headers["Dropbox-API-Arg"] = json.dumps(arg, separators=(",", ":"))
    request = Request(f"https://content.dropboxapi.com/2/files/{endpoint}", data=data, headers=headers)
    try:
        with urlopen(request, timeout=180) as response:
            return json.loads(response.read().decode() or "{}")
    except (HTTPError, URLError) as exc:
        raise RuntimeError(f"Dropbox upload failed ({getattr(exc, 'code', 'network')}).") from None

def main(local_path, dropbox_path):
    if not TOKEN:
        raise SystemExit("DROPBOX_TOKEN is required.")
    source = Path(local_path)
    if not source.is_file() or source.stat().st_size == 0:
        raise SystemExit("Backup artifact is missing or empty.")
    if not dropbox_path.startswith("/") or ".." in dropbox_path.split("/"):
        raise SystemExit("Dropbox destination must be an absolute safe path.")
    size = source.stat().st_size
    with source.open("rb") as stream:
        first = stream.read(CHUNK)
        if size <= CHUNK:
            result = call("upload", TOKEN, {
                "path": dropbox_path, "mode": "add", "autorename": False,
                "mute": True, "strict_conflict": True,
            }, first)
        else:
            started = call("upload_session/start", TOKEN, {"close": False}, first)
            session_id = started.get("session_id")
            if not session_id:
                raise RuntimeError("Dropbox did not return an upload session.")
            cursor = len(first)
            while cursor + CHUNK < size:
                chunk = stream.read(CHUNK)
                if not chunk:
                    raise RuntimeError("Unexpected end of backup file.")
                call("upload_session/append_v2", TOKEN, {
                    "cursor": {"session_id": session_id, "offset": cursor},
                    "close": False,
                }, chunk)
                cursor += len(chunk)
            final_chunk = stream.read()
            result = call("upload_session/finish", TOKEN, {
                "cursor": {"session_id": session_id, "offset": cursor},
                "commit": {
                    "path": dropbox_path, "mode": "add", "autorename": False,
                    "mute": True, "strict_conflict": True,
                },
            }, final_chunk)
    if result.get("path_display") != dropbox_path or result.get("size") != size:
        raise RuntimeError("Dropbox final metadata did not match the uploaded backup.")
    print(f"Encrypted backup uploaded and verified: {result['size']} bytes.")

if __name__ == "__main__":
    try:
        if len(sys.argv) != 3:
            raise SystemExit("Usage: upload_encrypted_backup_to_dropbox.py FILE /DROPBOX/PATH")
        main(sys.argv[1], sys.argv[2])
    except Exception as error:
        print(f"Dropbox upload failed: {error}", file=sys.stderr)
        raise SystemExit(1)
