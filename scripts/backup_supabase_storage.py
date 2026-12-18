#!/usr/bin/env python3
"""Export TIMOVO Storage object bytes and metadata to a deterministic tar.gz.

Reads the service-role key from the environment. Never prints object contents
or credentials. Bucket settings and RLS policies are captured separately.
"""
import hashlib
import json
import os
import sys
import tarfile
import tempfile
import time
from pathlib import Path
from urllib.error import HTTPError, URLError
from urllib.parse import quote
from urllib.request import Request, urlopen

BASE = (os.environ.get("SUPABASE_URL") or os.environ.get("TIMOVO_SUPABASE_URL") or "").rstrip("/")
KEY = os.environ.get("TIMOVO_SUPABASE_SERVICE_ROLE_KEY") or os.environ.get("SUPABASE_SERVICE_ROLE_KEY")
if len(sys.argv) != 2:
    raise SystemExit("Usage: backup_supabase_storage.py output.tar.gz")
if not BASE.startswith("https://") or not KEY:
    raise SystemExit("SUPABASE_URL and TIMOVO_SUPABASE_SERVICE_ROLE_KEY are required.")

def api(method, path, payload=None, binary=False):
    body = None if payload is None else json.dumps(payload).encode()
    headers = {"Authorization": f"Bearer {KEY}", "apikey": KEY}
    if body is not None:
        headers["Content-Type"] = "application/json"
    request = Request(f"{BASE}{path}", data=body, headers=headers, method=method)
    try:
        with urlopen(request, timeout=90) as response:
            return response.read() if binary else json.loads(response.read().decode() or "null")
    except (HTTPError, URLError) as exc:
        # Do not print request headers or URL query strings; they may contain
        # private object names. Keep the error useful without leaking secrets.
        raise RuntimeError(f"Supabase Storage API request failed ({getattr(exc, 'code', 'network')}).") from None

def encoded_path(value):
    return "/".join(quote(part, safe="") for part in value.split("/") if part != "")

def list_objects(bucket, prefix=""):
    offset = 0
    while True:
        rows = api("POST", f"/storage/v1/object/list/{quote(bucket, safe='')}", {
            "prefix": prefix, "limit": 100, "offset": offset,
            "sortBy": {"column": "name", "order": "asc"},
        })
        if not isinstance(rows, list):
            raise RuntimeError("Unexpected Storage list response.")
        if not rows:
            break
        for row in rows:
            name = str(row.get("name", ""))
            if not name or name in (".", "..") or name.startswith("/"):
                raise RuntimeError("Unsafe Storage object name encountered.")
            full = f"{prefix}/{name}" if prefix else name
            if row.get("id") is None and row.get("metadata") is None:
                yield from list_objects(bucket, full)
            else:
                yield full, row
        if len(rows) < 100:
            break
        offset += len(rows)

def main(destination):
    buckets = api("GET", "/storage/v1/bucket")
    if not isinstance(buckets, list):
        raise RuntimeError("Unexpected Storage bucket inventory.")
    manifest = {"format": 1, "created_at": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()), "buckets": []}
    output = Path(destination)
    output.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="timovo-storage-") as temp:
        root = Path(temp)
        entries = []
        for bucket in buckets:
            bucket_id = str(bucket.get("id", ""))
            if not bucket_id:
                raise RuntimeError("Storage bucket without an ID.")
            bucket_record = {"id": bucket_id, "objects": []}
            manifest["buckets"].append(bucket_record)
            for object_name, metadata in list_objects(bucket_id):
                relative = f"objects/{bucket_id}/{object_name}"
                local = root / relative
                local.parent.mkdir(parents=True, exist_ok=True)
                raw = api("GET", f"/storage/v1/object/authenticated/{quote(bucket_id, safe='')}/{encoded_path(object_name)}", binary=True)
                local.write_bytes(raw)
                bucket_record["objects"].append({
                    "path": object_name, "archive_path": relative,
                    "size": len(raw), "sha256": hashlib.sha256(raw).hexdigest(),
                    "metadata": metadata,
                })
                entries.append(local)
        manifest_path = root / "manifest.json"
        manifest_path.write_text(json.dumps(manifest, sort_keys=True, separators=(",", ":")) + "\n", encoding="utf-8")
        with tarfile.open(output, "w:gz") as archive:
            archive.add(manifest_path, arcname="manifest.json")
            for item in entries:
                archive.add(item, arcname=item.relative_to(root).as_posix())
    print(f"Storage archive created: {len(manifest['buckets'])} buckets, {sum(len(b['objects']) for b in manifest['buckets'])} objects.")
    print("Object bytes and SHA-256 metadata are included; bucket settings and policies are exported separately.")

if __name__ == "__main__":
    try:
        main(sys.argv[1])
    except Exception as error:
        print(f"Storage backup failed: {error}", file=sys.stderr)
        raise SystemExit(1)
