#!/usr/bin/env python3
"""Export all Supabase Storage buckets and object bytes to a tar.gz archive."""
import hashlib, json, os, pathlib, sys, tarfile, tempfile, urllib.error, urllib.parse, urllib.request
from datetime import datetime, timezone

def validate_base_url(value):
    parsed = urllib.parse.urlparse(value)
    secure_remote = parsed.scheme == "https" and bool(parsed.hostname)
    isolated_local = parsed.scheme == "http" and parsed.hostname in ("localhost", "127.0.0.1", "::1")
    if not (secure_remote or isolated_local):
        raise SystemExit("Supabase backup URL must use HTTPS, except for loopback-only local testing")
    return value.rstrip("/")


BASE = validate_base_url(os.environ["TIMOVO_SUPABASE_URL"])
KEY = os.environ["TIMOVO_SUPABASE_SERVICE_ROLE_KEY"]
if not KEY:
    raise SystemExit("Invalid Supabase backup configuration")

def api(path, method="GET", payload=None):
    body = None if payload is None else json.dumps(payload).encode()
    req = urllib.request.Request(BASE + "/storage/v1/" + path, data=body, method=method, headers={
        "apikey": KEY, "Authorization": "Bearer " + KEY, "Content-Type": "application/json"
    })
    try:
        with urllib.request.urlopen(req, timeout=90) as response:
            return response.read()
    except urllib.error.HTTPError as exc:
        raise RuntimeError("Supabase Storage API HTTP " + str(exc.code)) from None

def safe_path(value):
    if not isinstance(value, str) or not value or "\\" in value or any(ord(ch) < 32 for ch in value):
        raise RuntimeError("Unsafe object path returned by Storage")
    parts = value.split("/")
    if value.startswith("/") or any(part in ("", ".", "..") for part in parts):
        raise RuntimeError("Unsafe object path returned by Storage")
    if parts[0].endswith(":"):
        raise RuntimeError("Unsafe cross-platform object path returned by Storage")
    return pathlib.PurePosixPath(value)

def main():
    output = pathlib.Path(sys.argv[1])
    buckets = json.loads(api("bucket").decode())
    if not isinstance(buckets, list):
        raise RuntimeError("Unexpected bucket listing")
    manifest = {"created_at": datetime.now(timezone.utc).isoformat(), "buckets": []}
    with tempfile.TemporaryDirectory(prefix="timovo-storage-") as tmp:
        root = pathlib.Path(tmp)
        for bucket in buckets:
            bucket_id = bucket.get("id")
            if not isinstance(bucket_id, str) or not bucket_id:
                raise RuntimeError("Invalid bucket metadata")
            bucket_path = safe_path(bucket_id)
            if len(bucket_path.parts) != 1:
                raise RuntimeError("Unsafe bucket ID returned by Storage")
            dest = root / bucket_path
            dest.mkdir(parents=True, exist_ok=True)
            bucket_record = {
                "id": bucket_id,
                "name": bucket.get("name"),
                "public": bucket.get("public"),
                "file_size_limit": bucket.get("file_size_limit"),
                "allowed_mime_types": bucket.get("allowed_mime_types"),
                "objects": []
            }
            manifest["buckets"].append(bucket_record)
            seen_dirs, seen_files = set(), set()

            def walk(prefix=""):
                offset = 0
                while True:
                    listing = json.loads(api(
                        "object/list/" + urllib.parse.quote(bucket_id, safe=""),
                        "POST", {"prefix": prefix, "limit": 100, "offset": offset,
                                 "sortBy": {"column": "name", "order": "asc"}}
                    ).decode())
                    if not isinstance(listing, list):
                        raise RuntimeError("Unexpected object-list response")
                    for item in listing:
                        name = item.get("name")
                        if not isinstance(name, str) or not name or "/" in name or name in (".", ".."):
                            raise RuntimeError("Invalid Storage object name")
                        rel_text = prefix + name
                        if item.get("id") is None and not item.get("metadata"):
                            if rel_text not in seen_dirs:
                                seen_dirs.add(rel_text)
                                (dest / safe_path(rel_text)).mkdir(parents=True, exist_ok=True)
                                walk(rel_text + "/")
                            continue
                        rel = safe_path(rel_text)
                        if str(rel) in seen_files:
                            continue
                        seen_files.add(str(rel))
                        target = dest.joinpath(*rel.parts)
                        target.parent.mkdir(parents=True, exist_ok=True)
                        encoded = "/".join(urllib.parse.quote(part, safe="") for part in rel.parts)
                        raw = api("object/" + urllib.parse.quote(bucket_id, safe="") + "/" + encoded)
                        target.write_bytes(raw)
                        bucket_record["objects"].append({
                            "path": str(rel),
                            "bytes": len(raw),
                            "sha256": hashlib.sha256(raw).hexdigest(),
                            "created_at": item.get("created_at"),
                            "updated_at": item.get("updated_at"),
                            "last_accessed_at": item.get("last_accessed_at"),
                            "storage_metadata": item.get("metadata") or {}
                        })
                    if len(listing) < 100:
                        break
                    offset += len(listing)

            walk()
        (root / "TIMOVO-STORAGE-MANIFEST.json").write_text(
            json.dumps(manifest, indent=2, sort_keys=True) + "\n", encoding="utf-8")
        output.parent.mkdir(parents=True, exist_ok=True)
        with tarfile.open(output, "w:gz") as archive:
            for item in sorted(root.rglob("*")):
                archive.add(item, arcname=item.relative_to(root).as_posix(), recursive=False)
    print("Storage export completed; object paths and SHA-256 hashes are inside the encrypted archive.")

if __name__ == "__main__":
    try:
        main()
    except Exception as exc:
        print("Storage export failed: " + type(exc).__name__, file=sys.stderr)
        raise SystemExit(1)
