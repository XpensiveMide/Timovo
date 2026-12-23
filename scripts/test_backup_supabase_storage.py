#!/usr/bin/env python3
"""Offline unit test for the Storage exporter; no network or credentials used."""
import importlib.util
import json
import os
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

ROOT = Path(__file__).resolve().parent


def load(name, filename):
    spec = importlib.util.spec_from_file_location(name, ROOT / filename)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


backup = load("timovo_storage_backup", "backup_supabase_storage.py")
verify = load("timovo_storage_verify", "verify_storage_backup.py")


class StorageBackupTest(unittest.TestCase):
    def test_rejects_paths_that_escape_or_normalize(self):
        for name in ("../escape.png", "/absolute.png", "folder//file.png",
                     "folder/./file.png", "folder/../file.png", ""):
            with self.subTest(name=name):
                with self.assertRaises(RuntimeError):
                    backup.validate_storage_name(name)
        self.assertEqual(
            backup.validate_storage_name("user-1/photo.png"),
            ("user-1", "photo.png"),
        )

    def test_exports_and_verifies_every_expected_bucket(self):
        buckets = list(backup.BUCKETS)
        payload = b"synthetic-storage-object"
        calls = []

        def fake_request(url, key, method="GET", body=None):
            calls.append((url, method, body))
            if url.endswith("/storage/v1/bucket"):
                return json.dumps([{"name": name} for name in buckets]).encode()
            if "/storage/v1/object/list/" in url:
                bucket = url.rsplit("/", 1)[-1]
                rows = ([{"name": "fixture.png", "id": "object-1",
                          "metadata": {"mimetype": "image/png"}}]
                        if bucket == "profile-photos" and body.get("prefix") == "" else [])
                return json.dumps(rows).encode()
            if url.endswith("/storage/v1/object/profile-photos/fixture.png"):
                return payload
            raise AssertionError("Unexpected Storage API route in offline test")

        with tempfile.TemporaryDirectory() as tmp:
            archive = Path(tmp) / "storage.tar.gz"
            with patch.dict(os.environ, {
                "TIMOVO_SUPABASE_URL": "https://example.supabase.co",
                "TIMOVO_SUPABASE_SERVICE_ROLE_KEY": "synthetic-test-key",
            }), patch.object(backup, "request", side_effect=fake_request), \
                 patch.object(sys, "argv", ["backup_supabase_storage.py", str(archive)]):
                backup.main()
            self.assertTrue(archive.is_file())
            self.assertTrue(any("/storage/v1/bucket" in call[0] for call in calls))
            with patch.object(sys, "argv", ["verify_storage_backup.py", str(archive)]):
                verify.main()


if __name__ == "__main__":
    unittest.main()
