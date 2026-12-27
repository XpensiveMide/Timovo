"""Isolated tests for the Storage metadata-only baseline capture script.

A fake psql executable supplies synthetic JSON; these tests never connect to Supabase.
"""
import json
import os
import pathlib
import subprocess
import tempfile
import unittest


SCRIPT = pathlib.Path("scripts/prepare_storage_schema_baseline.py").resolve()


class StorageSchemaBaselineTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.root = pathlib.Path(self.temp.name)
        self.bin = self.root / "bin"
        self.bin.mkdir()
        self.output = self.root / "storage-baseline.sql"
        self.fixture = self.root / "snapshot.json"
        fake_psql = self.bin / "psql"
        fake_psql.write_text(
            "#!/usr/bin/env python3\n"
            "import os, pathlib, sys\n"
            "sys.stdout.write(pathlib.Path(os.environ['FAKE_PSQL_FIXTURE']).read_text())\n",
            encoding="utf-8",
        )
        fake_psql.chmod(0o755)

    def tearDown(self):
        self.temp.cleanup()

    def base_env(self):
        env = os.environ.copy()
        env.update({
            "PATH": str(self.bin) + os.pathsep + env.get("PATH", ""),
            "FAKE_PSQL_FIXTURE": str(self.fixture),
            "TIMOVO_SCHEMA_SOURCE_DB_URL":
                "postgresql://readonly:synthetic-secret@db.example.test:5432/postgres?sslmode=require",
            "TIMOVO_STORAGE_BASELINE_OUTPUT": str(self.output),
        })
        env.pop("TIMOVO_BACKUP_DB_URL", None)
        return env

    def run_capture(self, snapshot):
        self.fixture.write_text(json.dumps(snapshot), encoding="utf-8")
        return subprocess.run(
            [os.sys.executable, str(SCRIPT)],
            env=self.base_env(), text=True, capture_output=True, check=False,
        )

    def test_captures_bucket_metadata_and_policy_without_object_rows(self):
        result = self.run_capture({
            "buckets": [{
                "id": "private-docs", "name": "private-docs", "owner": None,
                "owner_id": "synthetic-user", "created_at": "2026-01-01T00:00:00Z",
                "updated_at": "2026-01-02T00:00:00Z", "public": False,
                "avif_autodetection": False, "file_size_limit": 1048576,
                "allowed_mime_types": ["image/png", "application/pdf"],
                "type": "STANDARD", "versioning_status": None,
                "lifecycle_configuration": None,
            }],
            "policies": [{
                "schema": "storage", "table": "objects", "name": "user_uploads",
                "permissive": "PERMISSIVE", "command": "INSERT",
                "roles": ["authenticated"], "using": None,
                "check": "(auth.uid()::text = (storage.foldername(name))[1])",
            }],
        })
        self.assertEqual(result.returncode, 0, result.stderr)
        sql = self.output.read_text(encoding="utf-8")
        self.assertIn("INSERT INTO storage.buckets", sql)
        self.assertIn("'private-docs'", sql)
        self.assertIn("ARRAY['image/png', 'application/pdf']::text[]", sql)
        self.assertIn('CREATE POLICY "user_uploads"', sql)
        self.assertIn("WITH CHECK ((auth.uid()::text", sql)
        self.assertNotIn("INSERT INTO storage.objects", sql)
        self.assertNotIn("storage.objects rows", sql)
        self.assertIn("1 buckets and 1 policies", result.stdout)

    def test_quotes_bucket_and_policy_identifiers_and_values(self):
        result = self.run_capture({
            "buckets": [{
                "id": "bucket'one", "name": "owner's files", "owner": None,
                "owner_id": None, "created_at": "2026-01-01T00:00:00Z",
                "updated_at": "2026-01-01T00:00:00Z", "public": True,
                "avif_autodetection": True, "file_size_limit": None,
                "allowed_mime_types": None, "type": "STANDARD",
                "versioning_status": None, "lifecycle_configuration": None,
            }],
            "policies": [{
                "schema": "storage", "table": "objects", "name": 'policy"quoted',
                "permissive": "PERMISSIVE", "command": "SELECT",
                "roles": ["public"], "using": "(bucket_id = 'bucket')",
                "check": None,
            }],
        })
        self.assertEqual(result.returncode, 0, result.stderr)
        sql = self.output.read_text(encoding="utf-8")
        self.assertIn("'bucket''one'", sql)
        self.assertIn("'owner''s files'", sql)
        self.assertIn('CREATE POLICY "policy""quoted"', sql)
        self.assertIn("TO PUBLIC", sql)

    def test_optional_bucket_settings_are_emitted_only_when_present(self):
        result = self.run_capture({
            "buckets": [{
                "id": "archive", "name": "archive", "owner": None,
                "owner_id": None, "created_at": "2026-01-01T00:00:00Z",
                "updated_at": "2026-01-01T00:00:00Z", "public": False,
                "avif_autodetection": False, "file_size_limit": None,
                "allowed_mime_types": None, "type": "STANDARD",
                "versioning_status": "ENABLED",
                "lifecycle_configuration": {"rules": []},
            }],
            "policies": [],
        })
        self.assertEqual(result.returncode, 0, result.stderr)
        sql = self.output.read_text(encoding="utf-8")
        self.assertIn("versioning_status", sql)
        self.assertIn("lifecycle_configuration", sql)
        self.assertIn("::jsonb", sql)
        self.assertIn("rules", sql)

    def test_missing_database_url_fails_closed(self):
        env = self.base_env()
        env.pop("TIMOVO_SCHEMA_SOURCE_DB_URL", None)
        env.pop("TIMOVO_BACKUP_DB_URL", None)
        result = subprocess.run(
            [os.sys.executable, str(SCRIPT)],
            env=env, text=True, capture_output=True, check=False,
        )
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("Missing TIMOVO_SCHEMA_SOURCE_DB_URL", result.stderr)
        self.assertFalse(self.output.exists())

    def test_non_postgres_source_fails_before_psql(self):
        env = self.base_env()
        env["TIMOVO_SCHEMA_SOURCE_DB_URL"] = "https://not-a-database.example.test"
        result = subprocess.run(
            [os.sys.executable, str(SCRIPT)],
            env=env, text=True, capture_output=True, check=False,
        )
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("must be a PostgreSQL URI", result.stderr)
        self.assertFalse(self.output.exists())

    def test_malformed_query_json_fails_without_writing_baseline(self):
        self.fixture.write_text("{not-json", encoding="utf-8")
        result = subprocess.run(
            [os.sys.executable, str(SCRIPT)],
            env=self.base_env(), text=True, capture_output=True, check=False,
        )
        self.assertNotEqual(result.returncode, 0)
        self.assertFalse(self.output.exists())


if __name__ == "__main__":
    unittest.main()
