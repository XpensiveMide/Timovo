#!/usr/bin/env python3
"""Export Supabase Storage bucket settings and object bytes to a tar.gz archive."""
import hashlib
import json
import os
import pathlib
import sys
import tarfile
import tempfile
import urllib.error
import urllib.parse
import urllib.request
from datetime import datetime, timezone
from urllib.parse import urlsplit


def safe_path(value):
    if not isinstance(value, str) or not value or "\\" in value or any(ord(ch) < 32 for ch in value):
        raise RuntimeError("Unsafe Storage path")
    parts = value.split("/")
    if value.startswith("/") or any(part in ("", ".", "..") for part in parts):
        raise RuntimeError("Unsafe Storage path")
    if parts[0].endswith(":"):
        raise RuntimeError("Unsafe cross-platform Storage path")
    return pathlib.PurePosixPath(value)


class StorageExporter:
    def __init__(self, base_url, service_key, opener=urllib.request.urlopen):
        parsed = urlsplit(base_url)
        secure_remote = parsed.scheme == "https" and bool(parsed.hostname)
        safe_local = parsed.scheme == "http" and (parsed.hostname or "").lower() in {
            "127.0.0.1", "localhost", "::1"
        }
        if not (secure_remote or safe_local) or not service_key:
            raise RuntimeError("Invalid Supabase Storage backup configuration")
        self.base_url = base_url.rstrip("/")
        self.service_key = service_key
        self.opener = opener

    def api(self, path, method="GET", payload=None):
        body = None if payload is None else json.dumps(payload).encode("utf-8")
        request = urllib.request.Request(
            self.base_url + "/storage/v1/" + path,
            data=body,
            method=method,
            headers={
                "apikey": self.service_key,
                "Authorization": "Bearer " + self.service_key,
                "Content-Type": "application/json",
            },
        )
        try:
            with self.opener(request, timeout=90) as response:
                return response.read()
        except urllib.error.HTTPError as exc:
            raise RuntimeError("Supabase Storage API failed with HTTP " + str(exc.code)) from None

    def export(self, output_path):
        buckets = json.loads(self.api("bucket").decode("utf-8"))
        if not isinstance(buckets, list):
            raise RuntimeError("Unexpected Storage bucket listing")
        manifest = {"created_at": datetime.now(timezone.utc).isoformat(), "buckets": []}
        with tempfile.TemporaryDirectory(prefix="timovo-storage-") as temp:
            root = pathlib.Path(temp)
            for bucket in buckets:
                bucket_id = bucket.get("id")
                bucket_path = safe_path(bucket_id)
                if len(bucket_path.parts) != 1:
                    raise RuntimeError("Invalid Storage bucket ID")
                destination = root / bucket_path
                destination.mkdir(parents=True, exist_ok=True)
                record = {
                    "id": bucket_id,
                    "name": bucket.get("name"),
                    "public": bucket.get("public"),
                    "file_size_limit": bucket.get("file_size_limit"),
                    "allowed_mime_types": bucket.get("allowed_mime_types"),
                    "objects": [],
                }
                manifest["buckets"].append(record)
                seen_dirs, seen_files = set(), set()

                def walk(prefix=""):
                    offset = 0
                    while True:
                        listing = json.loads(self.api(
                            "object/list/" + urllib.parse.quote(bucket_id, safe=""),
                            "POST",
                            {"prefix": prefix, "limit": 100, "offset": offset,
                             "sortBy": {"column": "name", "order": "asc"}},
                        ).decode("utf-8"))
                        if not isinstance(listing, list):
                            raise RuntimeError("Unexpected Storage object-list response")
                        for item in listing:
                            name = item.get("name")
                            if not isinstance(name, str) or not name or "/" in name or name in (".", ".."):
                                raise RuntimeError("Invalid Storage object name")
                            relative_text = prefix + name
                            if item.get("id") is None and not item.get("metadata"):
                                if relative_text not in seen_dirs:
                                    seen_dirs.add(relative_text)
                                    (destination / safe_path(relative_text)).mkdir(parents=True, exist_ok=True)
                                    walk(relative_text + "/")
                                continue
                            relative = safe_path(relative_text)
                            if relative.as_posix() in seen_files:
                                continue
                            seen_files.add(relative.as_posix())
                            target = destination.joinpath(*relative.parts)
                            target.parent.mkdir(parents=True, exist_ok=True)
                            encoded = "/".join(urllib.parse.quote(part, safe="") for part in relative.parts)
                            raw = self.api(
                                "object/" + urllib.parse.quote(bucket_id, safe="") + "/" + encoded
                            )
                            target.write_bytes(raw)
                            record["objects"].append({
                                "path": relative.as_posix(),
                                "bytes": len(raw),
                                "sha256": hashlib.sha256(raw).hexdigest(),
                                "created_at": item.get("created_at"),
                                "updated_at": item.get("updated_at"),
                                "last_accessed_at": item.get("last_accessed_at"),
                                "storage_metadata": item.get("metadata") or {},
                            })
                        if len(listing) < 100:
                            break
                        offset += len(listing)

                walk()
            (root / "TIMOVO-STORAGE-MANIFEST.json").write_text(
                json.dumps(manifest, indent=2, sort_keys=True) + "\n", encoding="utf-8"
            )
            output = pathlib.Path(output_path)
            output.parent.mkdir(parents=True, exist_ok=True)
            with tarfile.open(output, "w:gz") as archive:
                for item in sorted(root.rglob("*")):
                    archive.add(item, arcname=item.relative_to(root).as_posix(), recursive=False)
        return len(manifest["buckets"]), sum(len(b["objects"]) for b in manifest["buckets"])


def main():
    if len(sys.argv) != 2:
        raise SystemExit("Usage: backup_supabase_storage.py OUTPUT.tar.gz")
    exporter = StorageExporter(
        os.environ.get("TIMOVO_SUPABASE_URL", ""),
        os.environ.get("TIMOVO_SUPABASE_SERVICE_ROLE_KEY", ""),
    )
    buckets, objects = exporter.export(sys.argv[1])
    print("Storage export completed: " + str(buckets) + " buckets and " + str(objects) + " objects.")


if __name__ == "__main__":
    try:
        main()
    except Exception as exc:
        print("Storage export failed: " + type(exc).__name__, file=sys.stderr)
        raise SystemExit(1)
