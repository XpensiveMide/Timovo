#!/usr/bin/env python3
"""Export current Supabase Storage buckets and object bytes into a manifest tar.gz.

Uses only the Storage REST API with a service-role secret supplied by the
workflow environment. It does not export historical object versions or prove
that the source listing API returned every historical row.
"""
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import sys
import tarfile
import tempfile
from urllib.error import HTTPError, URLError
from urllib.parse import quote
from urllib.request import Request, urlopen

PAGE_SIZE = 1000
MAX_OBJECTS = 2_000_000


class StorageExportError(RuntimeError):
    pass


def safe_path(value: str) -> bool:
    if not isinstance(value, str) or not value or "\\" in value or "\x00" in value:
        return False
    path = PurePosixPath(value)
    return (not path.is_absolute() and "/".join(path.parts) == value
            and all(part not in ("", ".", "..") for part in path.parts))


def api_request(base_url: str, service_key: str, path: str, method="GET", payload=None):
    body = None if payload is None else json.dumps(payload).encode("utf-8")
    headers = {
        "apikey": service_key,
        "Authorization": f"Bearer {service_key}",
        "Accept": "application/json",
    }
    if body is not None:
        headers["Content-Type"] = "application/json"
    request = Request(base_url.rstrip("/") + path, data=body, headers=headers, method=method)
    try:
        with urlopen(request, timeout=90) as response:
            raw = response.read()
    except (HTTPError, URLError, TimeoutError, OSError):
        raise StorageExportError("Supabase Storage API request failed") from None
    if not raw:
        return None
    try:
        return json.loads(raw.decode("utf-8"))
    except (UnicodeDecodeError, json.JSONDecodeError):
        raise StorageExportError("Supabase Storage API returned invalid JSON") from None


def download_object(base_url: str, service_key: str, bucket: str, path: str, destination: Path):
    url = (
        base_url.rstrip("/") + "/storage/v1/object/"
        + quote(bucket, safe="") + "/" + quote(path, safe="/")
    )
    request = Request(url, headers={
        "apikey": service_key,
        "Authorization": f"Bearer {service_key}",
    })
    try:
        with urlopen(request, timeout=180) as response, destination.open("wb") as output:
            digest = hashlib.sha256()
            size = 0
            while True:
                chunk = response.read(1024 * 1024)
                if not chunk:
                    break
                output.write(chunk)
                digest.update(chunk)
                size += len(chunk)
    except (HTTPError, URLError, TimeoutError, OSError):
        raise StorageExportError("Supabase Storage object download failed") from None
    return size, digest.hexdigest()


def normalized_name(prefix: str, name: str) -> str:
    if not isinstance(name, str) or not name:
        raise StorageExportError("Storage API returned an invalid object name")
    if prefix and (name.startswith(prefix) or name == prefix.rstrip("/")):
        result = name
    else:
        result = prefix + name
    result = result.rstrip("/")
    if not safe_path(result):
        raise StorageExportError("Storage API returned an unsafe object path")
    return result


def list_bucket_objects(base_url: str, service_key: str, bucket_id: str):
    queue = [""]
    visited_prefixes = set()
    objects = {}
    endpoint = "/storage/v1/object/list/" + quote(bucket_id, safe="")
    while queue:
        prefix = queue.pop(0)
        if prefix in visited_prefixes:
            continue
        visited_prefixes.add(prefix)
        offset = 0
        while True:
            rows = api_request(base_url, service_key, endpoint, "POST", {
                "prefix": prefix,
                "limit": PAGE_SIZE,
                "offset": offset,
                "sortBy": {"column": "name", "order": "asc"},
            })
            if not isinstance(rows, list):
                raise StorageExportError("Storage object listing returned an invalid response")
            for row in rows:
                if not isinstance(row, dict):
                    raise StorageExportError("Storage object listing contains an invalid row")
                name = row.get("name")
                path = normalized_name(prefix, name)
                is_folder = row.get("id") is None and row.get("metadata") is None
                if is_folder:
                    queue.append(path + "/")
                    continue
                if path in objects:
                    raise StorageExportError("Storage object listing contains duplicate paths")
                objects[path] = {
                    "path": path,
                    "source_metadata": row,
                }
                if len(objects) > MAX_OBJECTS:
                    raise StorageExportError("Storage object count exceeds the configured safety limit")
            offset += len(rows)
            if len(rows) < PAGE_SIZE:
                break
    return [objects[path] for path in sorted(objects)]


def export_storage(output_path: Path, base_url: str, service_key: str):
    if not base_url.startswith("https://") or not service_key:
        raise StorageExportError("A valid HTTPS Supabase URL and service-role key are required")
    buckets = api_request(base_url, service_key, "/storage/v1/bucket")
    if not isinstance(buckets, list):
        raise StorageExportError("Storage bucket listing returned an invalid response")
    bucket_ids = set()
    for bucket in buckets:
        if not isinstance(bucket, dict):
            raise StorageExportError("Storage bucket listing contains an invalid row")
        bucket_id = bucket.get("id")
        if not isinstance(bucket_id, str) or not safe_path(bucket_id) or len(PurePosixPath(bucket_id).parts) != 1:
            raise StorageExportError("Storage bucket listing contains an unsafe bucket ID")
        if bucket_id in bucket_ids:
            raise StorageExportError("Storage bucket listing contains duplicate IDs")
        bucket_ids.add(bucket_id)

    output_path.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="timovo-storage-export-") as temporary:
        temp_root = Path(temporary)
        manifest = {"version": 1, "scope": "current objects only; historical versions are not exported",
                    "buckets": [], "objects": []}
        staged = []
        for bucket in buckets:
            bucket_id = bucket["id"]
            manifest["buckets"].append({
                "id": bucket_id,
                "name": bucket.get("name"),
                "public": bucket.get("public"),
                "file_size_limit": bucket.get("file_size_limit"),
                "allowed_mime_types": bucket.get("allowed_mime_types"),
            })
            for item in list_bucket_objects(base_url, service_key, bucket_id):
                object_path = item["path"]
                local_path = temp_root / bucket_id / Path(*PurePosixPath(object_path).parts)
                local_path.parent.mkdir(parents=True, exist_ok=True)
                size, digest = download_object(base_url, service_key, bucket_id, object_path, local_path)
                archive_name = f"objects/{bucket_id}/{object_path}"
                manifest["objects"].append({
                    "bucket": bucket_id,
                    "path": object_path,
                    "size": size,
                    "sha256": digest,
                    "archive_path": archive_name,
                    "source_metadata": item["source_metadata"],
                })
                staged.append((local_path, archive_name))

        manifest_bytes = json.dumps(manifest, ensure_ascii=False, sort_keys=True, separators=(",", ":")).encode("utf-8")
        with tarfile.open(output_path, mode="w:gz") as archive:
            info = tarfile.TarInfo("manifest.json")
            info.size = len(manifest_bytes)
            archive.addfile(info, __import__("io").BytesIO(manifest_bytes))
            for local_path, archive_name in staged:
                archive.add(str(local_path), arcname=archive_name, recursive=False)
    return {"buckets": len(buckets), "objects": len(manifest["objects"]),
            "bytes": sum(item["size"] for item in manifest["objects"])}


def main(argv=None) -> int:
    args = sys.argv[1:] if argv is None else argv
    if len(args) != 1:
        print("Usage: backup_supabase_storage.py OUTPUT.tar.gz", file=sys.stderr)
        return 2
    try:
        result = export_storage(
            Path(args[0]),
            os.environ.get("TIMOVO_SUPABASE_URL", ""),
            os.environ.get("TIMOVO_SUPABASE_SERVICE_ROLE_KEY", ""),
        )
    except StorageExportError as exc:
        print(f"Storage export failed: {exc}", file=sys.stderr)
        return 1
    print(f"Captured {result['buckets']} buckets and {result['objects']} current objects ({result['bytes']} bytes).")
    print("NOTE: historical object versions and full metadata restoration are not included.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
