#!/usr/bin/env python3
"""Offline tests for the Supabase SQL export verifier."""
from pathlib import Path
import tempfile
import unittest
from verify_supabase_cli_backup import BackupVerificationError, verify


class VerifyTests(unittest.TestCase):
    def write_set(self, root, roles="CREATE ROLE authenticated;", schema="CREATE TABLE public.example (id uuid);", data="COPY public.example (id) FROM stdin;\n\\.\n"):
        paths = {}
        for name, content in (("roles.sql", roles), ("schema.sql", schema), ("data.sql", data)):
            path = root / name
            path.write_text(content, encoding="utf-8")
            paths[name] = path
        return paths

    def test_valid_exports(self):
        with tempfile.TemporaryDirectory() as d:
            p = self.write_set(Path(d))
            self.assertEqual(set(verify(p["roles.sql"], p["schema.sql"], p["data.sql"])), {"roles", "schema", "data"})

    def test_missing_file_rejected(self):
        with tempfile.TemporaryDirectory() as d:
            p = self.write_set(Path(d)); p["data.sql"].unlink()
            with self.assertRaises(BackupVerificationError):
                verify(p["roles.sql"], p["schema.sql"], p["data.sql"])

    def test_wrong_sql_kind_rejected(self):
        with tempfile.TemporaryDirectory() as d:
            p = self.write_set(Path(d), data="-- no rows exported")
            with self.assertRaises(BackupVerificationError):
                verify(p["roles.sql"], p["schema.sql"], p["data.sql"])

    def test_connection_uri_rejected(self):
        with tempfile.TemporaryDirectory() as d:
            p = self.write_set(Path(d), schema="CREATE TABLE public.example (id uuid);\n-- postgres://postgres:secret@host/db")
            with self.assertRaises(BackupVerificationError):
                verify(p["roles.sql"], p["schema.sql"], p["data.sql"])

    def test_secret_assignment_rejected(self):
        with tempfile.TemporaryDirectory() as d:
            p = self.write_set(Path(d), data="COPY public.example (id) FROM stdin;\n-- DROPBOX_ACCESS_TOKEN=secret")
            with self.assertRaises(BackupVerificationError):
                verify(p["roles.sql"], p["schema.sql"], p["data.sql"])


if __name__ == "__main__":
    unittest.main()
