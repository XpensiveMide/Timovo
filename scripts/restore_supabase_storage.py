#!/usr/bin/env python3
"""Restore a TIMOVO Storage archive only into an explicitly approved local target.

This deliberately rejects hosted Supabase URLs. It is a local recovery-drill
helper, not a production migration command.
"""
import io
import json
import os
import sys
import tarfile
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path
from urllib.parse import urlparse

try:
    from .verify_storage_backup import safe_bucket_id, safe_member, verify_archive
except ImportError:
    from verify_storage_backup import safe_bucket_id, safe_member, verify_archive


def require_local_target(base_url, allow_flag):
    parsed = urlparse(base_url)
    host = (parsed.hostname or "").lower()
    if allow_flag != "YES":
        raise RuntimeError("Set TIMOVO_ALLOW_LOCAL_STORAGE_RESTORE=YES for a disposable local restore")
    if parsed.scheme != "http" or host not in ("127.0.0.1", "localhost", "::1"):
        raise RuntimeError("Storage restore is restricted to an HTTP loopback target")
    if parsed.port is None:
        raise RuntimeError("Local Supabase target must include its explicit port")
    return base_url.rstrip("/")


def request_json(base_url, key, path, method, payload, opener):
    request = urllib.request.Request(
        base_url + "/storage/v1/" + path,
        data=json.dumps(payload).encode("utf-8"),
        method=method,
        headers={
            "apikey": key,
            "Authorization": "Bearer " + key,
            "Content-Type": "application/json",
        },
    )
    try:
        with opener(request, timeout=60) as response:
            raw = response.read()
            return json.loads(raw.decode("utf-8")) if raw else {}
    except urllib.error.HTTPError as exc:
        if exc.code in (400, 409) and method == "POST" and path == "bucket":
            bucket_id = payload.get("id") if isinstance(payload, dict) else None
            if not isinstance(bucket_id, str) or not bucket_id:
                raise RuntimeError("Local Storage bucket conflict has no valid bucket ID") from None
            update_payload = {
                field: payload[field]
                for field in ("public", "file_size_limit", "allowed_mime_types")
                if field in payload
            }
            return request_json(
                base_url, key, "bucket/" + urllib.parse.quote(bucket_id, safe=""),
                "PUT", update_payload, opener
            )
        raise RuntimeError("Local Storage bucket restore failed at " + method + " " + path + " with HTTP " + str(exc.code)) from None


def restore_archive(archive_path, base_url, key, allow_flag, opener=urllib.request.urlopen):
    target = require_local_target(base_url, allow_flag)
    if not key:
        raise RuntimeError("Local Supabase service-role key is required")
    verify_archive(archive_path)
    restored_buckets = 0
    restored_objects = 0
    with tarfile.open(archive_path, "r:gz") as archive:
        members = {safe_member(m.name, allow_directory=m.isdir()).as_posix(): m for m in archive.getmembers()}
        manifest = json.load(archive.extractfile(members["TIMOVO-STORAGE-MANIFEST.json"]))
        for bucket in manifest["buckets"]:
            bucket_id = safe_bucket_id(bucket["id"]).as_posix()
            settings = {
                "id": bucket_id,
                "name": bucket.get("name") or bucket_id,
                "public": bool(bucket.get("public")),
                "file_size_limit": bucket.get("file_size_limit"),
                "allowed_mime_types": bucket.get("allowed_mime_types"),
            }
            request_json(target, key, "bucket", "POST", settings, opener)
            restored_buckets += 1
            for item in bucket["objects"]:
                relative = safe_member(item["path"])
                member_name = (safe_bucket_id(bucket_id) / relative).as_posix()
                member = members.get(member_name)
                if member is None or not member.isfile():
                    raise RuntimeError("Verified Storage archive member disappeared")
                stream = archive.extractfile(member)
                body = stream.read()
                metadata = item.get("storage_metadata") or {}
                mime = metadata.get("mimetype") or "application/octet-stream"
                encoded = "/".join(urllib.parse.quote(part, safe="") for part in relative.parts)
                request = urllib.request.Request(
                    target + "/storage/v1/object/" + urllib.parse.quote(bucket_id, safe="") + "/" + encoded,
                    data=body,
                    method="POST",
                    headers={
                        "apikey": key,
                        "Authorization": "Bearer " + key,
                        "Content-Type": mime,
                        "x-upsert": "true",
                    },
                )
                try:
                    with opener(request, timeout=120) as response:
                        response.read()
                except urllib.error.HTTPError as exc:
                    raise RuntimeError("Local Storage object restore failed with HTTP " + str(exc.code)) from None
                restored_objects += 1
    return {"buckets": restored_buckets, "objects": restored_objects}


def main():
    if len(sys.argv) != 2:
        raise SystemExit("Usage: restore_supabase_storage.py ARCHIVE.tar.gz")
    base_url = os.environ.get("TIMOVO_RESTORE_TARGET_URL", "")
    key = os.environ.get("TIMOVO_RESTORE_SERVICE_ROLE_KEY", "")
    allow_flag = os.environ.get("TIMOVO_ALLOW_LOCAL_STORAGE_RESTORE", "")
    result = restore_archive(sys.argv[1], base_url, key, allow_flag)
    print("Local Storage restore completed: " + str(result["buckets"]) +
          " buckets and " + str(result["objects"]) + " objects.")


if __name__ == "__main__":
    try:
        main()
    except Exception as exc:
        print("Local Storage restore failed: " + type(exc).__name__, file=sys.stderr)
        raise SystemExit(1)
