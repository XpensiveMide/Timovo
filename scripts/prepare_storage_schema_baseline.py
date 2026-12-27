#!/usr/bin/env python3
"""Capture TIMOVO Storage bucket configuration and custom RLS policies.

This read-only capture emits replayable SQL for a disposable restore target.
It does not read storage.objects rows or object bytes.
"""
import json
import os
import subprocess
import sys
from pathlib import Path
from urllib.parse import parse_qs, unquote, urlparse

QUERY = r"""
select jsonb_build_object(
  'buckets', coalesce((
    select jsonb_agg(jsonb_build_object(
      'id', id,
      'name', name,
      'public', public,
      'file_size_limit', file_size_limit,
      'allowed_mime_types', allowed_mime_types
    ) order by id)
    from storage.buckets
  ), '[]'::jsonb),
  'policies', coalesce((
    select jsonb_agg(jsonb_build_object(
      'schema', schemaname,
      'table', tablename,
      'name', policyname,
      'permissive', permissive,
      'command', cmd,
      'roles', roles,
      'using', qual,
      'check', with_check
    ) order by schemaname, tablename, policyname)
    from pg_policies
    where schemaname = 'storage'
  ), '[]'::jsonb)
)::text;
"""


def sql_literal(value):
    if value is None:
        return "NULL"
    if not isinstance(value, str):
        raise RuntimeError("Expected a string SQL literal")
    return "'" + value.replace("'", "''") + "'"


def sql_identifier(value):
    if not isinstance(value, str) or not value or "\x00" in value:
        raise RuntimeError("Invalid SQL identifier in Storage snapshot")
    return '"' + value.replace('"', '""') + '"'


def build_storage_baseline_sql(snapshot):
    if not isinstance(snapshot, dict):
        raise RuntimeError("Storage snapshot must be an object")
    buckets = snapshot.get("buckets")
    policies = snapshot.get("policies")
    if not isinstance(buckets, list) or not isinstance(policies, list):
        raise RuntimeError("Storage snapshot is missing bucket or policy inventory")

    statements = [
        "-- TIMOVO Storage metadata only; no object rows or file contents.",
        "BEGIN;",
    ]
    seen_buckets = set()
    for bucket in buckets:
        if not isinstance(bucket, dict):
            raise RuntimeError("Invalid Storage bucket entry")
        bucket_id = bucket.get("id")
        name = bucket.get("name")
        if not isinstance(bucket_id, str) or not bucket_id or not isinstance(name, str):
            raise RuntimeError("Storage bucket ID and name are required")
        if bucket_id in seen_buckets:
            raise RuntimeError("Duplicate Storage bucket ID")
        seen_buckets.add(bucket_id)
        public = bucket.get("public")
        limit = bucket.get("file_size_limit")
        mime = bucket.get("allowed_mime_types")
        if not isinstance(public, bool):
            raise RuntimeError("Storage bucket public flag must be boolean")
        if limit is not None and (not isinstance(limit, int) or isinstance(limit, bool) or limit < 0):
            raise RuntimeError("Invalid Storage bucket file size limit")
        if mime is not None and (
            not isinstance(mime, list) or any(not isinstance(item, str) for item in mime)
        ):
            raise RuntimeError("Invalid Storage bucket MIME type list")
        mime_sql = "NULL" if mime is None else (
            "ARRAY[" + ", ".join(sql_literal(item) for item in mime) + "]::text[]"
        )
        statements.append(
            "INSERT INTO storage.buckets "
            "(id, name, public, file_size_limit, allowed_mime_types) VALUES "
            f"({sql_literal(bucket_id)}, {sql_literal(name)}, "
            f"{'TRUE' if public else 'FALSE'}, "
            f"{'NULL' if limit is None else str(limit)}, {mime_sql}) "
            "ON CONFLICT (id) DO UPDATE SET "
            "name=EXCLUDED.name, public=EXCLUDED.public, "
            "file_size_limit=EXCLUDED.file_size_limit, "
            "allowed_mime_types=EXCLUDED.allowed_mime_types;"
        )

    seen_policies = set()
    for policy in policies:
        if not isinstance(policy, dict):
            raise RuntimeError("Invalid Storage policy entry")
        schema = policy.get("schema")
        table = policy.get("table")
        name = policy.get("name")
        permissive = policy.get("permissive")
        command = policy.get("command")
        roles = policy.get("roles")
        if schema != "storage" or table not in ("objects", "buckets"):
            raise RuntimeError("Unexpected table in Storage policy inventory")
        schema_sql = sql_identifier(schema)
        table_sql = sql_identifier(table)
        name_sql = sql_identifier(name)
        key = (schema, table, name)
        if key in seen_policies:
            raise RuntimeError("Duplicate Storage policy identity")
        seen_policies.add(key)
        if permissive not in ("PERMISSIVE", "RESTRICTIVE"):
            raise RuntimeError("Invalid Storage policy mode")
        if command not in ("ALL", "SELECT", "INSERT", "UPDATE", "DELETE"):
            raise RuntimeError("Invalid Storage policy command")
        if not isinstance(roles, list) or not roles:
            raise RuntimeError("Storage policy roles must be a non-empty list")
        role_sql = ", ".join(
            "PUBLIC" if isinstance(role, str) and role.lower() == "public"
            else sql_identifier(role)
            for role in roles
        )
        statement = (
            f"DROP POLICY IF EXISTS {name_sql} ON {schema_sql}.{table_sql}; "
            f"CREATE POLICY {name_sql} ON {schema_sql}.{table_sql} "
            f"AS {permissive} FOR {command} TO {role_sql}"
        )
        using = policy.get("using")
        check = policy.get("check")
        if using is not None:
            if not isinstance(using, str):
                raise RuntimeError("Invalid Storage policy USING expression")
            statement += f" USING ({using})"
        if check is not None:
            if not isinstance(check, str):
                raise RuntimeError("Invalid Storage policy WITH CHECK expression")
            statement += f" WITH CHECK ({check})"
        statements.append(statement + ";")

    statements.append("COMMIT;")
    return "\n".join(statements) + "\n"


def connection_environment(url):
    parsed = urlparse(url)
    if parsed.scheme not in ("postgres", "postgresql") or not parsed.hostname:
        raise RuntimeError("TIMOVO_SCHEMA_SOURCE_DB_URL must be a PostgreSQL URI")
    env = os.environ.copy()
    env.update({
        "PGHOST": parsed.hostname,
        "PGPORT": str(parsed.port or 5432),
        "PGUSER": unquote(parsed.username or "postgres"),
        "PGPASSWORD": unquote(parsed.password or ""),
        "PGDATABASE": unquote(parsed.path.lstrip("/")),
        "PGSSLMODE": parse_qs(parsed.query).get("sslmode", ["require"])[0],
        "PGCONNECT_TIMEOUT": "15",
    })
    return env


def capture(output_path=None, runner=subprocess.run):
    url = os.environ.get("TIMOVO_SCHEMA_SOURCE_DB_URL") or os.environ.get("TIMOVO_BACKUP_DB_URL")
    if not url:
        raise RuntimeError("Missing TIMOVO_SCHEMA_SOURCE_DB_URL")
    if output_path is None:
        output_path = os.environ.get(
            "TIMOVO_STORAGE_BASELINE_OUTPUT", "/tmp/timovo-storage-baseline.sql"
        )
    result = runner(
        ["psql", "-X", "-A", "-t", "-v", "ON_ERROR_STOP=1", "-c", QUERY],
        check=True,
        capture_output=True,
        text=True,
        env=connection_environment(url),
        timeout=60,
    )
    snapshot = json.loads(result.stdout.strip())
    sql = build_storage_baseline_sql(snapshot)
    Path(output_path).write_text(sql, encoding="utf-8")
    return len(snapshot["buckets"]), len(snapshot["policies"])


if __name__ == "__main__":
    try:
        bucket_count, policy_count = capture()
        print(
            "Captured Storage configuration only: "
            f"{bucket_count} buckets and {policy_count} policies. "
            "No Storage objects or file contents were copied."
        )
    except Exception as exc:
        print("Storage baseline capture failed: " + type(exc).__name__, file=sys.stderr)
        raise SystemExit(1)
