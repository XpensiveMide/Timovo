import importlib.util
import json
import tempfile
import unittest
from pathlib import Path

MODULE_PATH = Path(__file__).resolve().parents[1] / "scripts" / "upload_encrypted_backup_to_dropbox.py"
SPEC = importlib.util.spec_from_file_location("dropbox_backup_uploader", MODULE_PATH)
MODULE = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(MODULE)


class FakeResponse:
    def __init__(self, payload):
        self.payload = payload

    def __enter__(self):
        return self

    def __exit__(self, *args):
        return None

    def read(self):
        return self.payload


class FakeDropbox:
    def __init__(self, expected_path, expected_size, mismatch=False):
        self.expected_path = expected_path
        self.expected_size = expected_size
        self.mismatch = mismatch
        self.calls = []

    def __call__(self, request, timeout):
        endpoint = request.full_url.rsplit("/", 1)[-1]
        args = json.loads(request.get_header("Dropbox-api-arg"))
        body = request.data or b""
        self.calls.append((endpoint, args, body))
        if endpoint == "start":
            return FakeResponse(b'{"session_id":"synthetic-session"}')
        if endpoint == "finish":
            path = "/wrong/path.gpg" if self.mismatch else self.expected_path.lower()
            return FakeResponse(json.dumps({
                "path_lower": path,
                "size": self.expected_size,
            }).encode())
        return FakeResponse(b"")


class DropboxUploaderTests(unittest.TestCase):
    def setUp(self):
        self.old_chunk_size = MODULE.CHUNK_SIZE
        MODULE.CHUNK_SIZE = 4

    def tearDown(self):
        MODULE.CHUNK_SIZE = self.old_chunk_size

    def test_uploads_large_encrypted_archive_in_ordered_chunks(self):
        with tempfile.TemporaryDirectory() as tmp:
            source = Path(tmp) / "backup.gpg"
            source.write_bytes(b"0123456789")
            fake = FakeDropbox("/TIMOVO/backup.gpg", 10)
            result = MODULE.upload(source, "/TIMOVO/backup.gpg", "synthetic-token", opener=fake)
            self.assertEqual(result, 10)
            self.assertEqual([call[0] for call in fake.calls], ["start", "append_v2", "finish"])
            self.assertEqual([len(call[2]) for call in fake.calls], [4, 4, 2])
            self.assertEqual(fake.calls[1][1]["cursor"]["offset"], 4)
            self.assertEqual(fake.calls[2][1]["cursor"]["offset"], 8)

    def test_rejects_unencrypted_archive(self):
        with tempfile.TemporaryDirectory() as tmp:
            source = Path(tmp) / "backup.tar.gz"
            source.write_bytes(b"synthetic")
            with self.assertRaisesRegex(RuntimeError, "Only encrypted"):
                MODULE.upload(source, "/TIMOVO/backup.gpg", "token", opener=FakeDropbox("", 9))

    def test_rejects_unsafe_destination(self):
        for path in ("relative/file.gpg", "/TIMOVO/../escape.gpg", "/TIMOVO//file.gpg"):
            with self.subTest(path=path):
                with self.assertRaises(RuntimeError):
                    MODULE.safe_destination(path)

    def test_rejects_mismatched_dropbox_metadata(self):
        with tempfile.TemporaryDirectory() as tmp:
            source = Path(tmp) / "backup.gpg"
            source.write_bytes(b"abc")
            fake = FakeDropbox("/TIMOVO/backup.gpg", 3, mismatch=True)
            with self.assertRaisesRegex(RuntimeError, "metadata did not match"):
                MODULE.upload(source, "/TIMOVO/backup.gpg", "token", opener=fake)


if __name__ == "__main__":
    unittest.main()
