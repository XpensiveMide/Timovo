import importlib.util
import unittest
from pathlib import Path

MODULE_PATH = Path(__file__).resolve().parents[1] / "scripts" / "prepare_auth_trigger_baseline.py"
SPEC = importlib.util.spec_from_file_location("auth_trigger_baseline", MODULE_PATH)
MODULE = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(MODULE)


class AuthTriggerBaselineTests(unittest.TestCase):
    def test_schema_replay_workflow_fails_closed_and_restores_auth_triggers(self):
        workflow_path = (
            Path(__file__).resolve().parents[1]
            / ".github" / "workflows" / "full-schema-replay.yml"
        )
        workflow = workflow_path.read_text(encoding="utf-8")
        self.assertIn("workflow_dispatch:", workflow)
        self.assertIn("confirm_read_only_schema_snapshot == true", workflow)
        self.assertIn('echo "::error::Required schema validation source is not configured."', workflow)
        self.assertIn("exit 1", workflow)
        self.assertIn("Capture custom Auth trigger attachments only", workflow)
        self.assertIn("python3 scripts/prepare_auth_trigger_baseline.py", workflow)
        self.assertIn("-f /tmp/timovo-auth-trigger-baseline.sql", workflow)
        self.assertIn("if: steps.source.outputs.available == 'true'", workflow)

    def test_builds_only_expected_trigger_attachments(self):
        rows = [
            {"trigger_name": name, "function_name": function, "function_schema": "public"}
            for name, function in MODULE.EXPECTED.items()
        ]
        sql = MODULE.build_trigger_sql(rows)
        self.assertIn('CREATE TRIGGER "on_auth_user_created"', sql)
        self.assertIn('EXECUTE FUNCTION public."handle_new_user"()', sql)
        self.assertEqual(sql.count("CREATE TRIGGER"), 3)
        self.assertNotIn("auth.users (", sql)

    def test_rejects_wrong_function_schema(self):
        rows = [
            {"trigger_name": name, "function_name": function, "function_schema": "other" if name == "on_auth_user_created" else "public"}
            for name, function in MODULE.EXPECTED.items()
        ]
        with self.assertRaisesRegex(RuntimeError, "mismatched"):
            MODULE.build_trigger_sql(rows)

    def test_rejects_missing_or_unexpected_trigger(self):
        rows = [
            {"trigger_name": name, "function_name": function, "function_schema": "public"}
            for name, function in MODULE.EXPECTED.items()
            if name != "on_auth_user_created"
        ]
        with self.assertRaisesRegex(RuntimeError, "Unexpected TIMOVO Auth trigger inventory"):
            MODULE.build_trigger_sql(rows)


if __name__ == "__main__":
    unittest.main()
