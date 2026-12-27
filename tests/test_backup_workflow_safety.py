"""Guardrails for the live backup workflow: it must remain opt-in and manual-only."""
import pathlib
import re
import unittest


WORKFLOW = pathlib.Path(".github/workflows/encrypted-production-backup.yml")


class BackupWorkflowSafetyTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.text = WORKFLOW.read_text(encoding="utf-8")

    def test_workflow_is_manual_only(self):
        self.assertRegex(self.text, r"(?m)^  workflow_dispatch:\s*$")
        for event in ("push", "pull_request", "schedule", "workflow_run"):
            with self.subTest(event=event):
                self.assertNotRegex(
                    self.text,
                    rf"(?m)^  {re.escape(event)}:\s*$",
                    msg=f"Live backup must not be triggered by {event}.",
                )

    def test_manual_confirmation_is_required_and_defaults_false(self):
        self.assertRegex(
            self.text,
            r"(?ms)^    inputs:\s*.*?^      confirm_live_backup:\s*"
            r".*?^        required: true\s*$"
            r".*?^        type: boolean\s*$"
            r".*?^        default: false\s*$",
        )

    def test_live_backup_requires_both_confirmation_and_approval_variable(self):
        self.assertRegex(
            self.text,
            r"(?m)^    if: inputs\.confirm_live_backup == true "
            r"&& vars\.TIMOVO_BACKUP_PIPELINE_APPROVED == 'true'\s*$",
        )

    def test_live_backup_job_does_not_run_unconditionally(self):
        match = re.search(r"(?ms)^  backup:\s*(.*?)(?=^\S|\Z)", self.text)
        self.assertIsNotNone(match, "Expected a backup job definition.")
        self.assertRegex(match.group(1), r"(?m)^    if:")
        self.assertNotRegex(match.group(1), r"(?m)^    if: true\s*$")


if __name__ == "__main__":
    unittest.main()
