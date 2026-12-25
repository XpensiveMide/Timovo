#!/usr/bin/env python3
"""Offline integrity and path-safety tests for TIMOVO Storage archives."""
import hashlib
import json
from pathlib import Path
import tarfile
import tempfile
import unittest
from io import BytesIO

from verify_storage_backup import StorageArchiveError, verify_archive


class StorageArchiveTests(unittest.TestCase):
    def build(self, root: Path, object_path="documents/sample.txt", content=b"timovo test bytes", declared_hash=None, include_unmanifested=False):
        archive_path = root / "storage.tar.gz"
        bucket = "private-documents"
        digest = declared_hash or hashlib.sha256(content).hexdigest()
        manifest = {
            "version": 1,
            "buckets": [{"id": bucket, "name": bucket, "public": False,
                         "file_size_limit": 5242880, "allowed_mime_types": ["text/plain"]}],
            "objects": [{"bucket": bucket, "path": object_path, "size": len(content),
                         "sha256": digest, "archive_path": f"objects/{bucket}/{object_path}"}],
        }
        with tarfile.open(archive_path, "w:gz") as archive:
            raw = json.dumps(manifest).encode()
            info = tarfile.TarInfo("manifest.json"); info.size = len(raw)
            archive.addfile(info, BytesIO(raw))
            info = tarfile.TarInfo(f"objects/{bucket}/{object_path}"); info.size = len(content)
            archive.addfile(info, BytesIO(content))
            if include_unmanifested:
                extra = tarfile.TarInfo("objects/unlisted.txt"); extra.size = 1
                archive.addfile(extra, BytesIO(b"x"))
        return archive_path

    def test_valid_archive_and_hash(self):
        with tempfile.TemporaryDirectory() as d:
            result = verify_archive(str(self.build(Path(d))))
            self.assertEqual(result, {"buckets": 1, "objects": 1, "bytes": 17})

    def test_path_traversal_rejected(self):
        with tempfile.TemporaryDirectory() as d:
            archive = self.build(Path(d), object_path="../escape.txt")
            with self.assertRaises(StorageArchiveError):
                verify_archive(str(archive))

    def test_hash_mismatch_rejected(self):
        with tempfile.TemporaryDirectory() as d:
            archive = self.build(Path(d), declared_hash="0" * 64)
            with self.assertRaises(StorageArchiveError):
                verify_archive(str(archive))

    def test_missing_object_rejected(self):
        with tempfile.TemporaryDirectory() as d:
            archive = self.build(Path(d), include_unmanifested=True)
            with self.assertRaises(StorageArchiveError):
                verify_archive(str(archive))


if __name__ == "__main__":
    unittest.main()
