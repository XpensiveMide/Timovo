import importlib.util
import pathlib
import tempfile
import unittest
from types import SimpleNamespace
from unittest.mock import Mock

SPEC = importlib.util.spec_from_file_location(
    "verify_auth_backup", "scripts/verify_auth_backup.py"
)
module = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(module)


class AuthBackupVerifierTests(unittest.TestCase):
    def test_accepts_archive_with_users_and_identities(self):
        with tempfile.TemporaryDirectory() as temp:
            path = pathlib.Path(temp) / "auth.dump"
            path.write_bytes(b"PGDMP-test-fixture")
            runner = Mock(return_value=SimpleNamespace(
                returncode=0,
                stdout=(
                    "; Archive header\n"
                    "1; 0 0 TABLE DATA auth users postgres\n"
                    "2; 0 0 TABLE DATA auth identities postgres\n"
                )
            ))
            self.assertEqual(module.verify_auth_dump(path, runner=runner), 2)
            runner.assert_called_once()

    def test_rejects_archive_missing_identities(self):
        with tempfile.TemporaryDirectory() as temp:
            path = pathlib.Path(temp) / "auth.dump"
            path.write_bytes(b"PGDMP-test-fixture")
            runner = Mock(return_value=SimpleNamespace(
                returncode=0,
                stdout="1; 0 0 TABLE DATA auth users postgres\n"
            ))
            with self.assertRaisesRegex(RuntimeError, "missing required account tables"):
                module.verify_auth_dump(path, runner=runner)

    def test_rejects_non_custom_archive(self):
        with tempfile.TemporaryDirectory() as temp:
            path = pathlib.Path(temp) / "auth.dump"
            path.write_bytes(b"plain sql")
            with self.assertRaises(RuntimeError):
                module.verify_auth_dump(path)


if __name__ == "__main__":
    unittest.main()
