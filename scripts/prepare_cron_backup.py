#!/usr/bin/env python3
"""Export pg_cron schedules as restore SQL; never prints job commands."""
import json
import os
import subprocess
import sys
from pathlib import Path
from urllib.parse import unquote, urlparse

QUERY = """
SELECT COALESCE(json_agg(json_build_object(
  'jobname', jobname, 'schedule', schedule, 'command', command,
  'database', database, 'username', username, 'active', active
) ORDER BY jobid), '[]'::json)::text
FROM cron.job;
"""


def literal(value):
    if not isinstance(value, str):
        raise RuntimeError("Unexpected non-text pg_cron field")
    return "'" + value.replace("'", "''") + "'"


def build_restore_sql(rows):
    if not isinstance(rows, list):
        raise RuntimeError("Invalid pg_cron inventory")
    statements = [
        "-- TIMOVO pg_cron restore statements.",
        "-- Run only after database functions and required extensions are restored.",
        "-- Refuses to overwrite any existing job with a matching name.",
        "BEGIN;",
    ]
    seen_names = set()
    for row in rows:
        required = ("jobname", "schedule", "command", "database", "username")
        if not isinstance(row, dict) or any(
            not isinstance(row.get(key), str) or not row[key] for key in required
        ):
            raise RuntimeError("Incomplete pg_cron job metadata")
        if row["jobname"] in seen_names:
            raise RuntimeError("Duplicate pg_cron job name in backup inventory")
        seen_names.add(row["jobname"])
        statements.append(
            "DO $timovo_restore$ BEGIN "
            "IF EXISTS (SELECT 1 FROM cron.job WHERE jobname = " + literal(row["jobname"]) + ") "
            "THEN RAISE EXCEPTION 'TIMOVO restore stopped: pg_cron job name already exists'; "
            "END IF; END $timovo_restore$;"
        )
        statements.append(
            "SELECT cron.schedule_in_database("
            + ", ".join(literal(row[key]) for key in required)
            + ");"
        )
        if row.get("active") is False:
            statements.append(
                "UPDATE cron.job SET active = false WHERE jobname = "
                + literal(row["jobname"]) + ";"
            )
        elif row.get("active") is not True:
            raise RuntimeError("Invalid pg_cron active flag")
    statements.append("COMMIT;")
    return "\n".join(statements) + "\n"


def main():
    if len(sys.argv) != 2:
        raise SystemExit("Usage: prepare_cron_backup.py OUTPUT.sql")
    url = os.environ.get("TIMOVO_BACKUP_DB_URL", "")
    parsed = urlparse(url)
    if parsed.scheme not in ("postgres", "postgresql") or not parsed.hostname:
        raise SystemExit("Missing valid TIMOVO_BACKUP_DB_URL.")
    env = os.environ.copy()
    env.update({
        "PGHOST": parsed.hostname,
        "PGPORT": str(parsed.port or 5432),
        "PGUSER": unquote(parsed.username or "postgres"),
        "PGPASSWORD": unquote(parsed.password or ""),
        "PGDATABASE": (parsed.path or "/postgres").lstrip("/") or "postgres",
        "PGSSLMODE": "require",
    })
    result = subprocess.run(
        ["psql", "-X", "-A", "-t", "-v", "ON_ERROR_STOP=1", "-c", QUERY],
        env=env, capture_output=True, text=True, check=False,
    )
    if result.returncode:
        raise RuntimeError("Could not read pg_cron inventory from database")
    rows = json.loads(result.stdout.strip())
    sql = build_restore_sql(rows)
    Path(sys.argv[1]).write_text(sql, encoding="utf-8")
    print(f"pg_cron restore manifest created; jobs={len(rows)}")


if __name__ == "__main__":
    try:
        main()
    except Exception as exc:
        print(f"pg_cron backup preparation failed: {exc}", file=sys.stderr)
        raise SystemExit(1)
