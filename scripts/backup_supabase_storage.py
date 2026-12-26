#!/usr/bin/env python3
"""Export Supabase Storage object bytes and bucket metadata into a tar.gz archive.

This helper is read-only. It never logs object paths, response bodies, or credentials.
"""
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


def safe_relative_path(value):
    if not isinstance(value, str) or not value or "\\" in value or any(ord(ch) < 32 for ch in value):
        raise RuntimeError("Unsafe Storage path")
    parts = value.split("/")
    if value.startswith("/") or any(part in ("", ".", "..") for part in parts):
        raise RuntimeError("Unsafe Storage path")
    if parts[0].endswith(":"):
        raise RuntimeError("Unsafe cross-platform Storage path")
    return pathlib.PurePosixPath(value)


class StorageClient:
    def __init__(self, base_url, service_key, opener=urllib.request.urlopen):
        parsed = urllib.parse.urlparse(base_url)
        if parsed.scheme != "https" or not parsed.netloc or parsed.username or parsed.password:
            raise RuntimeError("Supabase URL must be a valid HTTPS URL")
        if not isinstance(service_key, str) or not service_key:
            raise RuntimeError("Supabase Storage credentials are missing")
        self.base = base_url.rstrip("/") + "/storage/v1/"
        self.key = service_key
        self.opener = opener

    def request(self, path, method="GET", payload=None):
        body = None if payload is None else json.dumps(payload).encode("utf-8")
        request = urllib.request.Request(
            self.base + path,
            data=body,
            method=method,
            headers={
                "apikey": self.key,
                "Authorization": "Bearer " + self.key,
                "Content-Type": "application/json",
            },
        )
        try:
            with self.opener(request, timeout=120) as response:
                return response
        except urllib.error.HTTPError as exc:
            raise RuntimeError("Supabase Storage API request failed (HTTP " + str(exc.code) + ")") from None
        except urllib.error.URLError:
            raise RuntimeError("Supabase Storage API connection failed") from None

    def json_request(self, path, method="GET", payload=None):
        with self.request(path, method, payload) as response:
            try:
                return json.loads(response.read().decode("utf-8"))
            except (UnicodeDecodeError, json.JSONDecodeError):
                raise RuntimeError("Supabase Storage returned an invalid JSON response") from None

    def download_to(self, path, destination):
        digest = hashlib.sha256()
        size = 0
        with self.request(path) as response, open(destination, "wb") as target:
            while True:
                chunk = response.read(1024 * 1024)
                if not chunk:
                    break
                target.write(chunk)
                digest.update(chunk)
                size += len(chunk)
        return size, digest.hexdigest()


def export_storage(client, output_path):
    buckets = client.json_request("bucket")
    if not isinstance(buckets, list):
        raise RuntimeError("Unexpected Storage bucket inventory")
    manifest = {
        "created_at": datetime.now(timezone.utc).isoformat(),
        "buckets": [],
    }
    total_objects = 0

    with tempfile.TemporaryDirectory(prefix="timovo-storage-export-") as temp_dir:
        root = pathlib.Path(temp_dir)
        for bucket in buckets:
            if not isinstance(bucket, dict):
                raise RuntimeError("Invalid Storage bucket metadata")
            bucket_id = bucket.get("id")
            bucket_path = safe_relative_path(bucket_id)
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
            visited_directories = set()
            seen_objects = set()

            def walk(prefix=""):
                offset = 0
                while True:
                    listing = client.json_request(
                        "object/list/" + urllib.parse.quote(bucket_id, safe=""),
                        "POST",
                        {
                            "prefix": prefix,
                            "limit": 100,
                            "offset": offset,
                            "sortBy": {"column": "name", "order": "asc"},
                        },
                    )
                    if not isinstance(listing, list):
                        raise RuntimeError("Unexpected Storage object-list response")
                    for entry in listing:
                        if not isinstance(entry, dict):
                            raise RuntimeError("Invalid Storage object metadata")
                        name = entry.get("name")
                        if not isinstance(name, str) or not name or "/" in name:
                            raise RuntimeError("Invalid Storage object name")
                        relative_text = prefix + name
                        relative = safe_relative_path(relative_text)
                        if entry.get("id") is None and not entry.get("metadata"):
                            directory = relative.as_posix()
                            if directory not in visited_directories:
                                visited_directories.add(directory)
                                (destination / pathlib.Path(*relative.parts)).mkdir(parents=True, exist_ok=True)
                                walk(directory + "/")
                            continue
                        object_key = relative.as_posix()
                        if object_key in seen_objects:
                            raise RuntimeError("Duplicate Storage object path returned by API")
                        seen_objects.add(object_key)
                        target = destination.joinpath(*relative.parts)
                        target.parent.mkdir(parents=True, exist_ok=True)
                        encoded_path = "/".join(
                            urllib.parse.quote(part, safe="") for part in relative.parts
                        )
                        object_url = (
                            "object/" + urllib.parse.quote(bucket_id, safe="") + "/" + encoded_path
                        )
                        size, digest = client.download_to(object_url, target)
                        record["objects"].append({
                            "path": object_key,
                            "bytes": size,
                            "sha256": digest,
                            "created_at": entry.get("created_at"),
                            "updated_at": entry.get("updated_at"),
                            "last_accessed_at": entry.get("last_accessed_at"),
                            "storage_metadata": entry.get("metadata") or {},
                        })
                    if len(listing) < 100:
                        break
                    offset += len(listing)

            walk()
            total_objects += len(record["objects"])

        (root / "TIMOVO-STORAGE-MANIFEST.json").write_text(
            json.dumps(manifest, indent=2, sort_keys=True) + "\\n",
            encoding="utf-8",
        )
        output = pathlib.Path(output_path)
        output.parent.mkdir(parents=True, exist_ok=True)
        with tarfile.open(output, "w:gz") as archive:
            for item in sorted(root.rglob("*")):
                archive.add(
                    item,
                    arcname=item.relative_to(root).as_posix(),
                    recursive=False,
                )

    return {"buckets": len(buckets), "objects": total_objects}


def main():
    if len(sys.argv) != 2:
        raise SystemExit("Usage: backup_supabase_storage.py OUTPUT.tar.gz")
    client = StorageClient(
        os.environ.get("TIMOVO_SUPABASE_URL", ""),
        os.environ.get("TIMOVO_SUPABASE_SERVICE_ROLE_KEY", ""),
    )
    result = export_storage(client, sys.argv[1])
    print(
        "Storage export completed: "
        + str(result["buckets"]) + " buckets and "
        + str(result["objects"]) + " objects. Object names are not logged."
    )


if __name__ == "__main__":
    try:
        main()
    except Exception as exc:
        print("Storage export failed: " + type(exc).__name__, file=sys.stderr)
        raise SystemExit(1)
