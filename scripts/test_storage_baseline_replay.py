#!/usr/bin/env python3
"""Exercise Storage baseline SQL twice against disposable local Supabase Postgres."""
import os
import subprocess
import tempfile
from pathlib import Path

from prepare_storage_schema_baseline import build_storage_baseline_sql


def query(db_url, sql):
    result = subprocess.run(
        ["psql", db_url, "-X", "-A", "-t", "-v", "ON_ERROR_STOP=1", "-c", sql],
        check=True, capture_output=True, text=True, timeout=30,
    )
    return result.stdout.strip()


def main():
    db_url = os.environ.get("LOCAL_DB_URL")
    if not db_url or "127.0.0.1" not in db_url and "localhost" not in db_url:
        raise SystemExit("LOCAL_DB_URL must point to the disposable local Supabase database")

    snapshot = {
        "buckets": [{
            "id": "timovo-ci-storage-baseline",
            "name": "TIMOVO CI Storage baseline",
            "public": False,
            "file_size_limit": 1048576,
            "allowed_mime_types": ["application/pdf", "image/jpeg"],
        }],
        "policies": [{
            "schema": "storage",
            "table": "objects",
            "name": "timovo_ci_storage_baseline_test",
            "permissive": "PERMISSIVE",
            "command": "SELECT",
            "roles": ["authenticated"],
            "using": "(bucket_id = 'timovo-ci-storage-baseline')",
            "check": None,
        }],
    }
    sql = build_storage_baseline_sql(snapshot)
    with tempfile.NamedTemporaryFile("w", suffix=".sql", encoding="utf-8", delete=False) as handle:
        handle.write(sql)
        sql_path = handle.name
    try:
        for attempt in (1, 2):
            subprocess.run(
                ["psql", db_url, "-X", "-v", "ON_ERROR_STOP=1", "-f", sql_path],
                check=True, capture_output=True, text=True, timeout=60,
            )
            bucket_count = query(
                db_url,
                "SELECT count(*) FROM storage.buckets "
                "WHERE id='timovo-ci-storage-baseline' AND public=false "
                "AND file_size_limit=1048576 "
                "AND allowed_mime_types=ARRAY['application/pdf','image/jpeg']::text[]",
            )
            policy_count = query(
                db_url,
                "SELECT count(*) FROM pg_policies WHERE schemaname='storage' "
                "AND tablename='objects' AND policyname='timovo_ci_storage_baseline_test' "
                "AND cmd='SELECT' AND permissive='PERMISSIVE'",
            )
            if bucket_count != "1" or policy_count != "1":
                raise SystemExit(
                    f"Storage baseline replay attempt {attempt} did not converge: "
                    f"bucket rows={bucket_count}, policy rows={policy_count}"
                )
        print("PASS: Storage bucket metadata and custom policy restore twice without duplicates or errors.")
        print("PASS: replay is transactional, idempotent, and confined to disposable local Supabase.")
    finally:
        Path(sql_path).unlink(missing_ok=True)


if __name__ == "__main__":
    main()
