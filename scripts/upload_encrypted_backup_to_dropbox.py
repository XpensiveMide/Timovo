#!/usr/bin/env python3
"""Upload an encrypted backup to Dropbox and verify its remote content hash."""
import hashlib
import json
import os
import pathlib
import sys
import urllib.error
import urllib.request

CHUNK_SIZE = 8 * 1024 * 1024
DROPBOX_HASH_BLOCK_SIZE = 4 * 1024 * 1024
MAX_UPLOAD_BYTES = 150 * 1000 * 1000 * 1000


def dropbox_content_hash(source):
    overall = hashlib.sha256()
    with pathlib.Path(source).open("rb") as handle:
        while True:
            block = handle.read(DROPBOX_HASH_BLOCK_SIZE)
            if not block:
                break
            overall.update(hashlib.sha256(block).digest())
    return overall.hexdigest()


def _request(url, token, body, headers, opener):
    request = urllib.request.Request(
        url, data=body, method="POST",
        headers={"Authorization": "Bearer " + token, **headers},
    )
    try:
        with opener(request, timeout=180) as response:
            return response.read()
    except urllib.error.HTTPError as exc:
        raise RuntimeError("Dropbox upload failed with HTTP " + str(exc.code)) from None


def _metadata(raw, destination, expected_size, expected_hash):
    try:
        result = json.loads(raw.decode("utf-8"))
    except (UnicodeDecodeError, json.JSONDecodeError):
        raise RuntimeError("Dropbox returned an invalid upload response") from None
    if (
        not isinstance(result, dict)
        or not isinstance(result.get("path_lower"), str)
        or not isinstance(result.get("size"), int)
        or isinstance(result.get("size"), bool)
        or result["size"] != expected_size
        or result["path_lower"].lower() != destination.lower()
        or result.get("content_hash") != expected_hash
    ):
        raise RuntimeError("Dropbox returned metadata that did not match the uploaded archive path, size, or content hash")
    return expected_size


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
    if size <= 0 or size > MAX_UPLOAD_BYTES:
        raise RuntimeError("Archive is empty or exceeds Dropbox's supported upload limit")
    expected_hash = dropbox_content_hash(source)

    with source.open("rb") as handle:
        if size <= CHUNK_SIZE:
            raw = _request(
                "https://content.dropboxapi.com/2/files/upload",
                token, handle.read(),
                {
                    "Content-Type": "application/octet-stream",
                    "Dropbox-API-Arg": json.dumps({
                        "path": destination, "mode": "add",
                        "autorename": False, "mute": True,
                    }),
                }, opener
            )
            return _metadata(raw, destination, size, expected_hash)

        first = handle.read(CHUNK_SIZE)
        start_raw = _request(
            "https://content.dropboxapi.com/2/files/upload_session/start",
            token, first,
            {
                "Content-Type": "application/octet-stream",
                "Dropbox-API-Arg": json.dumps({"close": False}),
            }, opener
        )
        try:
            session_id = json.loads(start_raw.decode("utf-8")).get("session_id")
        except (UnicodeDecodeError, json.JSONDecodeError, AttributeError):
            session_id = None
        if not isinstance(session_id, str) or not session_id:
            raise RuntimeError("Dropbox did not return an upload session ID")

        offset = len(first)
        while size - offset > CHUNK_SIZE:
            chunk = handle.read(CHUNK_SIZE)
            if not chunk:
                raise RuntimeError("Encrypted archive ended before its recorded size")
            _request(
                "https://content.dropboxapi.com/2/files/upload_session/append_v2",
                token, chunk,
                {
                    "Content-Type": "application/octet-stream",
                    "Dropbox-API-Arg": json.dumps({
                        "cursor": {"session_id": session_id, "offset": offset},
                        "close": False,
                    }),
                }, opener
            )
            offset += len(chunk)

        final_chunk = handle.read()
        if offset + len(final_chunk) != size:
            raise RuntimeError("Encrypted archive size changed during Dropbox upload")
        finish_raw = _request(
            "https://content.dropboxapi.com/2/files/upload_session/finish",
            token, final_chunk,
            {
                "Content-Type": "application/octet-stream",
                "Dropbox-API-Arg": json.dumps({
                    "cursor": {"session_id": session_id, "offset": offset},
                    "commit": {
                        "path": destination, "mode": "add",
                        "autorename": False, "mute": True,
                    },
                }),
            }, opener
        )
        return _metadata(finish_raw, destination, size, expected_hash)


def main():
    if len(sys.argv) != 3:
        raise SystemExit("Usage: upload_encrypted_backup_to_dropbox.py ARCHIVE.gpg /absolute/dropbox/path")
    try:
        upload(sys.argv[1], sys.argv[2], os.environ.get("DROPBOX_TOKEN"))
    except Exception as exc:
        print("Dropbox upload failed: " + str(exc), file=sys.stderr)
        raise SystemExit(1) from None
    print("Encrypted archive uploaded; Dropbox path, byte size and content hash verified.")


if __name__ == "__main__":
    main()
