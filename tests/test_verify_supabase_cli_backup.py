"""Tests for the Supabase CLI application-export verifier."""
import tempfile
import unittest
from pathlib import Path

from scripts.verify_supabase_cli_backup import verify_cli_backup


class VerifySupabaseCliBackupTests(unittest.TestCase):
    def write_exports(self, roles, schema, data):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        root = Path(temp.name)
        paths = [root / name for name in ("roles.sql", "schema.sql", "data.sql")]
        for path, value in zip(paths, (roles, schema, data)):
            path.write_text(value, encoding="utf-8")
        return paths

    def valid_exports(self):
        return self.write_exports(
            "CREATE ROLE authenticated;\n",
            "CREATE TABLE public.profiles (id uuid);\nCREATE TABLE public.bookings (id uuid);\n",
            "COPY public.profiles (id) FROM stdin;\n\\.\nCOPY public.bookings (id) FROM stdin;\n\\.\n",
        )

    def test_accepts_application_export_without_managed_schemas(self):
        self.assertEqual(len(verify_cli_backup(*self.valid_exports())), 3)

    def test_rejects_missing_application_data(self):
        paths = self.valid_exports()
        paths[2].write_text("COPY public.profiles (id) FROM stdin;\n\\.\n")
        with self.assertRaisesRegex(RuntimeError, "Application data export"):
            verify_cli_backup(*paths)

    def test_rejects_auth_data_in_application_dump(self):
        paths = self.valid_exports()
        paths[2].write_text(
            "COPY public.profiles (id) FROM stdin;\n\\.\n"
            "COPY public.bookings (id) FROM stdin;\n\\.\n"
            "COPY auth.users (id) FROM stdin;\n\\.\n"
        )
        with self.assertRaisesRegex(RuntimeError, "Managed Auth"):
            verify_cli_backup(*paths)

    def test_rejects_storage_data_in_application_dump(self):
        paths = self.valid_exports()
        paths[2].write_text(
            "COPY public.profiles (id) FROM stdin;\n\\.\n"
            "COPY public.bookings (id) FROM stdin;\n\\.\n"
            "COPY storage.objects (id) FROM stdin;\n\\.\n"
        )
        with self.assertRaisesRegex(RuntimeError, "Managed Storage"):
            verify_cli_backup(*paths)

    def test_rejects_empty_export(self):
        paths = self.valid_exports()
        paths[0].write_text("")
        with self.assertRaisesRegex(RuntimeError, "missing or empty"):
            verify_cli_backup(*paths)


if __name__ == "__main__":
    unittest.main()
