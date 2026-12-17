import importlib.util
import pathlib
import tempfile
import unittest
from types import SimpleNamespace
from unittest.mock import Mock

SPEC = importlib.util.spec_from_file_location(
    "verify_database_backup", "scripts/verify_database_backup.py"
)
module = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(module)


class DatabaseBackupVerifierTests(unittest.TestCase):
    def test_rejects_non_custom_format(self):
        with tempfile.TemporaryDirectory() as temp:
            path = pathlib.Path(temp) / "bad.dump"
            path.write_bytes(b"not-a-dump")
            with self.assertRaises(RuntimeError):
                module.verify_dump(path)

    def test_accepts_readable_custom_archive_without_restoring(self):
        with tempfile.TemporaryDirectory() as temp:
            path = pathlib.Path(temp) / "good.dump"
            path.write_bytes(b"PGDMP-test-fixture")
            runner = Mock(return_value=SimpleNamespace(
                returncode=0,
                stdout="; Archive created at 2026-12-17\n1; 1259 2200 TABLE public profiles postgres\n2; 0 0 ACL public\n"
            ))
            count = module.verify_dump(path, runner=runner)
            self.assertEqual(count, 2)
            runner.assert_called_once()
            self.assertEqual(runner.call_args.args[0][:2], ["pg_restore", "--list"])

    def test_rejects_unreadable_archive(self):
        with tempfile.TemporaryDirectory() as temp:
            path = pathlib.Path(temp) / "broken.dump"
            path.write_bytes(b"PGDMP-broken")
            runner = Mock(return_value=SimpleNamespace(returncode=1, stdout=""))
            with self.assertRaises(RuntimeError):
                module.verify_dump(path, runner=runner)


if __name__ == "__main__":
    unittest.main()
