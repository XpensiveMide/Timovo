#!/usr/bin/env python3
"""Upload encrypted TIMOVO .gpg archives to Dropbox and verify content hashes.

Uses Dropbox API upload for small files and upload sessions for larger files.
Never prints the access token or raw provider error body.
"""
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys
from urllib.error import HTTPError, URLError
from urllib.request import Request, urlopen

SMALL_UPLOAD_LIMIT = 8 * 1024 * 1024
SESSION_CHUNK_SIZE = 8 * 1024 * 1024
MAX_FILE_SIZE = 150 * 1000 * 1000 * 1000
DROPBOX_HASH_BLOCK = 4 * 1024 * 1024
SAFE_ROOT = "/TIMOVO-BACKUP-"
CONTROL = re.compile(r"[\x00-\x1f\x7f]")


class DropboxUploadError(RuntimeError):
    pass


def validate_destination(path: str) -> str:
    if not isinstance(path, str) or not path.startswith(SAFE_ROOT) or "\\" in path or CONTROL.search(path):
        raise DropboxUploadError("Dropbox destination path is not an approved TIMOVO backup path")
    parts = path.split("/")
    if len(parts) < 4 or any(part in ("", ".", "..") for part in parts[1:]):
        raise DropboxUploadError("Dropbox destination path is unsafe")
    if not parts[-1].endswith(".gpg"):
        raise DropboxUploadError("Only encrypted .gpg archives may be uploaded")
    return path


def dropbox_request(endpoint: str, token: str, data: bytes, api_arg=None):
    headers = {
        "Authorization": f"Bearer {token}",
        "Content-Type": "application/octet-stream",
    }
    if api_arg is not None:
        headers["Dropbox-API-Arg"] = json.dumps(api_arg, separators=(",", ":"))
    request = Request("https://content.dropboxapi.com/2/" + endpoint, data=data, headers=headers, method="POST")
    try:
        with urlopen(request, timeout=180) as response:
            raw = response.read()
    except (HTTPError, URLError, TimeoutError, OSError):
        raise DropboxUploadError("Dropbox upload request failed") from None
    if not raw:
        return {}
    try:
        return json.loads(raw.decode("utf-8"))
    except (UnicodeDecodeError, json.JSONDecodeError):
        raise DropboxUploadError("Dropbox returned an invalid upload response") from None


def dropbox_content_hash(path: Path) -> str:
    overall = hashlib.sha256()
    with path.open("rb") as source:
        while True:
            block = source.read(DROPBOX_HASH_BLOCK)
            if not block:
                break
            overall.update(hashlib.sha256(block).digest())
    return overall.hexdigest()


def verify_response(result, destination: str, expected_size: int, expected_hash: str):
    if not isinstance(result, dict):
        raise DropboxUploadError("Dropbox upload response is incomplete")
    if result.get("path_lower") != destination.lower():
        raise DropboxUploadError("Dropbox stored the archive at an unexpected path")
    if result.get("size") != expected_size:
        raise DropboxUploadError("Dropbox stored an archive with an unexpected size")
    if result.get("content_hash") != expected_hash:
        raise DropboxUploadError("Dropbox content hash does not match the local archive")
    return result


def verify_gpg_encrypted(path: Path) -> bool:
    try:
        result = subprocess.run(
            ["gpg", "--batch", "--list-only", "--list-packets", str(path)],
            check=False, capture_output=True, text=True, timeout=30,
        )
    except (OSError, subprocess.TimeoutExpired):
        return False
    output = (result.stdout + "\n" + result.stderr).lower()
    return result.returncode == 0 and "symkey enc packet" in output and "encrypted data packet" in output


def upload_archive(local_path: Path, destination: str, token: str):
    destination = validate_destination(destination)
    if local_path.is_symlink() or not local_path.is_file() or local_path.suffix != ".gpg":
        raise DropboxUploadError("Upload source must be a regular encrypted .gpg file")
    if not verify_gpg_encrypted(local_path):
        raise DropboxUploadError("Upload source is not a verifiable GPG-encrypted archive")
    size = local_path.stat().st_size
    if size <= 0 or size > MAX_FILE_SIZE or not token:
        raise DropboxUploadError("Encrypted archive size or Dropbox credentials are invalid")
    expected_hash = dropbox_content_hash(local_path)
    commit = {
        "path": destination,
        "mode": "add",
        "autorename": False,
        "mute": True,
        "strict_conflict": True,
    }

    if size <= SMALL_UPLOAD_LIMIT:
        data = local_path.read_bytes()
        result = dropbox_request("files/upload", token, data, commit)
    else:
        with local_path.open("rb") as source:
            first = source.read(SESSION_CHUNK_SIZE)
            started = dropbox_request("files/upload_session/start", token, first, {"close": False})
            session_id = started.get("session_id") if isinstance(started, dict) else None
            if not isinstance(session_id, str) or not session_id:
                raise DropboxUploadError("Dropbox did not return an upload session ID")
            offset = len(first)
            while True:
                chunk = source.read(SESSION_CHUNK_SIZE)
                if not chunk:
                    break
                dropbox_request(
                    "files/upload_session/append_v2",
                    token,
                    chunk,
                    {"cursor": {"session_id": session_id, "offset": offset}, "close": False},
                )
                offset += len(chunk)
            result = dropbox_request(
                "files/upload_session/finish",
                token,
                b"",
                {"cursor": {"session_id": session_id, "offset": offset}, "commit": commit},
            )

    verify_response(result, destination, size, expected_hash)
    return {"path": destination, "size": size, "content_hash": expected_hash}


def main(argv=None) -> int:
    args = sys.argv[1:] if argv is None else argv
    if len(args) != 2:
        print("Usage: upload_encrypted_backup_to_dropbox.py LOCAL.gpg /TIMOVO-BACKUP-.../file.gpg", file=sys.stderr)
        return 2
    try:
        result = upload_archive(Path(args[0]), args[1], os.environ.get("DROPBOX_TOKEN", ""))
    except DropboxUploadError as exc:
        print(f"Dropbox encrypted archive upload failed: {exc}", file=sys.stderr)
        return 1
    print(f"PASS: encrypted archive uploaded and verified ({result['size']} bytes)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
