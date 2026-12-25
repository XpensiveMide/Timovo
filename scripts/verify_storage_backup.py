#!/usr/bin/env python3
"""Verify a TIMOVO Storage archive without extracting untrusted tar members.

Archive contract v1:
- manifest.json at archive root
- manifest.buckets: [{id, name, public, file_size_limit, allowed_mime_types}]
- manifest.objects: [{bucket, path, size, sha256, archive_path}]
- object bytes stored at objects/<bucket>/<path>
This validates archive integrity, not whether the source project was fully listed.
"""
import hashlib
import json
import re
import sys
import tarfile
from pathlib import PurePosixPath

MAX_MANIFEST_BYTES = 16 * 1024 * 1024
SHA256 = re.compile(r"^[0-9a-f]{64}$")


class StorageArchiveError(RuntimeError):
    pass


def safe_relative_path(value: str) -> bool:
    if not isinstance(value, str) or not value or "\\" in value or "\x00" in value:
        return False
    path = PurePosixPath(value)
    return (not path.is_absolute() and "/".join(path.parts) == value
            and all(part not in ("", ".", "..") for part in path.parts))


def verify_archive(archive_path: str) -> dict:
    try:
        archive = tarfile.open(archive_path, mode="r:gz")
    except (OSError, tarfile.TarError):
        raise StorageArchiveError("Storage archive is unreadable") from None

    with archive:
        members = archive.getmembers()
        names = [m.name for m in members]
        if len(names) != len(set(names)):
            raise StorageArchiveError("Storage archive contains duplicate member names")
        for member in members:
            if not safe_relative_path(member.name) or not member.isfile():
                raise StorageArchiveError("Storage archive contains an unsafe or non-regular member")
        manifest_members = [m for m in members if m.name == "manifest.json"]
        if len(manifest_members) != 1 or manifest_members[0].size > MAX_MANIFEST_BYTES:
            raise StorageArchiveError("Storage archive must contain one bounded manifest.json")
        stream = archive.extractfile(manifest_members[0])
        if stream is None:
            raise StorageArchiveError("Storage manifest cannot be read")
        try:
            manifest = json.loads(stream.read(MAX_MANIFEST_BYTES + 1).decode("utf-8"))
        except (UnicodeDecodeError, json.JSONDecodeError):
            raise StorageArchiveError("Storage manifest is not valid UTF-8 JSON") from None
        if not isinstance(manifest, dict) or manifest.get("version") != 1:
            raise StorageArchiveError("Unsupported Storage manifest version")
        buckets = manifest.get("buckets")
        objects = manifest.get("objects")
        if not isinstance(buckets, list) or not isinstance(objects, list):
            raise StorageArchiveError("Storage manifest buckets and objects must be arrays")
        bucket_ids = set()
        for bucket in buckets:
            if (not isinstance(bucket, dict) or not isinstance(bucket.get("id"), str)
                    or not safe_relative_path(bucket["id"]) or len(PurePosixPath(bucket["id"]).parts) != 1):
                raise StorageArchiveError("Storage manifest contains an invalid bucket")
            if bucket["id"] in bucket_ids:
                raise StorageArchiveError("Storage manifest contains duplicate bucket IDs")
            bucket_ids.add(bucket["id"])

        by_name = {m.name: m for m in members}
        expected_members = {"manifest.json"}
        seen_objects = set()
        total_bytes = 0
        for item in objects:
            if not isinstance(item, dict):
                raise StorageArchiveError("Storage manifest contains an invalid object")
            bucket = item.get("bucket")
            path = item.get("path")
            size = item.get("size")
            digest = item.get("sha256")
            archive_name = item.get("archive_path")
            if bucket not in bucket_ids or not safe_relative_path(path):
                raise StorageArchiveError("Storage manifest contains an unsafe object path")
            if not isinstance(size, int) or isinstance(size, bool) or size < 0:
                raise StorageArchiveError("Storage manifest contains an invalid object size")
            if not isinstance(digest, str) or not SHA256.fullmatch(digest):
                raise StorageArchiveError("Storage manifest contains an invalid SHA-256 digest")
            expected_name = f"objects/{bucket}/{path}"
            if archive_name != expected_name or not safe_relative_path(archive_name):
                raise StorageArchiveError("Storage manifest archive path does not match object identity")
            if archive_name in seen_objects:
                raise StorageArchiveError("Storage manifest contains duplicate objects")
            seen_objects.add(archive_name)
            member = by_name.get(archive_name)
            if member is None or member.size != size:
                raise StorageArchiveError("Storage object is missing or its size does not match")
            content = archive.extractfile(member)
            if content is None:
                raise StorageArchiveError("Storage object bytes cannot be read")
            hasher = hashlib.sha256()
            read_size = 0
            while True:
                chunk = content.read(1024 * 1024)
                if not chunk:
                    break
                read_size += len(chunk)
                hasher.update(chunk)
            if read_size != size or hasher.hexdigest() != digest:
                raise StorageArchiveError("Storage object integrity check failed")
            expected_members.add(archive_name)
            total_bytes += size

        if set(names) != expected_members:
            raise StorageArchiveError("Storage archive contains unmanifested members")
        return {"buckets": len(buckets), "objects": len(objects), "bytes": total_bytes}


def main(argv=None) -> int:
    args = sys.argv[1:] if argv is None else argv
    if len(args) != 1:
        print("Usage: verify_storage_backup.py STORAGE_ARCHIVE.tar.gz", file=sys.stderr)
        return 2
    try:
        result = verify_archive(args[0])
    except StorageArchiveError as exc:
        print(f"Storage archive verification failed: {exc}", file=sys.stderr)
        return 1
    print(f"PASS: {result['buckets']} buckets, {result['objects']} objects, {result['bytes']} bytes verified")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
