"""Keep the encrypted-backup runbook aligned with the actual fail-closed workflow."""
from pathlib import Path
import unittest


ROOT = Path(__file__).resolve().parents[1]


class BackupRunbookContractTests(unittest.TestCase):
    def setUp(self):
        self.workflow = (ROOT / ".github/workflows/encrypted-production-backup.yml").read_text()
        self.runbook = (ROOT / "docs/ENCRYPTED_BACKUP_RUNBOOK.md").read_text()

    def test_production_export_remains_double_gated(self):
        self.assertIn("inputs.confirm_live_backup == true", self.workflow)
        self.assertIn("vars.TIMOVO_BACKUP_PIPELINE_APPROVED == 'true'", self.workflow)
        self.assertIn("TIMOVO_BACKUP_PIPELINE_APPROVED", self.runbook)
        self.assertIn("Keep the repository variable unset", self.runbook)

    def test_runbook_describes_actual_cli_export(self):
        self.assertIn("supabase db dump", self.workflow)
        for artifact in ("roles.sql", "schema.sql", "data.sql",
                         "timovo-storage.tar.gz", "timovo-storage-policies.sql",
                         "timovo-auth-triggers.sql"):
            self.assertIn(artifact, self.workflow)
            self.assertIn(artifact, self.runbook)

    def test_runbook_does_not_claim_auth_account_data_is_exported(self):
        self.assertIn("does not currently export", self.runbook)
        self.assertIn("auth.users", self.runbook)
        self.assertIn("auth.identities", self.runbook)
        self.assertNotIn("The Auth archive contains data-only records", self.runbook)

    def test_supported_auth_route_is_separate_from_current_cli_dump(self):
        self.assertIn("full dashboard", self.runbook)
        self.assertIn("pg_dump", self.runbook)
        self.assertIn("psql", self.runbook)
        self.assertIn("separate, documented Auth-schema migration route", self.runbook)
        self.assertIn("forced reauthentication", self.runbook)

    def test_manual_workflow_branch_readiness_is_explicit(self):
        self.assertIn("now contains the helper scripts referenced by the manual workflow", self.runbook)
        self.assertIn("does not export Auth account data", self.runbook)
        self.assertIn("Do not enable or dispatch it", self.runbook)
        self.assertTrue((ROOT / "scripts/backup_supabase_storage.py").is_file())
        self.assertTrue((ROOT / "scripts/upload_encrypted_backup_to_dropbox.py").is_file())
        self.assertTrue((ROOT / "scripts/verify_supabase_cli_backup.py").is_file())

    def test_synthetic_auth_archive_roundtrip_is_documented_but_limited(self):
        helper = (ROOT / "scripts/test_local_auth_archive_restore.py").read_text()
        self.assertIn("pg_dump", helper)
        self.assertIn("AES256", helper)
        self.assertIn("session_replication_role = replica", helper)
        self.assertIn("verified TOTP factor", self.runbook)
        self.assertIn("same disposable local Auth schema/version", self.runbook)
        self.assertIn("does not export Auth account data", self.runbook)

    def test_large_dropbox_archives_use_upload_sessions(self):
        helper = (ROOT / "scripts/upload_encrypted_backup_to_dropbox.py").read_text()
        self.assertIn("upload_session/start", helper)
        self.assertIn("upload_session/append_v2", helper)
        self.assertIn("upload_session/finish", helper)

    def test_local_storage_restore_scope_is_documented(self):
        helper = (ROOT / "scripts/restore_supabase_storage.py").read_text()
        self.assertIn("TIMOVO_ALLOW_LOCAL_STORAGE_RESTORE", helper)
        self.assertIn("loopback target", helper)
        self.assertIn("localhost", self.runbook)
        self.assertIn("does not restore the database, Auth users", self.runbook)

    def test_restore_is_not_misrepresented_as_complete(self):
        self.assertIn("not a certified disaster-recovery system", self.runbook)
        self.assertIn("actual encrypted archive format", self.runbook)
        self.assertIn("Never test restoration over the live TIMOVO project", self.runbook)


if __name__ == "__main__":
    unittest.main()
