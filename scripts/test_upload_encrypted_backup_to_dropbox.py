#!/usr/bin/env python3
"""Offline tests for Dropbox encrypted archive upload and integrity checks."""
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest
from unittest.mock import patch

import upload_encrypted_backup_to_dropbox as uploader


class DropboxUploaderTests(unittest.TestCase):
    def test_rejects_unsafe_destination(self):
        with self.assertRaises(uploader.DropboxUploadError):
            uploader.validate_destination("/TIMOVO-BACKUP-2026-12-25/run-1/../escape.gpg")

    def test_rejects_unencrypted_extension(self):
        with tempfile.TemporaryDirectory() as directory:
            source = Path(directory) / "backup.sql"
            source.write_bytes(b"not encrypted")
            with self.assertRaises(uploader.DropboxUploadError):
                uploader.upload_archive(source, "/TIMOVO-BACKUP-2026-12-25/run-1/backup.sql", "token")

    def test_small_upload_verifies_dropbox_content_hash(self):
        with tempfile.TemporaryDirectory() as directory:
            source = Path(directory) / "backup.gpg"
            source.write_bytes(b"encrypted fixture")
            destination = "/TIMOVO-BACKUP-2026-12-25/run-1/backup.gpg"
            digest = uploader.dropbox_content_hash(source)
            response = {"path_lower": destination.lower(), "size": source.stat().st_size, "content_hash": digest}
            with patch.object(uploader, "verify_gpg_encrypted", return_value=True), \
                 patch.object(uploader, "dropbox_request", return_value=response) as request:
                result = uploader.upload_archive(source, destination, "test-token")
            self.assertEqual(result["content_hash"], digest)
            self.assertEqual(request.call_args.args[0], "files/upload")

    def test_large_upload_uses_session_and_checks_finish_response(self):
        with tempfile.TemporaryDirectory() as directory:
            source = Path(directory) / "large.gpg"
            source.write_bytes(b"x" * (uploader.SMALL_UPLOAD_LIMIT + 1))
            destination = "/TIMOVO-BACKUP-2026-12-25/run-2/large.gpg"
            digest = uploader.dropbox_content_hash(source)
            response = {"path_lower": destination.lower(), "size": source.stat().st_size, "content_hash": digest}
            def fake_request(endpoint, token, data, api_arg=None):
                if endpoint.endswith("/start"):
                    return {"session_id": "session-fixture"}
                if endpoint.endswith("/finish"):
                    return response
                return {}
            with patch.object(uploader, "verify_gpg_encrypted", return_value=True), \
                 patch.object(uploader, "dropbox_request", side_effect=fake_request) as request:
                uploader.upload_archive(source, destination, "test-token")
            endpoints = [call.args[0] for call in request.call_args_list]
            self.assertEqual(endpoints[0], "files/upload_session/start")
            self.assertEqual(endpoints[-1], "files/upload_session/finish")

    def test_rejects_plaintext_even_with_gpg_extension(self):
        with tempfile.TemporaryDirectory() as directory:
            source = Path(directory) / "plaintext.gpg"
            source.write_text("this is not encrypted", encoding="utf-8")
            with patch.object(uploader, "verify_gpg_encrypted", return_value=False):
                with self.assertRaises(uploader.DropboxUploadError):
                    uploader.upload_archive(source, "/TIMOVO-BACKUP-2026-12-25/run-4/plaintext.gpg", "token")

    @unittest.skipUnless(shutil.which("gpg"), "GnuPG is not installed")
    def test_real_gpg_symmetric_archive_is_recognized(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            plain = root / "payload.sql"
            passphrase = root / "passphrase"
            encrypted = root / "payload.gpg"
            plain.write_text("fixture data", encoding="utf-8")
            passphrase.write_text("test-only-passphrase-123456789", encoding="utf-8")
            subprocess.run(
                ["gpg", "--batch", "--yes", "--pinentry-mode", "loopback",
                 "--passphrase-file", str(passphrase), "--symmetric",
                 "--cipher-algo", "AES256", "--output", str(encrypted), str(plain)],
                check=True, capture_output=True,
            )
            self.assertTrue(uploader.verify_gpg_encrypted(encrypted))

    def test_rejects_hash_mismatch(self):
        with tempfile.TemporaryDirectory() as directory:
            source = Path(directory) / "backup.gpg"
            source.write_bytes(b"encrypted fixture")
            destination = "/TIMOVO-BACKUP-2026-12-25/run-3/backup.gpg"
            response = {"path_lower": destination.lower(), "size": source.stat().st_size, "content_hash": "0" * 64}
            with patch.object(uploader, "verify_gpg_encrypted", return_value=True), \
                 patch.object(uploader, "dropbox_request", return_value=response):
                with self.assertRaises(uploader.DropboxUploadError):
                    uploader.upload_archive(source, destination, "test-token")


if __name__ == "__main__":
    unittest.main()
