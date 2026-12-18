#!/usr/bin/env python3
"""Offline regression tests for TIMOVO's encrypted backup helpers."""
import hashlib
import json
import subprocess
import sys
import tarfile
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent
VERIFY_STORAGE = ROOT / "verify_storage_backup.py"
VERIFY_SQL = ROOT / "verify_supabase_cli_backup.py"

class BackupHelperTests(unittest.TestCase):
    def test_storage_archive_integrity_passes(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            payload = b"private test object bytes"
            object_path = "objects/profile-photos/user/photo.jpg"
            (root / "payload").write_bytes(payload)
            manifest = {
                "format": 1,
                "buckets": [{
                    "id": "profile-photos",
                    "objects": [{
                        "path": "user/photo.jpg",
                        "archive_path": object_path,
                        "size": len(payload),
                        "sha256": hashlib.sha256(payload).hexdigest(),
                        "metadata": {"mimetype": "image/jpeg"},
                    }],
                }],
            }
            (root / "manifest.json").write_text(json.dumps(manifest), encoding="utf-8")
            archive_path = root / "valid.tar.gz"
            with tarfile.open(archive_path, "w:gz") as archive:
                archive.add(root / "manifest.json", arcname="manifest.json")
                archive.add(root / "payload", arcname=object_path)
            result = subprocess.run([sys.executable, str(VERIFY_STORAGE), str(archive_path)], capture_output=True, text=True)
            self.assertEqual(result.returncode, 0, result.stderr + result.stdout)
            self.assertIn("1 objects", result.stdout)

    def test_storage_archive_detects_corrupted_bytes(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            manifest = {
                "format": 1,
                "buckets": [{
                    "id": "private-documents",
                    "objects": [{
                        "path": "driver/a.pdf",
                        "archive_path": "objects/private-documents/driver/a.pdf",
                        "size": 10,
                        "sha256": hashlib.sha256(b"original").hexdigest(),
                        "metadata": {},
                    }],
                }],
            }
            (root / "manifest.json").write_text(json.dumps(manifest), encoding="utf-8")
            (root / "object").write_bytes(b"tampered")
            archive_path = root / "bad.tar.gz"
            with tarfile.open(archive_path, "w:gz") as archive:
                archive.add(root / "manifest.json", arcname="manifest.json")
                archive.add(root / "object", arcname="objects/private-documents/driver/a.pdf")
            result = subprocess.run([sys.executable, str(VERIFY_STORAGE), str(archive_path)], capture_output=True, text=True)
            self.assertNotEqual(result.returncode, 0)
            self.assertIn("integrity check failed", result.stderr)

    def test_sql_export_verifier_accepts_expected_filtered_exports(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            (root / "roles.sql").write_text("CREATE ROLE authenticated;", encoding="utf-8")
            (root / "schema.sql").write_text("CREATE SCHEMA public; CREATE TABLE public.profiles(id uuid);", encoding="utf-8")
            (root / "data.sql").write_text("COPY public.profiles (id) FROM stdin;", encoding="utf-8")
            result = subprocess.run([
                sys.executable, str(VERIFY_SQL),
                str(root / "roles.sql"), str(root / "schema.sql"), str(root / "data.sql")
            ], capture_output=True, text=True)
            self.assertEqual(result.returncode, 0, result.stderr + result.stdout)

    def test_sql_export_verifier_rejects_auth_rows(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            (root / "roles.sql").write_text("CREATE ROLE authenticated;", encoding="utf-8")
            (root / "schema.sql").write_text("CREATE SCHEMA public; CREATE TABLE public.profiles(id uuid);", encoding="utf-8")
            (root / "data.sql").write_text("COPY auth.users (id) FROM stdin;", encoding="utf-8")
            result = subprocess.run([
                sys.executable, str(VERIFY_SQL),
                str(root / "roles.sql"), str(root / "schema.sql"), str(root / "data.sql")
            ], capture_output=True, text=True)
            self.assertNotEqual(result.returncode, 0)
            self.assertIn("Unexpected Auth", result.stderr)

if __name__ == "__main__":
    unittest.main(verbosity=2)
