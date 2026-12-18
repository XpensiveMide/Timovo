#!/usr/bin/env python3
"""Verify a TIMOVO Storage tar.gz without extracting untrusted paths."""
import hashlib
import json
import sys
import tarfile

if len(sys.argv) != 2:
    raise SystemExit("Usage: verify_storage_backup.py storage.tar.gz")
archive_path = sys.argv[1]
try:
    with tarfile.open(archive_path, "r:gz") as archive:
        members = archive.getmembers()
        by_name = {member.name: member for member in members}
        if len(by_name) != len(members):
            raise SystemExit("Archive contains duplicate paths.")
        if any(member.issym() or member.islnk() or member.isdev() for member in members):
            raise SystemExit("Archive contains an unsupported link or device entry.")
        if any(name.startswith("/") or ".." in name.split("/") for name in by_name):
            raise SystemExit("Archive contains an unsafe path.")
        manifest_member = by_name.get("manifest.json")
        if not manifest_member or not manifest_member.isfile():
            raise SystemExit("Archive manifest is missing.")
        stream = archive.extractfile(manifest_member)
        manifest = json.load(stream)
        if manifest.get("format") != 1 or not isinstance(manifest.get("buckets"), list):
            raise SystemExit("Unsupported Storage archive manifest.")
        expected = {"manifest.json"}
        object_count = 0
        for bucket in manifest["buckets"]:
            bucket_id = bucket.get("id")
            if not isinstance(bucket_id, str) or not bucket_id:
                raise SystemExit("Invalid bucket identifier in manifest.")
            for obj in bucket.get("objects", []):
                path = obj.get("archive_path")
                if not isinstance(path, str) or not path.startswith(f"objects/{bucket_id}/"):
                    raise SystemExit("Invalid object archive path.")
                member = by_name.get(path)
                if not member or not member.isfile():
                    raise SystemExit(f"Missing object bytes: {path}")
                content = archive.extractfile(member).read()
                if len(content) != obj.get("size") or hashlib.sha256(content).hexdigest() != obj.get("sha256"):
                    raise SystemExit(f"Object integrity check failed: {path}")
                expected.add(path)
                object_count += 1
        if set(by_name) != expected:
            raise SystemExit("Archive contains unmanifested files.")
except (OSError, tarfile.TarError, json.JSONDecodeError) as error:
    raise SystemExit(f"Invalid Storage archive: {error}")
print(f"Storage archive verified: {len(manifest['buckets'])} buckets and {object_count} objects; every object hash matches.")
