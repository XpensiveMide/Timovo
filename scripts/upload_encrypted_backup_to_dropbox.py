#!/usr/bin/env python3
"""Upload one encrypted backup archive to Dropbox and verify returned metadata."""
import json
import os
import pathlib
import sys
import urllib.error
import urllib.request

MAX_SINGLE_UPLOAD_BYTES = 140 * 1024 * 1024


def upload(source, destination, token, opener=urllib.request.urlopen):
    source = pathlib.Path(source)
    if not token:
        raise RuntimeError("Dropbox upload configuration is missing")
    if not source.is_file() or source.suffix.lower() != ".gpg":
        raise RuntimeError("Only encrypted .gpg archives may be uploaded")
    if (
        not isinstance(destination, str)
        or not destination.startswith("/")
        or "\\" in destination
        or any(ord(ch) < 32 for ch in destination)
        or any(part in ("", ".", "..") for part in destination.split("/")[1:])
    ):
        raise RuntimeError("Dropbox destination must be a safe absolute path")
    size = source.stat().st_size
    if size <= 0 or size > MAX_SINGLE_UPLOAD_BYTES:
        raise RuntimeError("Archive is empty or exceeds the safe single-upload limit")

    request = urllib.request.Request(
        "https://content.dropboxapi.com/2/files/upload",
        data=source.read_bytes(),
        method="POST",
        headers={
            "Authorization": "Bearer " + token,
            "Content-Type": "application/octet-stream",
            "Dropbox-API-Arg": json.dumps({
                "path": destination,
                "mode": "add",
                "autorename": False,
                "mute": True,
            }),
        },
    )
    try:
        with opener(request, timeout=180) as response:
            result = json.loads(response.read().decode("utf-8"))
    except urllib.error.HTTPError as exc:
        raise RuntimeError("Dropbox upload failed with HTTP " + str(exc.code)) from None
    except (UnicodeDecodeError, json.JSONDecodeError):
        raise RuntimeError("Dropbox returned an invalid upload response") from None

    if (
        not isinstance(result, dict)
        or not isinstance(result.get("path_lower"), str)
        or not isinstance(result.get("size"), int)
        or isinstance(result.get("size"), bool)
        or result["size"] != size
        or result["path_lower"].lower() != destination.lower()
    ):
        raise RuntimeError("Dropbox returned metadata that did not match the uploaded archive")
    return size


def main():
    if len(sys.argv) != 3:
        raise SystemExit("Usage: upload_encrypted_backup_to_dropbox.py ARCHIVE.gpg /absolute/dropbox/path")
    try:
        upload(sys.argv[1], sys.argv[2], os.environ.get("DROPBOX_TOKEN"))
    except Exception as exc:
        print("Dropbox upload failed: " + str(exc), file=sys.stderr)
        raise SystemExit(1) from None
    print("Encrypted archive uploaded; Dropbox file size verified.")


if __name__ == "__main__":
    main()
