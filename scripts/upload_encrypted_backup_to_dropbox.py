#!/usr/bin/env python3
"""Upload encrypted TIMOVO .gpg archives to Dropbox using upload sessions."""
import json
import os
import pathlib
import sys
import urllib.error
import urllib.request

CHUNK_SIZE = 8 * 1024 * 1024
API_ROOT = "https://content.dropboxapi.com/2/files/"


def safe_destination(value):
    if not isinstance(value, str) or not value.startswith("/") or value == "/":
        raise RuntimeError("Dropbox destination must be an absolute file path")
    if any(part in ("", ".", "..") for part in value.split("/")[1:]):
        raise RuntimeError("Unsafe Dropbox destination path")
    return value


def post(endpoint, body, token, api_args, opener):
    request = urllib.request.Request(
        API_ROOT + endpoint,
        data=body,
        method="POST",
        headers={
            "Authorization": "Bearer " + token,
            "Content-Type": "application/octet-stream",
            "Dropbox-API-Arg": json.dumps(api_args, separators=(",", ":")),
        },
    )
    try:
        with opener(request, timeout=180) as response:
            return response.read()
    except urllib.error.HTTPError as exc:
        raise RuntimeError("Dropbox upload failed (HTTP " + str(exc.code) + ")") from None
    except urllib.error.URLError:
        raise RuntimeError("Dropbox upload connection failed") from None


def upload(source, destination, token, opener=urllib.request.urlopen):
    source = pathlib.Path(source)
    destination = safe_destination(destination)
    if not token:
        raise RuntimeError("Dropbox upload credentials are missing")
    if not source.is_file() or source.suffix.lower() != ".gpg":
        raise RuntimeError("Only encrypted .gpg archives may be uploaded")
    size = source.stat().st_size
    if size <= 0:
        raise RuntimeError("Encrypted archive is empty")

    with source.open("rb") as stream:
        first = stream.read(min(CHUNK_SIZE, size))
        start_response = post(
            "upload_session/start",
            first,
            token,
            {"close": False},
            opener,
        )
        try:
            start_data = json.loads(start_response.decode("utf-8"))
        except (UnicodeDecodeError, json.JSONDecodeError):
            raise RuntimeError("Dropbox returned an invalid upload-session response") from None
        session_id = start_data.get("session_id") if isinstance(start_data, dict) else None
        if not isinstance(session_id, str) or not session_id:
            raise RuntimeError("Dropbox did not return an upload-session ID")

        offset = len(first)
        while size - offset > CHUNK_SIZE:
            chunk = stream.read(CHUNK_SIZE)
            if not chunk:
                raise RuntimeError("Encrypted archive ended before the expected size")
            post(
                "upload_session/append_v2",
                chunk,
                token,
                {"cursor": {"session_id": session_id, "offset": offset}, "close": False},
                opener,
            )
            offset += len(chunk)

        final_chunk = stream.read(size - offset)
        if offset + len(final_chunk) != size:
            raise RuntimeError("Encrypted archive size changed during upload")
        finish_response = post(
            "upload_session/finish",
            final_chunk,
            token,
            {
                "cursor": {"session_id": session_id, "offset": offset},
                "commit": {
                    "path": destination,
                    "mode": "add",
                    "autorename": False,
                    "mute": True,
                },
            },
            opener,
        )
        try:
            metadata = json.loads(finish_response.decode("utf-8"))
        except (UnicodeDecodeError, json.JSONDecodeError):
            raise RuntimeError("Dropbox returned an invalid completed-upload response") from None

    if (
        not isinstance(metadata, dict)
        or not isinstance(metadata.get("path_lower"), str)
        or metadata["path_lower"] != destination.lower()
        or not isinstance(metadata.get("size"), int)
        or isinstance(metadata.get("size"), bool)
        or metadata["size"] != size
    ):
        raise RuntimeError("Dropbox upload metadata did not match the encrypted archive")
    return size


def main():
    if len(sys.argv) != 3:
        raise SystemExit("Usage: upload_encrypted_backup_to_dropbox.py ARCHIVE.gpg /DROPBOX/PATH")
    try:
        uploaded = upload(
            sys.argv[1],
            sys.argv[2],
            os.environ.get("DROPBOX_TOKEN", ""),
        )
    except Exception as exc:
        print("Dropbox upload failed: " + str(exc), file=sys.stderr)
        raise SystemExit(1) from None
    print("Encrypted archive uploaded and Dropbox byte size verified: " + str(uploaded) + " bytes.")


if __name__ == "__main__":
    main()
