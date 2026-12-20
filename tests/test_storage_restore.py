import importlib.util
import json
import pathlib
import tarfile
import tempfile
import unittest
from unittest.mock import patch

SPEC = importlib.util.spec_from_file_location(
    "restore_supabase_storage", "scripts/restore_supabase_storage.py"
)
module = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(module)


class StorageRestoreTests(unittest.TestCase):
    def make_archive(self, root):
        archive_path = root / "storage.tar.gz"
        payload = b"synthetic-storage-bytes\n"
        manifest = {
            "buckets": [{
                "id": "source-private",
                "name": "source-private",
                "public": False,
                "file_size_limit": 4096,
                "allowed_mime_types": ["text/plain"],
                "objects": [{
                    "path": "nested/probe.txt",
                    "bytes": len(payload),
                    "sha256": __import__("hashlib").sha256(payload).hexdigest(),
                    "storage_metadata": {"mimetype": "text/plain"},
                }],
            }]
        }
        with tarfile.open(archive_path, "w:gz") as archive:
            info = tarfile.TarInfo("TIMOVO-STORAGE-MANIFEST.json")
            encoded = json.dumps(manifest).encode()
            info.size = len(encoded)
            import io
            archive.addfile(info, io.BytesIO(encoded))
            info = tarfile.TarInfo("source-private/nested/probe.txt")
            info.size = len(payload)
            archive.addfile(info, io.BytesIO(payload))
        return archive_path, payload

    def test_requires_loopback_target(self):
        for url in ("https://project.supabase.co", "http://192.168.1.10:54321"):
            with self.subTest(url=url):
                with self.assertRaisesRegex(RuntimeError, "loopback"):
                    module.require_loopback(url)

    def test_restores_and_download_verifies_object_bytes(self):
        with tempfile.TemporaryDirectory() as temp:
            archive, payload = self.make_archive(pathlib.Path(temp))
            calls = []

            def fake_request(base, key, path, method="GET", payload=None, raw=None,
                             content_type=None, opener=None):
                calls.append((path, method, raw, content_type))
                if path == "bucket" and method == "GET":
                    return b"[]"
                if path == "object/restored-source-private/nested/probe.txt" and method == "GET":
                    return payload_bytes
                return b"{}"

            payload_bytes = payload
            with patch.object(module, "request", side_effect=fake_request):
                result = module.restore_archive(
                    archive, "http://127.0.0.1:54321", "synthetic-key"
                )
            self.assertEqual(result, {"source_buckets": 1, "restored_objects": 1})
            self.assertIn(("bucket", "POST", None, None), calls)
            self.assertIn(("object/restored-source-private/nested/probe.txt",
                           "POST", payload, "text/plain"), calls)

    def test_failed_restore_rolls_back_created_bucket_and_uploaded_objects(self):
        with tempfile.TemporaryDirectory() as temp:
            archive, payload = self.make_archive(pathlib.Path(temp))
            calls = []

            def fake_request(base, key, path, method="GET", payload=None, raw=None,
                             content_type=None, opener=None):
                calls.append((path, method, payload, raw))
                if path == "bucket" and method == "GET":
                    return b"[]"
                if path.endswith("/nested/probe.txt") and method == "GET":
                    raise RuntimeError("simulated verification failure after upload")
                return b"{}"

            with patch.object(module, "request", side_effect=fake_request):
                with self.assertRaisesRegex(RuntimeError, "newly created prefixed buckets were rolled back"):
                    module.restore_archive(
                        archive, "http://127.0.0.1:54321", "synthetic-key"
                    )

            self.assertIn(
                ("object/restored-source-private", "DELETE",
                 {"prefixes": ["nested/probe.txt"]}, None),
                calls
            )
            self.assertIn(
                ("bucket/restored-source-private", "DELETE", None, None),
                calls
            )

    def test_upload_response_failure_still_schedules_object_cleanup(self):
        with tempfile.TemporaryDirectory() as temp:
            archive, payload = self.make_archive(pathlib.Path(temp))
            calls = []

            def fake_request(base, key, path, method="GET", payload=None, raw=None,
                             content_type=None, opener=None):
                calls.append((path, method))
                if path == "bucket" and method == "GET":
                    return b"[]"
                if path == "object/restored-source-private/nested/probe.txt" and method == "POST":
                    # Simulate a server-side commit followed by a lost client response.
                    raise RuntimeError("simulated connection loss after server commit")
                return b"{}"

            with patch.object(module, "request", side_effect=fake_request):
                with self.assertRaisesRegex(RuntimeError, "newly created prefixed buckets were rolled back"):
                    module.restore_archive(
                        archive, "http://127.0.0.1:54321", "synthetic-key"
                    )

            self.assertIn(("object/restored-source-private", "DELETE"), calls)
            self.assertIn(("bucket/restored-source-private", "DELETE"), calls)

    def test_bucket_creation_response_failure_still_schedules_bucket_cleanup(self):
        with tempfile.TemporaryDirectory() as temp:
            archive, _ = self.make_archive(pathlib.Path(temp))
            calls = []

            def fake_request(base, key, path, method="GET", payload=None, raw=None,
                             content_type=None, opener=None):
                calls.append((path, method))
                if path == "bucket" and method == "GET":
                    return b"[]"
                if path == "bucket" and method == "POST":
                    # Simulate server-side bucket creation followed by a lost response.
                    raise RuntimeError("simulated connection loss after bucket commit")
                return b"{}"

            with patch.object(module, "request", side_effect=fake_request):
                with self.assertRaisesRegex(RuntimeError, "newly created prefixed buckets were rolled back"):
                    module.restore_archive(
                        archive, "http://127.0.0.1:54321", "synthetic-key"
                    )

            self.assertIn(("bucket/restored-source-private", "DELETE"), calls)
            self.assertNotIn(("object/restored-source-private", "DELETE"), calls)

    def test_reports_incomplete_rollback_without_exposing_cleanup_errors(self):
        with tempfile.TemporaryDirectory() as temp:
            archive, _ = self.make_archive(pathlib.Path(temp))

            def fake_request(base, key, path, method="GET", payload=None, raw=None,
                             content_type=None, opener=None):
                if path == "bucket" and method == "GET":
                    return b"[]"
                if path.endswith("/nested/probe.txt") and method == "GET":
                    raise RuntimeError("simulated object verification failure")
                if method == "DELETE":
                    raise RuntimeError("private credential detail must not leak")
                return b"{}"

            with patch.object(module, "request", side_effect=fake_request):
                with self.assertRaisesRegex(RuntimeError, "rollback was incomplete") as caught:
                    module.restore_archive(
                        archive, "http://127.0.0.1:54321", "synthetic-key"
                    )

            self.assertNotIn("private credential detail", str(caught.exception))
            self.assertIn("object cleanup", str(caught.exception))
            self.assertIn("bucket cleanup", str(caught.exception))

    def test_refuses_existing_target_bucket_before_writing(self):
        with tempfile.TemporaryDirectory() as temp:
            archive, _ = self.make_archive(pathlib.Path(temp))

            def fake_request(base, key, path, method="GET", **kwargs):
                if path == "bucket" and method == "GET":
                    return b'[{"id":"restored-source-private"}]'
                raise AssertionError("No writes should occur")

            with patch.object(module, "request", side_effect=fake_request):
                with self.assertRaisesRegex(RuntimeError, "already exists"):
                    module.restore_archive(
                        archive, "http://localhost:54321", "synthetic-key"
                    )


if __name__ == "__main__":
    unittest.main()
