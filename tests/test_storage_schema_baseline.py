import importlib.util
import unittest
from pathlib import Path

MODULE_PATH = Path(__file__).resolve().parents[1] / "scripts" / "prepare_storage_schema_baseline.py"
SPEC = importlib.util.spec_from_file_location("storage_schema_baseline", MODULE_PATH)
MODULE = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(MODULE)


class StorageBaselineTests(unittest.TestCase):
    def setUp(self):
        self.snapshot = {
            "buckets": [{
                "id": "driver-documents",
                "name": "driver-documents",
                "public": False,
                "file_size_limit": 10485760,
                "allowed_mime_types": ["image/jpeg", "application/pdf"],
            }],
            "policies": [{
                "schema": "storage",
                "table": "objects",
                "name": "driver docs read",
                "permissive": "PERMISSIVE",
                "command": "SELECT",
                "roles": ["authenticated"],
                "using": "(bucket_id = 'driver-documents')",
                "check": None,
            }],
        }

    def test_generates_bucket_upsert_and_replayable_policy(self):
        sql = MODULE.build_storage_baseline_sql(self.snapshot)
        self.assertIn("ON CONFLICT (id) DO UPDATE", sql)
        self.assertIn('DROP POLICY IF EXISTS "driver docs read" ON "storage"."objects"', sql)
        self.assertIn('CREATE POLICY "driver docs read" ON "storage"."objects"', sql)
        self.assertIn("TO \"authenticated\"", sql)
        self.assertIn("USING ((bucket_id = 'driver-documents'))", sql)
        self.assertTrue(sql.startswith("BEGIN;"))
        self.assertTrue(sql.rstrip().endswith("COMMIT;"))

    def test_quotes_policy_identifiers_and_bucket_literals(self):
        snapshot = {
            "buckets": [{
                "id": "owner's-files",
                "name": "owner's files",
                "public": True,
                "file_size_limit": None,
                "allowed_mime_types": None,
            }],
            "policies": [{
                "schema": "storage",
                "table": "objects",
                "name": 'owner "read"',
                "permissive": "RESTRICTIVE",
                "command": "ALL",
                "roles": ["public"],
                "using": None,
                "check": "bucket_id IS NOT NULL",
            }],
        }
        sql = MODULE.build_storage_baseline_sql(snapshot)
        self.assertIn("'owner''s-files'", sql)
        self.assertIn('"owner ""read"""', sql)
        self.assertIn("TO PUBLIC", sql)
        self.assertIn("WITH CHECK (bucket_id IS NOT NULL)", sql)

    def test_rejects_duplicate_bucket_ids(self):
        snapshot = self.snapshot
        snapshot["buckets"].append(dict(snapshot["buckets"][0]))
        with self.assertRaisesRegex(RuntimeError, "Duplicate Storage bucket"):
            MODULE.build_storage_baseline_sql(snapshot)

    def test_rejects_duplicate_policy_identity(self):
        snapshot = self.snapshot
        snapshot["policies"].append(dict(snapshot["policies"][0]))
        with self.assertRaisesRegex(RuntimeError, "Duplicate Storage policy"):
            MODULE.build_storage_baseline_sql(snapshot)

    def test_rejects_unexpected_policy_table(self):
        snapshot = self.snapshot
        snapshot["policies"][0]["table"] = "users"
        with self.assertRaisesRegex(RuntimeError, "Unexpected table"):
            MODULE.build_storage_baseline_sql(snapshot)

    def test_rejects_invalid_policy_command_and_role(self):
        snapshot = self.snapshot
        snapshot["policies"][0]["command"] = "TRUNCATE"
        with self.assertRaisesRegex(RuntimeError, "Invalid Storage policy command"):
            MODULE.build_storage_baseline_sql(snapshot)
        snapshot["policies"][0]["command"] = "SELECT"
        snapshot["policies"][0]["roles"] = []
        with self.assertRaisesRegex(RuntimeError, "non-empty list"):
            MODULE.build_storage_baseline_sql(snapshot)


if __name__ == "__main__":
    unittest.main()
