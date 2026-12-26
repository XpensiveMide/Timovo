import hashlib
import importlib.util
import io
import json
import tarfile
import tempfile
import unittest
from pathlib import Path

MODULE_PATH = Path(__file__).resolve().parents[1] / "scripts" / "verify_storage_backup.py"
SPEC = importlib.util.spec_from_file_location("verify_storage_backup", MODULE_PATH)
MODULE = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(MODULE)


class StorageArchiveVerifierTests(unittest.TestCase):
    def build_archive(self, root, object_path="private-docs/user-a/proof.txt", payload=b"synthetic-proof", manifest_path=None):
        archive_path = Path(root) / "storage.tar.gz"
        manifest = {
            "created_at": "2026-01-01T00:00:00+00:00",
            "buckets": [{
                "id": "private-docs",
                "name": "private-docs",
                "public": False,
                "file_size_limit": 1000,
                "allowed_mime_types": ["text/plain"],
                "objects": [{
                    "path": object_path,
                    "bytes": len(payload),
                    "sha256": hashlib.sha256(payload).hexdigest(),
                    "storage_metadata": {"mimetype": "text/plain"}
                }]
            }]
        }
        if manifest_path is not None:
            manifest["buckets"][0]["objects"][0]["path"] = manifest_path
        with tarfile.open(archive_path, "w:gz") as archive:
            info = tarfile.TarInfo("TIMOVO-STORAGE-MANIFEST.json")
            raw = json.dumps(manifest).encode()
            info.size = len(raw)
            archive.addfile(info, io.BytesIO(raw))
            info = tarfile.TarInfo("private-docs/" + object_path.split("/", 1)[1])
            info.size = len(payload)
            archive.addfile(info, io.BytesIO(payload))
        return archive_path

    def test_accepts_synthetic_archive_and_checks_hash(self):
        with tempfile.TemporaryDirectory() as tmp:
            result = MODULE.verify_archive(self.build_archive(tmp))
            self.assertEqual(result, {"buckets": 1, "objects": 1})

    def test_rejects_hash_or_size_mismatch(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = self.build_archive(tmp, payload=b"different-content")
            with self.assertRaisesRegex(RuntimeError, "size or SHA-256 mismatch"):
                MODULE.verify_archive(path)

    def test_rejects_path_traversal_in_manifest(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = self.build_archive(tmp, manifest_path="../escape.txt")
            with self.assertRaisesRegex(RuntimeError, "Unsafe archive member path"):
                MODULE.verify_archive(path)

    def test_rejects_missing_manifest(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "missing.tar.gz"
            with tarfile.open(path, "w:gz"):
                pass
            with self.assertRaisesRegex(RuntimeError, "manifest is missing"):
                MODULE.verify_archive(path)

    def test_rejects_duplicate_archive_members(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = self.build_archive(tmp)
            with tarfile.open(path, "a:gz") as archive:
                info = tarfile.TarInfo("private-docs/user-a/proof.txt")
                info.size = 1
                archive.addfile(info, io.BytesIO(b"x"))
            with self.assertRaisesRegex(RuntimeError, "Duplicate archive member"):
                MODULE.verify_archive(path)


if __name__ == "__main__":
    unittest.main()
