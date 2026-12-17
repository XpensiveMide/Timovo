#!/usr/bin/env python3
"""Upload one encrypted backup archive to Dropbox and verify returned byte size."""
import json, os, pathlib, sys, urllib.error, urllib.request
token = os.environ.get("DROPBOX_TOKEN")
if not token or len(sys.argv) != 3:
    raise SystemExit("Dropbox upload configuration is missing")
source, destination = pathlib.Path(sys.argv[1]), sys.argv[2]
if not source.is_file() or not source.name.endswith(".gpg"):
    raise SystemExit("Only encrypted .gpg archives may be uploaded")
size = source.stat().st_size
if size <= 0 or size > 140 * 1024 * 1024:
    raise SystemExit("Archive is empty or exceeds the safe single-upload limit")
req = urllib.request.Request("https://content.dropboxapi.com/2/files/upload",
    data=source.read_bytes(), method="POST", headers={
        "Authorization": "Bearer " + token,
        "Content-Type": "application/octet-stream",
        "Dropbox-API-Arg": json.dumps({"path": destination, "mode": "add", "autorename": False, "mute": True})
    })
try:
    with urllib.request.urlopen(req, timeout=180) as response:
        result = json.loads(response.read().decode())
except urllib.error.HTTPError as exc:
    raise SystemExit("Dropbox upload failed with HTTP " + str(exc.code)) from None
if result.get("size") != size or result.get("path_lower", "").lower() != destination.lower():
    raise SystemExit("Dropbox returned metadata that did not match the uploaded archive")
print("Encrypted archive uploaded; Dropbox file size verified.")
