import importlib.util
import subprocess
import tempfile
import unittest
from pathlib import Path
from unittest.mock import Mock

MODULE_PATH = Path(__file__).with_name("backup_supabase_auth_data.py")
SPEC = importlib.util.spec_from_file_location("backup_supabase_auth_data", MODULE_PATH)
AUTH_BACKUP = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(AUTH_BACKUP)


class AuthBackupEnvironmentTests(unittest.TestCase):
    def test_rejects_non_postgres_uri(self):
        with self.assertRaises(AUTH_BACKUP.AuthExportError):
            AUTH_BACKUP.postgres_environment("https://example.invalid")

    def test_requires_database_name(self):
        with self.assertRaises(AUTH_BACKUP.AuthExportError):
            AUTH_BACKUP.postgres_environment("postgresql://user:pass@db.example.invalid/")


class AuthBackupExportTests(unittest.TestCase):
    def test_invokes_data_only_auth_schema_dump(self):
        with tempfile.TemporaryDirectory() as directory:
            output = Path(directory) / "auth.sql"

            def runner(command, **kwargs):
                self.assertEqual(command[:4], ["pg_dump", "--data-only", "--schema=auth", "--no-owner"])
                self.assertIn("--no-privileges", command)
                self.assertIn("--format=plain", command)
                self.assertEqual(kwargs["timeout"], 900)
                Path(command[command.index("--file") + 1]).write_text("-- mock auth export\n", encoding="utf-8")

            size = AUTH_BACKUP.export_auth_data(
                output, "postgresql://backup:secret@db.example.invalid:5432/postgres?sslmode=require", runner
            )
            self.assertEqual(size, output.stat().st_size)
            self.assertGreater(size, 0)

    def test_wraps_pg_dump_failure_without_leaking_provider_error(self):
        with tempfile.TemporaryDirectory() as directory:
            output = Path(directory) / "auth.sql"
            runner = Mock(side_effect=subprocess.CalledProcessError(1, ["pg_dump"], stderr="sensitive detail"))
            with self.assertRaisesRegex(AUTH_BACKUP.AuthExportError, "export failed"):
                AUTH_BACKUP.export_auth_data(
                    output, "postgresql://backup:secret@db.example.invalid:5432/postgres", runner
                )

    def test_rejects_empty_export(self):
        with tempfile.TemporaryDirectory() as directory:
            output = Path(directory) / "auth.sql"

            def runner(command, **kwargs):
                Path(command[command.index("--file") + 1]).write_text("", encoding="utf-8")

            with self.assertRaisesRegex(AUTH_BACKUP.AuthExportError, "empty"):
                AUTH_BACKUP.export_auth_data(
                    output, "postgresql://backup:secret@db.example.invalid:5432/postgres", runner
                )


if __name__ == "__main__":
    unittest.main()
