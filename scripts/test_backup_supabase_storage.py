#!/usr/bin/env python3
"""Offline tests for Storage exporter path and API pagination behavior."""
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import backup_supabase_storage as exporter
from verify_storage_backup import verify_archive


class StorageExporterTests(unittest.TestCase):
    def test_rejects_unsafe_bucket_ids(self):
        with patch.object(exporter, "api_request", return_value=[{"id": "../unsafe"}]):
            with self.assertRaises(exporter.StorageExportError):
                exporter.export_storage(Path("/tmp/unused.tar.gz"), "https://example.supabase.co", "test-key")

    def test_exports_nested_object_and_verifier_accepts_it(self):
        bucket_rows = [{"id": "private-documents", "name": "private-documents",
                        "public": False, "file_size_limit": 5000000,
                        "allowed_mime_types": ["application/pdf"]}]
        list_rows = [
            {"name": "proofs", "id": None, "metadata": None},
        ]
        file_rows = [
            {"name": "proofs/receipt.pdf", "id": "object-id",
             "metadata": {"size": 4, "mimetype": "application/pdf"},
             "owner": "user-id", "created_at": "2026-01-01T00:00:00Z"},
        ]
        def fake_api(base, key, path, method="GET", payload=None):
            if path == "/storage/v1/bucket":
                return bucket_rows
            if payload["prefix"] == "":
                return list_rows
            if payload["prefix"] == "proofs/":
                return file_rows
            return []
        def fake_download(base, key, bucket, path, destination):
            destination.write_bytes(b"PDF!")
            import hashlib
            return 4, hashlib.sha256(b"PDF!").hexdigest()
        with tempfile.TemporaryDirectory() as directory:
            archive = Path(directory) / "storage.tar.gz"
            with patch.object(exporter, "api_request", side_effect=fake_api), \
                 patch.object(exporter, "download_object", side_effect=fake_download):
                result = exporter.export_storage(archive, "https://example.supabase.co", "test-key")
            self.assertEqual(result["objects"], 1)
            self.assertEqual(verify_archive(str(archive))["objects"], 1)

    def test_rejects_duplicate_object_paths(self):
        rows = [{"name": "a.txt", "id": "id1", "metadata": {"size": 1}},
                {"name": "a.txt", "id": "id2", "metadata": {"size": 1}}]
        with patch.object(exporter, "api_request", return_value=rows):
            with self.assertRaises(exporter.StorageExportError):
                exporter.list_bucket_objects("https://example.supabase.co", "key", "bucket")


if __name__ == "__main__":
    unittest.main()
