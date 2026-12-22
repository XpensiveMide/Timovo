import importlib.util
import json
import os
import pathlib
import tempfile
import unittest
from types import SimpleNamespace
from unittest.mock import Mock

SPEC = importlib.util.spec_from_file_location(
    "prepare_auth_trigger_baseline", "scripts/prepare_auth_trigger_baseline.py"
)
module = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(module)


class AuthTriggerBaselineTests(unittest.TestCase):
    def setUp(self):
        self.rows = [
            {"trigger_name": "on_auth_user_created", "function_name": "handle_new_user", "function_schema": "public"},
            {
                "trigger_name": "timovo_create_communication_preferences",
                "function_name": "timovo_create_communication_preferences",
                "function_schema": "public",
            },
            {
                "trigger_name": "timovo_record_signup_consent",
                "function_name": "timovo_record_signup_consent",
                "function_schema": "public",
            },
        ]

    def test_builds_only_expected_idempotent_auth_triggers(self):
        sql = module.build_trigger_sql(self.rows)
        self.assertEqual(sql.count("CREATE TRIGGER"), 3)
        self.assertEqual(sql.count("DROP TRIGGER IF EXISTS"), 3)
        self.assertIn("ON auth.users", sql)
        self.assertIn('public."handle_new_user"()', sql)
        self.assertIn('public."timovo_record_signup_consent"()', sql)

    def test_rejects_missing_trigger(self):
        with self.assertRaisesRegex(RuntimeError, "missing"):
            module.build_trigger_sql(self.rows[:-1])

    def test_rejects_unexpected_custom_trigger(self):
        with self.assertRaisesRegex(RuntimeError, "unexpected"):
            module.build_trigger_sql(self.rows + [
                {"trigger_name": "unexpected_trigger", "function_name": "other", "function_schema": "extensions"}
            ])

    def test_rejects_expected_function_outside_public_schema(self):
        changed = [dict(row) for row in self.rows]
        changed[0]["function_schema"] = "extensions"
        with self.assertRaisesRegex(RuntimeError, "mismatched"):
            module.build_trigger_sql(changed)

    def test_rejects_wrong_function_mapping(self):
        changed = list(self.rows)
        changed[0] = {
            "trigger_name": "on_auth_user_created",
            "function_name": "unexpected_function",
            "function_schema": "public",
        }
        with self.assertRaisesRegex(RuntimeError, "mismatched"):
            module.build_trigger_sql(changed)

    def test_capture_writes_sql_without_logging_query_rows(self):
        with tempfile.TemporaryDirectory() as temp:
            target = pathlib.Path(temp) / "auth-triggers.sql"
            runner = Mock(return_value=SimpleNamespace(
                stdout=json.dumps(self.rows)
            ))
            old = os.environ.get("TIMOVO_SCHEMA_SOURCE_DB_URL")
            os.environ["TIMOVO_SCHEMA_SOURCE_DB_URL"] = (
                "postgresql://readonly:secret@db.example.test:5432/postgres?sslmode=require"
            )
            try:
                self.assertEqual(module.capture(target, runner=runner), 3)
            finally:
                if old is None:
                    os.environ.pop("TIMOVO_SCHEMA_SOURCE_DB_URL", None)
                else:
                    os.environ["TIMOVO_SCHEMA_SOURCE_DB_URL"] = old
            sql = target.read_text()
            self.assertIn("CREATE TRIGGER", sql)
            self.assertNotIn("secret", sql)
            args = runner.call_args
            self.assertNotIn("secret", " ".join(args.args[0]))

    def test_missing_database_url_fails_before_running_psql(self):
        old_source = os.environ.pop("TIMOVO_SCHEMA_SOURCE_DB_URL", None)
        old_backup = os.environ.pop("TIMOVO_BACKUP_DB_URL", None)
        runner = Mock()
        try:
            with self.assertRaisesRegex(RuntimeError, "Missing TIMOVO_SCHEMA_SOURCE_DB_URL"):
                module.capture("/tmp/should-not-be-created.sql", runner=runner)
            runner.assert_not_called()
        finally:
            if old_source is not None:
                os.environ["TIMOVO_SCHEMA_SOURCE_DB_URL"] = old_source
            if old_backup is not None:
                os.environ["TIMOVO_BACKUP_DB_URL"] = old_backup

    def test_rejects_non_postgres_source_before_running_psql(self):
        old = os.environ.get("TIMOVO_SCHEMA_SOURCE_DB_URL")
        os.environ["TIMOVO_SCHEMA_SOURCE_DB_URL"] = "https://not-a-database.example.test"
        runner = Mock()
        try:
            with self.assertRaisesRegex(RuntimeError, "must be a PostgreSQL URI"):
                module.capture("/tmp/should-not-be-created.sql", runner=runner)
            runner.assert_not_called()
        finally:
            if old is None:
                os.environ.pop("TIMOVO_SCHEMA_SOURCE_DB_URL", None)
            else:
                os.environ["TIMOVO_SCHEMA_SOURCE_DB_URL"] = old

    def test_rejects_malformed_query_output_without_writing_baseline(self):
        with tempfile.TemporaryDirectory() as temp:
            target = pathlib.Path(temp) / "auth-triggers.sql"
            runner = Mock(return_value=SimpleNamespace(stdout="{not-json"))
            old = os.environ.get("TIMOVO_SCHEMA_SOURCE_DB_URL")
            os.environ["TIMOVO_SCHEMA_SOURCE_DB_URL"] = (
                "postgresql://readonly:synthetic@db.example.test:5432/postgres"
            )
            try:
                with self.assertRaises(json.JSONDecodeError):
                    module.capture(target, runner=runner)
            finally:
                if old is None:
                    os.environ.pop("TIMOVO_SCHEMA_SOURCE_DB_URL", None)
                else:
                    os.environ["TIMOVO_SCHEMA_SOURCE_DB_URL"] = old
            self.assertFalse(target.exists())


if __name__ == "__main__":
    unittest.main()
