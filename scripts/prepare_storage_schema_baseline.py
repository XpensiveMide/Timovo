#!/usr/bin/env python3
"""Build a data-free snapshot of TIMOVO's custom Storage metadata.

Reads bucket configuration and RLS policy definitions only. It never reads
storage.objects rows or file contents.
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
      'id', id, 'name', name, 'public', public,
      'file_size_limit', file_size_limit,
      'allowed_mime_types', allowed_mime_types
    ) order by id) from storage.buckets
  ), '[]'::jsonb),
  'policies', coalesce((
    select jsonb_agg(jsonb_build_object(
      'schema', schemaname, 'table', tablename, 'name', policyname,
      'permissive', permissive, 'command', cmd, 'roles', roles,
      'using', qual, 'check', with_check
    ) order by schemaname, tablename, policyname)
    from pg_policies where schemaname = 'storage'
  ), '[]'::jsonb)
)::text;
"""


def lit(value):
    if value is None:
        return "NULL"
    if not isinstance(value, str):
        raise RuntimeError("Expected a text value for SQL literal")
    return "'" + value.replace("'", "''") + "'"


def ident(value):
    if not isinstance(value, str) or not value:
        raise RuntimeError("Expected a non-empty SQL identifier")
    return '"' + value.replace('"', '""') + '"'


def build_restore_sql(snapshot):
    if not isinstance(snapshot, dict):
        raise RuntimeError("Invalid Storage metadata snapshot")
    buckets = snapshot.get("buckets")
    policies = snapshot.get("policies")
    if not isinstance(buckets, list) or not isinstance(policies, list):
        raise RuntimeError("Storage snapshot must contain bucket and policy arrays")
    statements = [
        "-- TIMOVO Storage metadata only; no object rows or file contents.",
        "BEGIN;",
    ]
    for bucket in buckets:
        if not isinstance(bucket, dict):
            raise RuntimeError("Invalid Storage bucket metadata")
        for key in ("id", "name"):
            if not isinstance(bucket.get(key), str) or not bucket[key]:
                raise RuntimeError("Incomplete Storage bucket metadata")
        if not isinstance(bucket.get("public"), bool):
            raise RuntimeError("Invalid Storage bucket visibility")
        limit = bucket.get("file_size_limit")
        if limit is not None and (not isinstance(limit, int) or limit < 0):
            raise RuntimeError("Invalid Storage bucket file-size limit")
        mime = bucket.get("allowed_mime_types")
        if mime is not None and (
            not isinstance(mime, list) or any(not isinstance(v, str) for v in mime)
        ):
            raise RuntimeError("Invalid Storage bucket MIME allow-list")
        mime_sql = (
            "NULL" if mime is None else
            "ARRAY[" + ", ".join(lit(v) for v in mime) + "]::text[]"
        )
        statements.append(
            "INSERT INTO storage.buckets "
            "(id, name, public, file_size_limit, allowed_mime_types) VALUES "
            f"({lit(bucket['id'])}, {lit(bucket['name'])}, "
            f"{'TRUE' if bucket['public'] else 'FALSE'}, "
            f"{'NULL' if limit is None else limit}, {mime_sql}) "
            "ON CONFLICT (id) DO UPDATE SET name=EXCLUDED.name, "
            "public=EXCLUDED.public, file_size_limit=EXCLUDED.file_size_limit, "
            "allowed_mime_types=EXCLUDED.allowed_mime_types;"
        )

    for policy in policies:
        if not isinstance(policy, dict):
            raise RuntimeError("Invalid Storage policy metadata")
        schema, table, name = (
            policy.get("schema"), policy.get("table"), policy.get("name")
        )
        ident(schema); ident(table); ident(name)
        permissive = policy.get("permissive")
        command = policy.get("command")
        if permissive not in ("PERMISSIVE", "RESTRICTIVE"):
            raise RuntimeError("Invalid Storage policy permissive mode")
        if command not in ("ALL", "SELECT", "INSERT", "UPDATE", "DELETE"):
            raise RuntimeError("Invalid Storage policy command")
        roles = policy.get("roles")
        if not isinstance(roles, list) or any(
            not isinstance(role, str) or not role for role in roles
        ):
            raise RuntimeError("Invalid Storage policy role list")
        role_sql = ", ".join(
            "PUBLIC" if role.lower() == "public" else ident(role)
            for role in (roles or ["public"])
        )
        using = policy.get("using")
        check = policy.get("check")
        if using is not None and not isinstance(using, str):
            raise RuntimeError("Invalid Storage policy USING expression")
        if check is not None and not isinstance(check, str):
            raise RuntimeError("Invalid Storage policy WITH CHECK expression")
        statement = (
            f"CREATE POLICY {ident(name)} ON {ident(schema)}.{ident(table)} "
            f"AS {permissive} FOR {command} TO {role_sql}"
        )
        if using is not None:
            statement += f" USING ({using})"
        if check is not None:
            statement += f" WITH CHECK ({check})"
        statements.append(
            f"DROP POLICY IF EXISTS {ident(name)} ON {ident(schema)}.{ident(table)};"
        )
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
        "PGDATABASE": unquote(parsed.path.lstrip("/")) or "postgres",
        "PGCONNECT_TIMEOUT": "15",
        "PGSSLMODE": parse_qs(parsed.query).get("sslmode", ["require"])[0],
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
        check=True, capture_output=True, text=True,
        env=connection_environment(url), timeout=60,
    )
    sql = build_restore_sql(json.loads(result.stdout.strip() or "{}"))
    Path(output_path).write_text(sql, encoding="utf-8")
    return sql.count("INSERT INTO storage.buckets"), sql.count("CREATE POLICY ")


if __name__ == "__main__":
    try:
        buckets, policies = capture()
        print(
            f"Captured Storage configuration only: {buckets} buckets and {policies} policies. "
            "No Storage objects or file contents were copied."
        )
    except Exception as exc:
        print("Storage baseline capture failed: " + type(exc).__name__, file=sys.stderr)
        raise SystemExit(1)
