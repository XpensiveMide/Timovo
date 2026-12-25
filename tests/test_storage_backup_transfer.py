"""Tests for Storage export and encrypted Dropbox transfer helpers."""
import json
import tempfile
import unittest
from unittest.mock import patch
from pathlib import Path

from scripts.backup_supabase_storage import StorageExporter, safe_path
from scripts.upload_encrypted_backup_to_dropbox import dropbox_content_hash, upload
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

    def test_allows_http_only_for_loopback_storage_endpoint(self):
        exporter = StorageExporter("http://127.0.0.1:54321", "key")
        self.assertEqual(exporter.base_url, "http://127.0.0.1:54321")
        with self.assertRaisesRegex(RuntimeError, "Invalid Supabase"):
            StorageExporter("http://example.com", "key")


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
                    "size": source.stat().st_size,
                    "content_hash": dropbox_content_hash(source)
                }).encode())
            result = upload(source, "/TIMOVO/backup.gpg", "synthetic-token", opener)
            self.assertEqual(result, source.stat().st_size)
            self.assertEqual(captured["request"].get_header("Authorization"), "Bearer synthetic-token")
            self.assertEqual(captured["request"].get_header("Content-type"), "application/octet-stream")

    def test_rejects_dropbox_content_hash_mismatch(self):
        with tempfile.TemporaryDirectory() as temp:
            source = self.make_file(temp)
            def opener(request, timeout=0):
                return FakeResponse(json.dumps({
                    "path_lower": "/timovo/backup.gpg",
                    "size": source.stat().st_size,
                    "content_hash": "0" * 64
                }).encode())
            with self.assertRaisesRegex(RuntimeError, "content hash"):
                upload(source, "/TIMOVO/backup.gpg", "synthetic-token", opener)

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

    def test_uploads_large_encrypted_archive_in_ordered_chunks(self):
        with tempfile.TemporaryDirectory() as temp:
            source = self.make_file(temp, content=b"abcdefghijk")
            requests = []
            def opener(request, timeout=0):
                requests.append(request)
                if request.full_url.endswith("/upload_session/start"):
                    return FakeResponse(json.dumps({"session_id": "synthetic-session"}).encode())
                if request.full_url.endswith("/upload_session/append_v2"):
                    return FakeResponse(b"")
                if request.full_url.endswith("/upload_session/finish"):
                    return FakeResponse(json.dumps({
                        "path_lower": "/timovo/large.gpg", "size": 11,
                        "content_hash": dropbox_content_hash(source)
                    }).encode())
                raise AssertionError("Unexpected Dropbox endpoint")
            with patch("scripts.upload_encrypted_backup_to_dropbox.CHUNK_SIZE", 4):
                result = upload(source, "/TIMOVO/large.gpg", "synthetic-token", opener)
            self.assertEqual(result, 11)
            self.assertEqual(len(requests), 3)
            self.assertTrue(requests[0].full_url.endswith("/upload_session/start"))
            append_args = json.loads(requests[1].get_header("Dropbox-api-arg"))
            self.assertEqual(append_args["cursor"]["offset"], 4)
            finish_args = json.loads(requests[2].get_header("Dropbox-api-arg"))
            self.assertEqual(finish_args["cursor"]["offset"], 8)
            self.assertEqual(finish_args["commit"]["path"], "/TIMOVO/large.gpg")

    def test_rejects_empty_or_oversized_archive_before_network_call(self):
        with tempfile.TemporaryDirectory() as temp:
            empty = self.make_file(temp, "empty.gpg", b"")
            with self.assertRaisesRegex(RuntimeError, "supported upload limit"):
                upload(empty, "/TIMOVO/empty.gpg", "token")
            large = self.make_file(temp, "large.gpg", b"01234567890")
            with patch("scripts.upload_encrypted_backup_to_dropbox.MAX_UPLOAD_BYTES", 10):
                with self.assertRaisesRegex(RuntimeError, "supported upload limit"):
                    upload(large, "/TIMOVO/large.gpg", "token")


if __name__ == "__main__":
    unittest.main()
