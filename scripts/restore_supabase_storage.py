#!/usr/bin/env python3
"""Restore a verified TIMOVO Storage archive into a fresh loopback Supabase bucket namespace."""
import argparse
import hashlib
import json
import pathlib
import sys
import tarfile
import urllib.error
import urllib.parse
import urllib.request

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from verify_storage_backup import verify_archive


def require_loopback(base_url):
    parsed = urllib.parse.urlparse(base_url)
    if parsed.scheme not in ("http", "https") or parsed.hostname not in (
        "localhost", "127.0.0.1", "::1"
    ):
        raise RuntimeError("Storage restore target must be a loopback URL")
    if parsed.username or parsed.password:
        raise RuntimeError("Credentials must not be embedded in the target URL")
    return base_url.rstrip("/")


def request(base_url, key, path, method="GET", payload=None, raw=None, content_type=None, opener=urllib.request.urlopen):
    headers = {"apikey": key, "Authorization": "Bearer " + key}
    body = raw
    if payload is not None:
        headers["Content-Type"] = "application/json"
        body = json.dumps(payload).encode("utf-8")
    elif content_type:
        headers["Content-Type"] = content_type
    req = urllib.request.Request(
        base_url + "/storage/v1/" + path,
        data=body,
        method=method,
        headers=headers,
    )
    try:
        with opener(req, timeout=90) as response:
            return response.read()
    except urllib.error.HTTPError as exc:
        raise RuntimeError("Storage restore API returned HTTP " + str(exc.code)) from None


def restore_archive(archive_path, base_url, key, bucket_prefix="restored-", opener=urllib.request.urlopen):
    base_url = require_loopback(base_url)
    if not key:
        raise RuntimeError("A local Supabase service-role key is required")
    if not bucket_prefix or len(bucket_prefix) > 40 or not bucket_prefix.replace("-", "").replace("_", "").isalnum():
        raise RuntimeError("Invalid target bucket prefix")

    counts = verify_archive(archive_path)
    with tarfile.open(archive_path, "r:gz") as archive:
        manifest = json.load(archive.extractfile("TIMOVO-STORAGE-MANIFEST.json"))
        existing = json.loads(request(base_url, key, "bucket", opener=opener).decode("utf-8"))
        if not isinstance(existing, list):
            raise RuntimeError("Unexpected target bucket listing")
        existing_ids = {item.get("id") for item in existing if isinstance(item, dict)}
        plans = []
        for bucket in manifest["buckets"]:
            source_id = bucket["id"]
            target_id = bucket_prefix + source_id
            if len(target_id) > 100 or target_id in existing_ids:
                raise RuntimeError("Target bucket already exists or has an invalid ID")
            plans.append((bucket, target_id))

        restored = 0
        created = []
        try:
            for bucket, target_id in plans:
                bucket_payload = {
                    "id": target_id,
                    "name": target_id,
                    "public": bool(bucket.get("public", False)),
                    "file_size_limit": bucket.get("file_size_limit"),
                    "allowed_mime_types": bucket.get("allowed_mime_types"),
                }
                # Track the intended bucket before POST: the server may commit
                # creation even if the client loses the response. Deleting a
                # bucket that was not created is harmless during rollback.
                created.append({"id": target_id, "objects": []})
                request(base_url, key, "bucket", method="POST", payload=bucket_payload, opener=opener)
                for item in bucket["objects"]:
                    member_name = pathlib.PurePosixPath(bucket["id"], item["path"]).as_posix()
                    member = archive.getmember(member_name)
                    data = archive.extractfile(member).read()
                    digest = hashlib.sha256(data).hexdigest()
                    if len(data) != item["bytes"] or digest != item["sha256"]:
                        raise RuntimeError("Object changed after archive verification")
                    object_path = "/".join(
                        urllib.parse.quote(part, safe="") for part in item["path"].split("/")
                    )
                    encoded_bucket = urllib.parse.quote(target_id, safe="")
                    metadata = item.get("storage_metadata") or {}
                    mime = metadata.get("mimetype") or metadata.get("contentType") or "application/octet-stream"
                    # Record the intended path before upload: the server may
                    # commit the object even if the client loses the response.
                    # A rollback DELETE is harmless when no object was created.
                    created[-1]["objects"].append(item["path"])
                    request(
                        base_url, key, "object/" + encoded_bucket + "/" + object_path,
                        method="POST", raw=data, content_type=mime, opener=opener
                    )
                    downloaded = request(
                        base_url, key, "object/" + encoded_bucket + "/" + object_path,
                        opener=opener
                    )
                    if len(downloaded) != item["bytes"] or hashlib.sha256(downloaded).hexdigest() != item["sha256"]:
                        raise RuntimeError("Restored Storage object failed byte/hash verification")
                    restored += 1
        except Exception:
            cleanup_failures = []
            for bucket_state in reversed(created):
                encoded_bucket = urllib.parse.quote(bucket_state["id"], safe="")
                if bucket_state["objects"]:
                    try:
                        request(
                            base_url, key, "object/" + encoded_bucket,
                            method="DELETE", payload={"prefixes": bucket_state["objects"]},
                            opener=opener
                        )
                    except Exception:
                        cleanup_failures.append("object cleanup")
                try:
                    request(
                        base_url, key, "bucket/" + encoded_bucket,
                        method="DELETE", opener=opener
                    )
                except Exception:
                    cleanup_failures.append("bucket cleanup")
            if cleanup_failures:
                raise RuntimeError(
                    "Storage restore failed; rollback was incomplete (" +
                    ", ".join(sorted(set(cleanup_failures))) + "). Inspect only the prefixed target buckets."
                ) from None
            raise RuntimeError("Storage restore failed; newly created prefixed buckets were rolled back.") from None

    return {"source_buckets": counts["buckets"], "restored_objects": restored}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("archive")
    parser.add_argument("--target-url", required=True)
    parser.add_argument("--service-role-key", required=True)
    parser.add_argument("--bucket-prefix", default="restored-")
    args = parser.parse_args()
    result = restore_archive(args.archive, args.target_url, args.service_role_key, args.bucket_prefix)
    print("Synthetic Storage restore passed: " + str(result["source_buckets"]) +
          " buckets, " + str(result["restored_objects"]) + " objects; downloaded bytes and SHA-256 hashes matched.")


if __name__ == "__main__":
    try:
        main()
    except Exception as exc:
        print("Storage restore failed: " + type(exc).__name__, file=sys.stderr)
        raise SystemExit(1)
