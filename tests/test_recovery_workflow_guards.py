import pathlib
import unittest


class RecoveryWorkflowGuardTests(unittest.TestCase):
    def test_hosted_schema_snapshot_is_manual_and_opt_in(self):
        workflow = pathlib.Path(
            ".github/workflows/full-schema-replay.yml"
        ).read_text(encoding="utf-8")

        self.assertIn("workflow_dispatch:", workflow)
        self.assertNotIn("\n  push:", workflow)
        self.assertNotIn("\n  pull_request:", workflow)
        self.assertIn("confirm_read_only_schema_snapshot:", workflow)
        self.assertIn("default: false", workflow)
        self.assertIn(
            "if: github.event_name == 'workflow_dispatch' && "
            "inputs.confirm_read_only_schema_snapshot == true",
            workflow,
        )

    def test_missing_schema_source_secret_fails_closed(self):
        workflow = pathlib.Path(
            ".github/workflows/full-schema-replay.yml"
        ).read_text(encoding="utf-8")

        secret_check = workflow.split(
            "- name: Check whether the read-only source secret is configured",
            1,
        )[1].split(
            "- name: Dump public and private schema only from live TIMOVO",
            1,
        )[0]

        self.assertIn(
            'if [ -n "$TIMOVO_SCHEMA_SOURCE_DB_URL" ]; then',
            secret_check,
        )
        self.assertIn(
            'echo "::error::Required schema validation source is not configured."',
            secret_check,
        )
        self.assertRegex(secret_check, r"else[\\s\\S]*?exit 1")
        self.assertNotIn("Schema replay safely skipped", secret_check)

    def test_encrypted_production_backup_remains_separately_gated(self):
        workflow = pathlib.Path(
            ".github/workflows/encrypted-production-backup.yml"
        ).read_text(encoding="utf-8")

        self.assertIn("confirm_live_backup:", workflow)
        self.assertIn("default: false", workflow)
        self.assertIn(
            "if: inputs.confirm_live_backup == true && "
            "vars.TIMOVO_BACKUP_PIPELINE_APPROVED == 'true'",
            workflow,
        )


if __name__ == "__main__":
    unittest.main()
