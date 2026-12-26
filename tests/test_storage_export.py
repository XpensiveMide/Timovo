import hashlib
import importlib.util
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SPEC = importlib.util.spec_from_file_location(
    "backup_supabase_storage", ROOT / "scripts" / "backup_supabase_storage.py"
)
EXPORTER = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(EXPORTER)
VERIFY_SPEC = importlib.util.spec_from_file_location(
    "verify_storage_backup", ROOT / "scripts" / "verify_storage_backup.py"
)
VERIFIER = importlib.util.module_from_spec(VERIFY_SPEC)
VERIFY_SPEC.loader.exec_module(VERIFIER)


class SyntheticStorageClient:
    def __init__(self):
        self.payload = b"synthetic-private-document"
        self.calls = []

    def json_request(self, path, method="GET", payload=None):
        self.calls.append((path, method, payload))
        if path == "bucket":
            return [{
                "id": "private-docs",
                "name": "private-docs",
                "public": False,
                "file_size_limit": 2048,
                "allowed_mime_types": ["text/plain"],
            }]
        if path.endswith("private-docs") and method == "POST":
            prefix = payload["prefix"]
            if prefix == "":
                return [{"name": "folder", "id": None, "metadata": None}]
            if prefix == "folder/":
                return [{
                    "name": "proof.txt",
                    "id": "synthetic-object-id",
                    "metadata": {"mimetype": "text/plain"},
                    "created_at": "2026-01-01T00:00:00Z",
                }]
        raise AssertionError("Unexpected synthetic Storage API request")

    def download_to(self, path, destination):
        self.calls.append((path, "DOWNLOAD", None))
        Path(destination).write_bytes(self.payload)
        return len(self.payload), hashlib.sha256(self.payload).hexdigest()


# Synthetic-only tests: no live Supabase URL, token, or customer files are used.
class StorageExporterTests(unittest.TestCase):
    def test_exports_nested_synthetic_object_and_verifies_archive(self):
        with tempfile.TemporaryDirectory() as tmp:
            output = Path(tmp) / "storage.tar.gz"
            client = SyntheticStorageClient()
            result = EXPORTER.export_storage(client, output)
            self.assertEqual(result, {"buckets": 1, "objects": 1})
            self.assertTrue(output.is_file())
            self.assertEqual(
                VERIFIER.verify_archive(output),
                {"buckets": 1, "objects": 1},
            )
            self.assertTrue(any(call[2] and call[2].get("prefix") == "folder/" for call in client.calls))
            self.assertTrue(any(call[0].endswith("folder/proof.txt") for call in client.calls))

    def test_rejects_unsafe_paths(self):
        for value in ("../secret", "/absolute", "a//b", "C:/secret", "a\\b"):
            with self.subTest(value=value):
                with self.assertRaises(RuntimeError):
                    EXPORTER.safe_relative_path(value)

    def test_requires_https_and_nonempty_service_key(self):
        with self.assertRaisesRegex(RuntimeError, "HTTPS"):
            EXPORTER.StorageClient("http://example.invalid", "synthetic-key")
        with self.assertRaisesRegex(RuntimeError, "credentials"):
            EXPORTER.StorageClient("https://example.supabase.co", "")


if __name__ == "__main__":
    unittest.main()
