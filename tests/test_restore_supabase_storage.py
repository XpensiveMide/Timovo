"""Tests for loopback-only Supabase Storage archive restoration."""
import hashlib
import io
import json
import tarfile
import tempfile
import unittest
import urllib.error
from pathlib import Path
from unittest.mock import patch

from scripts.restore_supabase_storage import restore_archive


class FakeResponse:
    def __init__(self, body=b"{}"):
        self.body = body
    def __enter__(self):
        return self
    def __exit__(self, *args):
        return False
    def read(self):
        return self.body


class RestoreSupabaseStorageTests(unittest.TestCase):
    def make_archive(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        path = Path(temp.name) / "storage.tar.gz"
        payload = b"synthetic-private-document"
        manifest = {
            "buckets": [{
                "id": "private-documents",
                "name": "private-documents",
                "public": False,
                "file_size_limit": 5242880,
                "allowed_mime_types": ["text/plain"],
                "objects": [{
                    "path": "test/user-proof.txt",
                    "bytes": len(payload),
                    "sha256": hashlib.sha256(payload).hexdigest(),
                    "storage_metadata": {"mimetype": "text/plain"}
                }]
            }]
        }
        with tarfile.open(path, "w:gz") as tar:
            for name, data in {
                "private-documents/test/user-proof.txt": payload,
                "TIMOVO-STORAGE-MANIFEST.json": json.dumps(manifest).encode()
            }.items():
                info = tarfile.TarInfo(name)
                info.size = len(data)
                tar.addfile(info, io.BytesIO(data))
        return path

    def test_restores_bucket_and_object_to_loopback(self):
        requests = []
        def opener(request, timeout=0):
            requests.append(request)
            return FakeResponse()
        result = restore_archive(
            self.make_archive(), "http://127.0.0.1:54321", "synthetic-service-key", "YES", opener
        )
        self.assertEqual(result, {"buckets": 1, "objects": 1})
        self.assertEqual(len(requests), 2)
        self.assertEqual(requests[0].method, "POST")
        self.assertTrue(requests[0].full_url.endswith("/storage/v1/bucket"))
        self.assertEqual(requests[1].method, "POST")
        self.assertIn("/storage/v1/object/private-documents/test/user-proof.txt", requests[1].full_url)
        self.assertEqual(requests[1].get_header("X-upsert"), "true")
        self.assertEqual(requests[1].get_header("Content-type"), "text/plain")

    def test_updates_existing_bucket_with_bucket_specific_endpoint(self):
        requests = []
        def opener(request, timeout=0):
            requests.append(request)
            if request.full_url.endswith("/storage/v1/bucket") and request.method == "POST":
                raise urllib.error.HTTPError(request.full_url, 409, "already exists", {}, None)
            return FakeResponse()
        result = restore_archive(
            self.make_archive(), "http://127.0.0.1:54321", "synthetic-service-key", "YES", opener
        )
        self.assertEqual(result, {"buckets": 1, "objects": 1})
        self.assertEqual(requests[0].method, "POST")
        self.assertEqual(requests[1].method, "PUT")
        self.assertTrue(requests[1].full_url.endswith("/storage/v1/bucket/private-documents"))
        self.assertEqual(
            json.loads(requests[1].data.decode()),
            {"public": False, "file_size_limit": 5242880, "allowed_mime_types": ["text/plain"]}
        )
        self.assertEqual(requests[2].method, "POST")

    def test_treats_bad_request_duplicate_bucket_as_updateable_conflict(self):
        requests = []
        def opener(request, timeout=0):
            requests.append(request)
            if request.full_url.endswith("/storage/v1/bucket") and request.method == "POST":
                raise urllib.error.HTTPError(request.full_url, 400, "already exists", {}, None)
            return FakeResponse()
        result = restore_archive(
            self.make_archive(), "http://127.0.0.1:54321", "synthetic-service-key", "YES", opener
        )
        self.assertEqual(result, {"buckets": 1, "objects": 1})
        self.assertEqual(requests[1].method, "PUT")
        self.assertTrue(requests[1].full_url.endswith("/storage/v1/bucket/private-documents"))

    def test_rejects_hosted_supabase_target(self):
        with self.assertRaisesRegex(RuntimeError, "loopback target"):
            restore_archive(self.make_archive(), "https://example.supabase.co", "key", "YES")

    def test_requires_explicit_local_restore_confirmation(self):
        with self.assertRaisesRegex(RuntimeError, "TIMOVO_ALLOW_LOCAL_STORAGE_RESTORE"):
            restore_archive(self.make_archive(), "http://127.0.0.1:54321", "key", "NO")

    def test_rejects_missing_service_role_key(self):
        with self.assertRaisesRegex(RuntimeError, "service-role key"):
            restore_archive(self.make_archive(), "http://127.0.0.1:54321", "", "YES")


if __name__ == "__main__":
    unittest.main()
