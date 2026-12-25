"""Tests for Storage export and encrypted Dropbox transfer helpers."""
import json
import tempfile
import unittest
from pathlib import Path

from scripts.backup_supabase_storage import StorageExporter, safe_path
from scripts.upload_encrypted_backup_to_dropbox import upload
from scripts.verify_storage_backup import verify_archive


class FakeResponse:
    def __init__(self, body):
        self.body = body
    def __enter__(self):
        return self
    def __exit__(self, *args):
        return False
    def read(self):
        return self.body


class StorageExporterTests(unittest.TestCase):
    def test_exports_object_bytes_and_manifest_with_matching_hash(self):
        payload = b"synthetic-storage-file"
        requests = []
        def opener(request, timeout=0):
            requests.append(request)
            path = request.full_url
            if path.endswith("/storage/v1/bucket"):
                return FakeResponse(json.dumps([{
                    "id": "private-documents", "name": "private-documents",
                    "public": False, "file_size_limit": 5242880,
                    "allowed_mime_types": ["text/plain"]
                }]).encode())
            if path.endswith("/storage/v1/object/list/private-documents"):
                return FakeResponse(json.dumps([{
                    "name": "sample.txt", "id": "synthetic-id",
                    "metadata": {"mimetype": "text/plain"}
                }]).encode())
            if path.endswith("/storage/v1/object/private-documents/sample.txt"):
                return FakeResponse(payload)
            raise AssertionError("Unexpected Storage request: " + path)

        with tempfile.TemporaryDirectory() as temp:
            archive = Path(temp) / "storage.tar.gz"
            result = StorageExporter(
                "https://synthetic.supabase.co", "synthetic-key", opener
            ).export(archive)
            self.assertEqual(result, (1, 1))
            self.assertEqual(verify_archive(archive), {"buckets": 1, "objects": 1})
            self.assertEqual(len(requests), 3)

    def test_rejects_unsafe_storage_paths(self):
        for value in ("../escape", "/absolute", "bucket\\escape", "a//b"):
            with self.subTest(value=value):
                with self.assertRaises(RuntimeError):
                    safe_path(value)

    def test_rejects_non_https_storage_endpoint(self):
        with self.assertRaisesRegex(RuntimeError, "Invalid Supabase"):
            StorageExporter("http://localhost:54321", "key")


class DropboxUploaderTests(unittest.TestCase):
    def make_file(self, temp, name="backup.gpg", content=b"ciphertext"):
        path = Path(temp) / name
        path.write_bytes(content)
        return path

    def test_uploads_only_encrypted_file_and_checks_response_metadata(self):
        with tempfile.TemporaryDirectory() as temp:
            source = self.make_file(temp)
            captured = {}
            def opener(request, timeout=0):
                captured["request"] = request
                return FakeResponse(json.dumps({
                    "path_lower": "/timovo/backup.gpg",
                    "size": source.stat().st_size
                }).encode())
            result = upload(source, "/TIMOVO/backup.gpg", "synthetic-token", opener)
            self.assertEqual(result, source.stat().st_size)
            self.assertEqual(captured["request"].get_header("Authorization"), "Bearer synthetic-token")
            self.assertEqual(captured["request"].get_header("Content-type"), "application/octet-stream")

    def test_rejects_plaintext_archive(self):
        with tempfile.TemporaryDirectory() as temp:
            source = self.make_file(temp, "backup.sql")
            with self.assertRaisesRegex(RuntimeError, "Only encrypted"):
                upload(source, "/TIMOVO/backup.gpg", "token")

    def test_rejects_unsafe_dropbox_destination(self):
        with tempfile.TemporaryDirectory() as temp:
            source = self.make_file(temp)
            with self.assertRaisesRegex(RuntimeError, "safe absolute"):
                upload(source, "/TIMOVO/../escape.gpg", "token")

    def test_rejects_empty_or_oversized_archive_before_network_call(self):
        with tempfile.TemporaryDirectory() as temp:
            empty = self.make_file(temp, "empty.gpg", b"")
            with self.assertRaisesRegex(RuntimeError, "single-upload limit"):
                upload(empty, "/TIMOVO/empty.gpg", "token")
            large = self.make_file(temp, "large.gpg")
            large.write_bytes(b"")
            with large.open("wb") as handle:
                handle.truncate(140 * 1024 * 1024 + 1)
            with self.assertRaisesRegex(RuntimeError, "single-upload limit"):
                upload(large, "/TIMOVO/large.gpg", "token")


if __name__ == "__main__":
    unittest.main()
