"""Unit tests for the loopback-only Auth archive restore drill."""
import unittest

from scripts.test_local_auth_archive_restore import local_db_connection, pgpass_escape


class LocalAuthArchiveRestoreTests(unittest.TestCase):
    def test_accepts_loopback_and_removes_password_from_dsn(self):
        dsn, credentials = local_db_connection(
            "postgresql://postgres:pa%3Assword@127.0.0.1:54322/postgres"
        )
        self.assertNotIn("password", dsn)
        self.assertNotIn("pa%3Assword", dsn)
        self.assertEqual(credentials["password"], "pa:ssword")
        self.assertEqual(credentials["host"], "127.0.0.1")

    def test_rejects_hosted_database(self):
        with self.assertRaisesRegex(RuntimeError, "loopback"):
            local_db_connection("postgresql://postgres:secret@db.example.supabase.co:5432/postgres")

    def test_rejects_missing_explicit_port(self):
        with self.assertRaisesRegex(RuntimeError, "loopback"):
            local_db_connection("postgresql://postgres:secret@localhost/postgres")

    def test_pgpass_escapes_delimiters(self):
        self.assertEqual(pgpass_escape(r"pass:word\\x"), r"pass\\:word\\\\\\\\x")


if __name__ == "__main__":
    unittest.main()
