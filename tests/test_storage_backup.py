import hashlib
import importlib.util
import json
import os
import pathlib
import sys
import tarfile
import tempfile
import unittest
from unittest.mock import patch

os.environ.setdefault("TIMOVO_SUPABASE_URL", "https://example.supabase.co")
os.environ.setdefault("TIMOVO_SUPABASE_SERVICE_ROLE_KEY", "unit-test-only")
SPEC = importlib.util.spec_from_file_location(
    "storage_backup", "scripts/backup_supabase_storage.py"
)
storage_backup = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(storage_backup)
VERIFY_SPEC = importlib.util.spec_from_file_location(
    "verify_storage_backup", "scripts/verify_storage_backup.py"
)
verify_storage_backup = importlib.util.module_from_spec(VERIFY_SPEC)
VERIFY_SPEC.loader.exec_module(verify_storage_backup)


class StorageBackupTests(unittest.TestCase):
    def test_backup_url_allows_https_and_loopback_http_only(self):
        self.assertEqual(storage_backup.validate_base_url("https://project.supabase.co"), "https://project.supabase.co")
        self.assertEqual(storage_backup.validate_base_url("http://127.0.0.1:54321"), "http://127.0.0.1:54321")
        self.assertEqual(storage_backup.validate_base_url("http://localhost:54321"), "http://localhost:54321")
        for url in ("http://example.com", "http://192.168.1.10:54321", "ftp://127.0.0.1"):
            with self.subTest(url=url), self.assertRaises(SystemExit):
                storage_backup.validate_base_url(url)

    def test_safe_path_rejects_traversal(self):
        with self.assertRaises(RuntimeError):
            storage_backup.safe_path("../escape")
        with self.assertRaises(RuntimeError):
            storage_backup.safe_path("/absolute")
        for unsafe in ("folder\\\\..\\\\escape", "C:/outside", "folder//file.jpg", "folder/./file.jpg"):
            with self.subTest(path=unsafe):
                with self.assertRaises(RuntimeError):
                    storage_backup.safe_path(unsafe)
        for unsafe in ("folder\\\\..\\\\escape", "C:/outside", "folder//file.jpg", "folder/./file.jpg"):
            with self.subTest(archive_path=unsafe):
                with self.assertRaises(RuntimeError):
                    verify_storage_backup.safe_member(unsafe)
        with self.assertRaises(RuntimeError):
            verify_storage_backup.safe_bucket_id("folder/bucket")

    def test_nested_objects_are_archived_with_hashes_and_bucket_config(self):
        objects = {
            "": [
                {"name": "avatars", "id": None, "metadata": None},
                {"name": "root.jpg", "id": "root-id", "metadata": {"mimetype": "image/jpeg"},
                 "created_at": "2026-12-01T10:00:00Z", "updated_at": "2026-12-02T10:00:00Z"},
            ],
            "avatars/": [
                {"name": "user.jpg", "id": "nested-id", "metadata": {"mimetype": "image/jpeg"}}
            ],
        }
        payloads = {
            "root.jpg": b"root-photo",
            "avatars/user.jpg": b"nested-photo",
        }

        def fake_api(path, method="GET", payload=None):
            if path == "bucket":
                return json.dumps([{
                    "id": "profile-photos", "name": "Profile photos", "public": True,
                    "file_size_limit": 5242880, "allowed_mime_types": ["image/jpeg"]
                }]).encode()
            if path.endswith("/profile-photos") and method == "POST":
                return json.dumps(objects[payload["prefix"]]).encode()
            if path.startswith("object/profile-photos/"):
                key = path.split("object/profile-photos/", 1)[1]
                from urllib.parse import unquote
                return payloads[unquote(key)].__bytes__()
            raise AssertionError("Unexpected mocked API request")

        with tempfile.TemporaryDirectory() as temp:
            archive_path = pathlib.Path(temp) / "storage.tar.gz"
            with patch.object(storage_backup, "api", side_effect=fake_api), patch.object(
                sys, "argv", ["backup_supabase_storage.py", str(archive_path)]
            ):
                storage_backup.main()

            with tarfile.open(archive_path, "r:gz") as archive:
                manifest = json.load(archive.extractfile("TIMOVO-STORAGE-MANIFEST.json"))
                self.assertEqual(manifest["buckets"][0]["public"], True)
                entries = {item["path"]: item for item in manifest["buckets"][0]["objects"]}
                self.assertEqual(set(entries), {"root.jpg", "avatars/user.jpg"})
                self.assertEqual(entries["root.jpg"]["sha256"], hashlib.sha256(b"root-photo").hexdigest())
                self.assertEqual(entries["root.jpg"]["created_at"], "2026-12-01T10:00:00Z")
                self.assertEqual(entries["root.jpg"]["updated_at"], "2026-12-02T10:00:00Z")
                self.assertEqual(entries["avatars/user.jpg"]["bytes"], len(b"nested-photo"))
                self.assertEqual(archive.extractfile("profile-photos/avatars/user.jpg").read(), b"nested-photo")
            result = verify_storage_backup.verify_archive(archive_path)
            self.assertEqual(result, {"buckets": 1, "objects": 2})


    def _write_test_archive(self, archive_path, object_path="photo.jpg", payload=b"photo", sha_override=None, symlink=False):
        digest = hashlib.sha256(payload).hexdigest() if sha_override is None else sha_override
        manifest = {"buckets": [{"id": "private-documents", "objects": [{
            "path": object_path, "bytes": len(payload), "sha256": digest
        }]}]}
        with tarfile.open(archive_path, "w:gz") as archive:
            manifest_bytes = json.dumps(manifest).encode()
            info = tarfile.TarInfo("TIMOVO-STORAGE-MANIFEST.json")
            info.size = len(manifest_bytes)
            archive.addfile(info, __import__("io").BytesIO(manifest_bytes))
            if symlink:
                link = tarfile.TarInfo("private-documents/photo.jpg")
                link.type = tarfile.SYMTYPE
                link.linkname = "../../outside"
                archive.addfile(link)
            else:
                info = tarfile.TarInfo("private-documents/" + object_path)
                info.size = len(payload)
                archive.addfile(info, __import__("io").BytesIO(payload))

    def test_verifier_rejects_tampered_object_bytes(self):
        with tempfile.TemporaryDirectory() as temp:
            archive_path = pathlib.Path(temp) / "tampered.tar.gz"
            self._write_test_archive(archive_path, payload=b"tampered", sha_override=hashlib.sha256(b"original").hexdigest())
            with self.assertRaisesRegex(RuntimeError, "size or SHA-256 mismatch"):
                verify_storage_backup.verify_archive(archive_path)

    def test_verifier_rejects_manifest_path_traversal(self):
        with tempfile.TemporaryDirectory() as temp:
            archive_path = pathlib.Path(temp) / "traversal.tar.gz"
            self._write_test_archive(archive_path, object_path="../outside.jpg")
            with self.assertRaisesRegex(RuntimeError, "Unsafe archive member path"):
                verify_storage_backup.verify_archive(archive_path)

    def test_verifier_rejects_symbolic_links(self):
        with tempfile.TemporaryDirectory() as temp:
            archive_path = pathlib.Path(temp) / "symlink.tar.gz"
            self._write_test_archive(archive_path, symlink=True)
            with self.assertRaisesRegex(RuntimeError, "Unsupported archive member type"):
                verify_storage_backup.verify_archive(archive_path)



if __name__ == "__main__":
    unittest.main()
