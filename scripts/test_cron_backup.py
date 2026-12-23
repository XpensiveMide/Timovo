#!/usr/bin/env python3
"""Offline tests for pg_cron backup SQL generation."""
import importlib.util
import unittest
from pathlib import Path

SPEC = importlib.util.spec_from_file_location(
    "timovo_cron_backup",
    Path(__file__).with_name("prepare_cron_backup.py"),
)
CRON = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(CRON)


class CronBackupTests(unittest.TestCase):
    def test_preserves_job_metadata_and_inactive_state(self):
        rows = [{
            "jobname": "timovo's reminder",
            "schedule": "*/5 * * * *",
            "command": "select public.run_job('safe');",
            "database": "postgres",
            "username": "postgres",
            "active": False,
        }]
        sql = CRON.build_restore_sql(rows)
        self.assertIn("cron.schedule_in_database(", sql)
        self.assertIn("'timovo''s reminder'", sql)
        self.assertIn("'select public.run_job(''safe'');'", sql)
        self.assertIn("UPDATE cron.job SET active = false", sql)
        self.assertTrue(sql.startswith("-- TIMOVO pg_cron restore statements.\n"))
        self.assertTrue(sql.endswith("COMMIT;\n"))

    def test_restore_refuses_existing_job_names_and_duplicate_inventory(self):
        row = {
            "jobname": "timovo-reminder",
            "schedule": "* * * * *",
            "command": "select 1;",
            "database": "postgres",
            "username": "postgres",
            "active": True,
        }
        sql = CRON.build_restore_sql([row])
        self.assertIn("IF EXISTS (SELECT 1 FROM cron.job WHERE jobname = 'timovo-reminder')", sql)
        self.assertIn("RAISE EXCEPTION 'TIMOVO restore stopped: pg_cron job name already exists'", sql)
        with self.assertRaises(RuntimeError):
            CRON.build_restore_sql([row, row])

    def test_rejects_incomplete_job_metadata(self):
        with self.assertRaises(RuntimeError):
            CRON.build_restore_sql([{"jobname": "incomplete"}])

    def test_rejects_missing_active_flag(self):
        row = {
            "jobname": "job",
            "schedule": "* * * * *",
            "command": "select 1;",
            "database": "postgres",
            "username": "postgres",
        }
        with self.assertRaises(RuntimeError):
            CRON.build_restore_sql([row])


if __name__ == "__main__":
    unittest.main(verbosity=2)
