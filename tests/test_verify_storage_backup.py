"""Synthetic tests for TIMOVO Storage archive path and integrity verification."""
import hashlib
import io
import json
import tarfile
import tempfile
import unittest
from pathlib import Path

from scripts.verify_storage_backup import verify_archive


class VerifyStorageBackupTests(unittest.TestCase):
    def archive(self, members):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        path = Path(temp.name) / "storage.tar.gz"
        with tarfile.open(path, "w:gz") as tar:
            for name, data in members.items():
                raw = data if isinstance(data, bytes) else data.encode()
                info = tarfile.TarInfo(name)
                info.size = len(raw)
                tar.addfile(info, io.BytesIO(raw))
        return path

    def valid_members(self, payload=b"synthetic-private-file"):
        manifest = {
            "buckets": [{
                "id": "private-documents",
                "objects": [{
                    "path": "synthetic/user-proof.txt",
                    "bytes": len(payload),
                    "sha256": hashlib.sha256(payload).hexdigest()
                }]
            }]
        }
        return {
            "private-documents/synthetic/user-proof.txt": payload,
            "TIMOVO-STORAGE-MANIFEST.json": json.dumps(manifest)
        }

    def test_accepts_valid_archive_and_hash(self):
        result = verify_archive(self.archive(self.valid_members()))
        self.assertEqual(result, {"buckets": 1, "objects": 1})

    def test_rejects_object_hash_mismatch(self):
        members = self.valid_members(payload=b"expected")
        members["private-documents/synthetic/user-proof.txt"] = b"tampered"
        with self.assertRaisesRegex(RuntimeError, "size or SHA-256 mismatch"):
            verify_archive(self.archive(members))

    def test_rejects_path_traversal_member(self):
        members = self.valid_members()
        members["../escape.txt"] = b"no"
        with self.assertRaisesRegex(RuntimeError, "Unsafe archive member"):
            verify_archive(self.archive(members))

    def test_rejects_manifest_object_without_archive_file(self):
        members = self.valid_members()
        members.pop("private-documents/synthetic/user-proof.txt")
        with self.assertRaisesRegex(RuntimeError, "do not match manifest"):
            verify_archive(self.archive(members))

    def test_rejects_missing_manifest(self):
        with self.assertRaisesRegex(RuntimeError, "manifest is missing"):
            verify_archive(self.archive({"private-documents/readme.txt": b"x"}))


if __name__ == "__main__":
    unittest.main()
