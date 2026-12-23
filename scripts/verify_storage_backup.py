#!/usr/bin/env python3
"""Verify a TIMOVO Storage archive without extracting untrusted paths."""
import hashlib
import json
import sys
import tarfile
from pathlib import PurePosixPath

EXPECTED_BUCKETS = {
    "driver-documents", "parcel-delivery-evidence", "profile-photos",
    "trip-voice-notes", "vehicle-documents",
}


def main():
    if len(sys.argv) != 2:
        raise SystemExit("Usage: verify_storage_backup.py ARCHIVE.tar.gz")
    with tarfile.open(sys.argv[1], "r:gz") as archive:
        members = archive.getmembers()
        names = set()
        for member in members:
            path = PurePosixPath(member.name)
            if path.is_absolute() or ".." in path.parts or not member.isfile():
                raise RuntimeError("Archive contains an unsafe or non-regular entry")
            if member.name in names:
                raise RuntimeError("Archive contains duplicate paths")
            names.add(member.name)
        if "manifest.json" not in names:
            raise RuntimeError("Storage archive is missing manifest.json")
        manifest_file = archive.extractfile("manifest.json")
        manifest = json.load(manifest_file)
        if manifest.get("format") != 1:
            raise RuntimeError("Unsupported storage manifest format")
        if set(manifest.get("buckets", {})) != EXPECTED_BUCKETS:
            raise RuntimeError("Storage manifest bucket inventory is incomplete")
        objects = manifest.get("objects")
        if not isinstance(objects, list):
            raise RuntimeError("Storage manifest object list is invalid")
        expected_files = {"manifest.json"}
        for item in objects:
            bucket, name = item.get("bucket"), item.get("name")
            if bucket not in EXPECTED_BUCKETS or not isinstance(name, str) or not name:
                raise RuntimeError("Invalid object entry in storage manifest")
            relative = PurePosixPath(bucket) / PurePosixPath(name)
            if relative.is_absolute() or ".." in relative.parts:
                raise RuntimeError("Unsafe object path in storage manifest")
            archive_name = relative.as_posix()
            if archive_name in expected_files:
                raise RuntimeError("Duplicate object path in storage manifest")
            expected_files.add(archive_name)
            stream = archive.extractfile(archive_name)
            if stream is None:
                raise RuntimeError(f"Missing archived object: {bucket}/{name}")
            digest = hashlib.sha256()
            size = 0
            while True:
                chunk = stream.read(1024 * 1024)
                if not chunk:
                    break
                digest.update(chunk)
                size += len(chunk)
            if size != item.get("size") or digest.hexdigest() != item.get("sha256"):
                raise RuntimeError(f"Integrity check failed: {bucket}/{name}")
        if names != expected_files:
            raise RuntimeError("Archive has unlisted files or missing manifest entries")
        for bucket in EXPECTED_BUCKETS:
            count = sum(1 for item in objects if item["bucket"] == bucket)
            if manifest["buckets"][bucket].get("objects") != count:
                raise RuntimeError(f"Bucket count mismatch: {bucket}")
    print(f"Storage archive verified; objects={len(objects)}; buckets={len(EXPECTED_BUCKETS)}")


if __name__ == "__main__":
    try:
        main()
    except Exception as exc:
        print(f"Storage archive verification failed: {exc}", file=sys.stderr)
        raise SystemExit(1)
