#!/usr/bin/env python3
"""Offline tests for the encrypted Dropbox backup uploader."""
import importlib.util
import json
import os
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

SPEC = importlib.util.spec_from_file_location(
    "timovo_dropbox_uploader",
    Path(__file__).with_name("upload_encrypted_backup_to_dropbox.py"),
)
UPLOADER = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(UPLOADER)


class FakeResponse:
    def __init__(self, body):
        self.body = body

    def __enter__(self):
        return self

    def __exit__(self, *_args):
        return False

    def read(self):
        return self.body


class DropboxUploaderTests(unittest.TestCase):
    def test_small_encrypted_file_upload_confirms_path_and_size(self):
        target = "/TIMOVO-BACKUP-2026-12-08/01-DATABASE/test.sql.gpg"
        payload = b"encrypted-test-payload"
        with tempfile.TemporaryDirectory() as tmp:
            source = Path(tmp) / "test.sql.gpg"
            source.write_bytes(payload)

            def fake_urlopen(request, timeout):
                self.assertEqual(timeout, 180)
                self.assertEqual(request.data, payload)
                self.assertEqual(request.get_header("Authorization"), "Bearer test-token")
                api_arg = json.loads(request.get_header("Dropbox-api-arg"))
                self.assertEqual(api_arg["path"], target)
                return FakeResponse(json.dumps({
                    "path_lower": target.lower(),
                    "size": len(payload),
                }).encode())

            with patch.dict(os.environ, {"DROPBOX_TOKEN": "test-token"}), \
                 patch.object(sys, "argv", ["uploader", str(source), target]), \
                 patch.object(UPLOADER.urllib.request, "urlopen", side_effect=fake_urlopen):
                UPLOADER.main()

    def test_plaintext_upload_is_rejected_before_network(self):
        with tempfile.TemporaryDirectory() as tmp:
            source = Path(tmp) / "backup.sql"
            source.write_text("not encrypted")
            with patch.dict(os.environ, {"DROPBOX_TOKEN": "test-token"}), \
                 patch.object(sys, "argv", ["uploader", str(source), "/TIMOVO-BACKUP-2026-12-08/01-DATABASE/backup.sql"]):
                with self.assertRaises(SystemExit):
                    UPLOADER.main()

    def test_path_traversal_is_rejected_before_network(self):
        with tempfile.TemporaryDirectory() as tmp:
            source = Path(tmp) / "backup.gpg"
            source.write_bytes(b"encrypted")
            target = "/TIMOVO-BACKUP-2026-12-08/../outside/backup.gpg"
            with patch.dict(os.environ, {"DROPBOX_TOKEN": "test-token"}), \
                 patch.object(sys, "argv", ["uploader", str(source), target]):
                with self.assertRaises(SystemExit):
                    UPLOADER.main()


if __name__ == "__main__":
    unittest.main(verbosity=2)
