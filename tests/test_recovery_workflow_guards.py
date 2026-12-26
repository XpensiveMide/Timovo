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
