#!/usr/bin/env python3
"""Verify a TIMOVO Storage tar.gz archive without extracting its contents."""
import hashlib
import json
import pathlib
import sys
import tarfile


def safe_member(name, allow_directory=False):
    if not isinstance(name, str) or not name or "\\" in name or any(ord(ch) < 32 for ch in name):
        raise RuntimeError("Unsafe archive member path")
    raw = name[:-1] if allow_directory and name.endswith("/") else name
    parts = raw.split("/")
    if not raw or raw.startswith("/") or any(part in ("", ".", "..") for part in parts):
        raise RuntimeError("Unsafe archive member path")
    if parts[0].endswith(":"):
        raise RuntimeError("Unsafe cross-platform archive member path")
    return pathlib.PurePosixPath(raw)

def safe_bucket_id(bucket_id):
    path = safe_member(bucket_id)
    if len(path.parts) != 1:
        raise RuntimeError("Invalid bucket ID in manifest")
    return path


def verify_archive(archive_path):
    with tarfile.open(archive_path, "r:gz") as archive:
        members = {}
        for member in archive.getmembers():
            path = safe_member(member.name, allow_directory=member.isdir())
            if member.issym() or member.islnk() or not (member.isfile() or member.isdir()):
                raise RuntimeError("Unsupported archive member type")
            key = path.as_posix().rstrip("/")
            if key in members:
                raise RuntimeError("Duplicate archive member")
            members[key] = member

        manifest_member = members.get("TIMOVO-STORAGE-MANIFEST.json")
        if manifest_member is None or not manifest_member.isfile():
            raise RuntimeError("Storage manifest is missing")
        source = archive.extractfile(manifest_member)
        manifest = json.load(source)
        if not isinstance(manifest.get("buckets"), list):
            raise RuntimeError("Storage manifest has an invalid bucket list")

        expected = {}
        for bucket in manifest["buckets"]:
            bucket_id = bucket.get("id")
            safe_bucket_id(bucket_id)
            objects = bucket.get("objects")
            if not isinstance(objects, list):
                raise RuntimeError("Invalid object list in manifest")
            for item in objects:
                relative = safe_member(item.get("path", ""))
                key = (pathlib.PurePosixPath(bucket_id) / relative).as_posix()
                if key in expected:
                    raise RuntimeError("Duplicate object in manifest")
                expected[key] = item

        actual = {
            name for name, member in members.items()
            if member.isfile() and name != "TIMOVO-STORAGE-MANIFEST.json"
        }
        if actual != set(expected):
            raise RuntimeError("Archive files do not match manifest object paths")

        for name, item in expected.items():
            member = members[name]
            if not member.isfile():
                raise RuntimeError("Manifest object is not a regular file")
            digest = hashlib.sha256()
            size = 0
            stream = archive.extractfile(member)
            while True:
                chunk = stream.read(1024 * 1024)
                if not chunk:
                    break
                size += len(chunk)
                digest.update(chunk)
            if size != item.get("bytes") or digest.hexdigest() != item.get("sha256"):
                raise RuntimeError("Storage object size or SHA-256 mismatch")

        return {"buckets": len(manifest["buckets"]), "objects": len(expected)}


if __name__ == "__main__":
    if len(sys.argv) != 2:
        raise SystemExit("Usage: verify_storage_backup.py ARCHIVE.tar.gz")
    try:
        result = verify_archive(sys.argv[1])
        print("Storage archive verified: " + str(result["buckets"]) +
              " buckets, " + str(result["objects"]) + " objects; all hashes match.")
    except Exception as exc:
        print("Storage archive verification failed: " + type(exc).__name__, file=sys.stderr)
        raise SystemExit(1)
