import importlib.util
import io
import json
import pathlib
import tempfile
import unittest
import urllib.error
from unittest.mock import Mock

SPEC = importlib.util.spec_from_file_location(
    "upload_encrypted_backup_to_dropbox",
    "scripts/upload_encrypted_backup_to_dropbox.py",
)
module = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(module)


class DropboxUploadTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.source = pathlib.Path(self.temp.name) / "backup.sql.gpg"
        self.payload = b"encrypted-backup-payload"
        self.source.write_bytes(self.payload)
        self.destination = "/TIMOVO-BACKUP/01-DATABASE/backup.sql.gpg"

    def tearDown(self):
        self.temp.cleanup()

    def response(self, path=None, size=None):
        return io.BytesIO(json.dumps({
            "path_lower": (path or self.destination).lower(),
            "size": len(self.payload) if size is None else size,
        }).encode())

    def test_upload_accepts_encrypted_archive_and_verifies_dropbox_metadata(self):
        opener = Mock(return_value=self.response())
        uploaded = module.upload(
            self.source, self.destination, "test-token", opener=opener
        )
        self.assertEqual(uploaded, len(self.payload))
        request = opener.call_args.args[0]
        self.assertEqual(request.data, self.payload)
        self.assertEqual(request.get_header("Authorization"), "Bearer test-token")
        self.assertEqual(request.get_header("Content-type"), "application/octet-stream")
        args = json.loads(request.get_header("Dropbox-api-arg"))
        self.assertEqual(args["path"], self.destination)
        self.assertEqual(args["mode"], "add")
        opener.assert_called_once_with(unittest.mock.ANY, timeout=180)

    def test_rejects_plaintext_before_network_call(self):
        plaintext = pathlib.Path(self.temp.name) / "backup.sql"
        plaintext.write_text("private data")
        opener = Mock()
        with self.assertRaisesRegex(RuntimeError, "Only encrypted"):
            module.upload(plaintext, self.destination, "token", opener=opener)
        opener.assert_not_called()

    def test_rejects_empty_archive(self):
        self.source.write_bytes(b"")
        with self.assertRaisesRegex(RuntimeError, "empty"):
            module.upload(self.source, self.destination, "token", opener=Mock())

    def test_rejects_archive_over_single_upload_limit(self):
        self.source.write_bytes(b"x")
        with unittest.mock.patch.object(
            module, "MAX_SINGLE_UPLOAD_BYTES", 0
        ):
            with self.assertRaisesRegex(RuntimeError, "exceeds"):
                module.upload(self.source, self.destination, "token", opener=Mock())

    def test_rejects_unsafe_dropbox_destination(self):
        for path in ("relative/file.gpg", "/safe/../escape.gpg", "/safe//file.gpg", "/safe/"):
            with self.subTest(path=path):
                with self.assertRaisesRegex(RuntimeError, "absolute path"):
                    module.upload(self.source, path, "token", opener=Mock())

    def test_rejects_mismatched_dropbox_size_or_path(self):
        for response in (
            self.response(size=len(self.payload) + 1),
            self.response(path="/different/location.gpg"),
        ):
            with self.subTest(response=response):
                with self.assertRaisesRegex(RuntimeError, "metadata"):
                    module.upload(
                        self.source,
                        self.destination,
                        "token",
                        opener=Mock(return_value=response),
                    )


    def test_rejects_missing_token_before_network_call(self):
        opener = Mock()
        with self.assertRaisesRegex(RuntimeError, "configuration is missing"):
            module.upload(self.source, self.destination, "", opener=opener)
        opener.assert_not_called()

    def test_rejects_malformed_dropbox_response(self):
        for payload in (
            b"not-json",
            json.dumps({"path_lower": None, "size": len(self.payload)}).encode(),
            json.dumps({"path_lower": self.destination.lower(), "size": True}).encode(),
        ):
            with self.subTest(payload=payload):
                with self.assertRaises(RuntimeError):
                    module.upload(
                        self.source,
                        self.destination,
                        "token",
                        opener=Mock(return_value=io.BytesIO(payload)),
                    )

    def test_hides_http_error_response_body(self):
        error = urllib.error.HTTPError(
            "https://dropbox.invalid", 403, "Forbidden", {}, io.BytesIO(b"secret")
        )
        with self.assertRaisesRegex(RuntimeError, "HTTP 403") as caught:
            module.upload(
                self.source,
                self.destination,
                "token",
                opener=Mock(side_effect=error),
            )
        self.assertNotIn("secret", str(caught.exception))


if __name__ == "__main__":
    unittest.main()
