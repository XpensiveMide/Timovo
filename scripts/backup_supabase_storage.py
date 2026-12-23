#!/usr/bin/env python3
"""Export every Supabase Storage object to a deterministic, integrity-checked tar.gz.

Requires TIMOVO_SUPABASE_URL and TIMOVO_SUPABASE_SERVICE_ROLE_KEY.
The archive contains object bytes plus a manifest; no credentials are written.
"""
import hashlib
import json
import os
import sys
import tarfile
import tempfile
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

BUCKETS = (
    "driver-documents",
    "parcel-delivery-evidence",
    "profile-photos",
    "trip-voice-notes",
    "vehicle-documents",
)
PAGE_SIZE = 1000


def request(url, key, method="GET", body=None):
    data = None if body is None else json.dumps(body).encode()
    req = urllib.request.Request(
        url, data=data, method=method,
        headers={
            "Authorization": f"Bearer {key}",
            "apikey": key,
            "Content-Type": "application/json",
        },
    )
    try:
        with urllib.request.urlopen(req, timeout=120) as response:
            return response.read()
    except urllib.error.HTTPError as exc:
        # Never print response bodies; they may contain sensitive metadata.
        raise RuntimeError(f"Supabase Storage request failed with HTTP {exc.code}") from None


def validate_storage_name(name):
    """Return safe POSIX components; reject names that normalize or escape."""
    if not isinstance(name, str) or not name or name.startswith("/") or "\\x00" in name:
        raise RuntimeError("Unsafe object path returned by Storage API")
    parts = name.split("/")
    if any(part in ("", ".", "..") for part in parts):
        raise RuntimeError("Unsafe object path returned by Storage API")
    return tuple(parts)


def list_folder(base, key, bucket, prefix):
    offset = 0
    while True:
        payload = {"prefix": prefix, "limit": PAGE_SIZE, "offset": offset,
                   "sortBy": {"column": "name", "order": "asc"}}
        raw = request(f"{base}/storage/v1/object/list/{urllib.parse.quote(bucket)}",
                      key, "POST", payload)
        rows = json.loads(raw)
        if not isinstance(rows, list):
            raise RuntimeError(f"Unexpected list response for bucket {bucket}")
        if not rows:
            break
        for row in rows:
            name = row.get("name")
            if not isinstance(name, str) or not name or name in (".", "..") or "/" in name or "\\x00" in name:
                raise RuntimeError(f"Unsafe Storage entry name in bucket {bucket}")
            full = f"{prefix}/{name}" if prefix else name
            # Folder entries have no object id; recurse to discover their files.
            if row.get("id") is None and row.get("metadata") is None:
                yield from list_folder(base, key, bucket, full)
            else:
                yield full, row
        if len(rows) < PAGE_SIZE:
            break
        offset += len(rows)


def main():
    if len(sys.argv) != 2:
        raise SystemExit("Usage: backup_supabase_storage.py OUTPUT.tar.gz")
    base = os.environ.get("TIMOVO_SUPABASE_URL", "").rstrip("/")
    key = os.environ.get("TIMOVO_SUPABASE_SERVICE_ROLE_KEY", "")
    if not base.startswith("https://") or not key:
        raise SystemExit("Missing HTTPS Supabase URL or service-role key.")
    output = Path(sys.argv[1])
    output.parent.mkdir(parents=True, exist_ok=True)
    manifest = {"format": 1, "buckets": {}, "objects": []}
    with tempfile.TemporaryDirectory(prefix="timovo-storage-") as tmp:
        root = Path(tmp)
        live_buckets = json.loads(request(f"{base}/storage/v1/bucket", key))
        if not isinstance(live_buckets, list):
            raise RuntimeError("Could not verify live Storage bucket inventory")
        live_names = {item.get("name") for item in live_buckets if isinstance(item, dict)}
        if live_names != set(BUCKETS):
            missing = sorted(set(BUCKETS) - live_names)
            additional = sorted(live_names - set(BUCKETS))
            raise RuntimeError(
                f"Storage bucket inventory changed (missing={missing}, additional={additional}); "
                "update the allow-list before exporting"
            )
        written_paths = set()
        for bucket in BUCKETS:
            bucket_count = 0
            for name, metadata in list_folder(base, key, bucket, ""):
                parts = validate_storage_name(name)
                relative_parts = (bucket, *parts)
                if relative_parts in written_paths:
                    raise RuntimeError("Duplicate normalized Storage object path")
                written_paths.add(relative_parts)
                destination = root.joinpath(*relative_parts)
                destination.parent.mkdir(parents=True, exist_ok=True)
                encoded = "/".join(urllib.parse.quote(part, safe="") for part in name.split("/"))
                raw = request(f"{base}/storage/v1/object/{urllib.parse.quote(bucket)}/{encoded}", key)
                destination.write_bytes(raw)
                digest = hashlib.sha256(raw).hexdigest()
                manifest["objects"].append({
                    "bucket": bucket, "name": name, "size": len(raw),
                    "sha256": digest,
                    "content_type": (metadata.get("metadata") or {}).get("mimetype"),
                })
                bucket_count += 1
            manifest["buckets"][bucket] = {"objects": bucket_count}
        (root / "manifest.json").write_text(
            json.dumps(manifest, sort_keys=True, indent=2) + "\n", encoding="utf-8"
        )
        with tarfile.open(output, "w:gz") as archive:
            for path in sorted(root.rglob("*")):
                if path.is_file():
                    archive.add(path, arcname=path.relative_to(root).as_posix(), recursive=False)
    print(f"Storage archive created; objects={len(manifest['objects'])}; bytes={output.stat().st_size}")


if __name__ == "__main__":
    try:
        main()
    except Exception as exc:
        print(f"Storage backup failed: {exc}", file=sys.stderr)
        raise SystemExit(1)
