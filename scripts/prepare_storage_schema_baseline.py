#!/usr/bin/env python3
"""Build a temporary, data-free snapshot of TIMOVO's custom Storage metadata.

Reads only bucket configuration and RLS policy definitions. It never reads
storage.objects rows or file contents, and writes SQL only to the runner's
temporary directory.
"""
import json
import os
import subprocess
from pathlib import Path
from urllib.parse import urlparse, unquote, parse_qs

url = os.environ.get("TIMOVO_SCHEMA_SOURCE_DB_URL") or os.environ.get("TIMOVO_BACKUP_DB_URL")
if not url:
    raise SystemExit("Missing TIMOVO_SCHEMA_SOURCE_DB_URL GitHub Actions secret.")

query = r"""
select jsonb_build_object(
  'buckets', coalesce((
    select jsonb_agg(jsonb_build_object(
      'id', id,
      'name', name,
      'public', public,
      'file_size_limit', file_size_limit,
      'allowed_mime_types', allowed_mime_types,
      'versioning_status', versioning_status,
      'lifecycle_configuration', lifecycle_configuration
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

# Keep credentials out of argv so they cannot appear in exception traces.
parsed = urlparse(url)
if parsed.scheme not in ("postgres", "postgresql") or not parsed.hostname:
    raise SystemExit("TIMOVO_SCHEMA_SOURCE_DB_URL must be a PostgreSQL URI.")
connection_env = os.environ.copy()
connection_env.update({
    "PGHOST": parsed.hostname,
    "PGPORT": str(parsed.port or 5432),
    "PGUSER": unquote(parsed.username or "postgres"),
    "PGPASSWORD": unquote(parsed.password or ""),
    "PGDATABASE": unquote(parsed.path.lstrip("/")),
})
query_params = parse_qs(parsed.query)
connection_env["PGSSLMODE"] = query_params.get("sslmode", ["require"])[0]
result = subprocess.run(
    ["psql", "-X", "-A", "-t", "-v", "ON_ERROR_STOP=1", "-c", query],
    check=True, capture_output=True, text=True, env=connection_env,
)
snapshot = json.loads(result.stdout.strip())

def lit(value):
    if value is None:
        return "NULL"
    return "'" + str(value).replace("'", "''") + "'"

def ident(value):
    return '"' + str(value).replace('"', '""') + '"'

statements = [
    "-- TIMOVO Storage metadata only; no object rows or file contents.",
]
for bucket in snapshot["buckets"]:
    mime = bucket["allowed_mime_types"]
    mime_sql = (
        "NULL" if mime is None else
        "ARRAY[" + ", ".join(lit(v) for v in mime) + "]::text[]"
    )
    statements.append(
        "INSERT INTO storage.buckets "
        "(id, name, public, file_size_limit, allowed_mime_types, versioning_status, lifecycle_configuration) VALUES "
        f"({lit(bucket['id'])}, {lit(bucket['name'])}, "
        f"{'TRUE' if bucket['public'] else 'FALSE'}, "
        f"{'NULL' if bucket['file_size_limit'] is None else int(bucket['file_size_limit'])}, "
        f"{mime_sql}, {lit(bucket.get('versioning_status'))}, "
        f"{('NULL' if bucket.get('lifecycle_configuration') is None else lit(json.dumps(bucket['lifecycle_configuration'])))}::jsonb) ON CONFLICT (id) DO UPDATE SET "
        "name=EXCLUDED.name, public=EXCLUDED.public, "
        "file_size_limit=EXCLUDED.file_size_limit, "
        "allowed_mime_types=EXCLUDED.allowed_mime_types, "
        "versioning_status=EXCLUDED.versioning_status, "
        "lifecycle_configuration=EXCLUDED.lifecycle_configuration;"
    )

for policy in snapshot["policies"]:
    roles = policy["roles"] or ["public"]
    role_sql = ", ".join(
        "PUBLIC" if str(role).lower() == "public" else ident(role)
        for role in roles
    )
    statement = (
        f"CREATE POLICY {ident(policy['name'])} "
        f"ON {ident(policy['schema'])}.{ident(policy['table'])} "
        f"AS {policy['permissive']} FOR {policy['command']} TO {role_sql}"
    )
    if policy["using"] is not None:
        statement += f" USING ({policy['using']})"
    if policy["check"] is not None:
        statement += f" WITH CHECK ({policy['check']})"
    statements.append(statement + ";")

out = Path(os.environ.get("TIMOVO_STORAGE_BASELINE_OUTPUT", "/tmp/timovo-storage-baseline.sql"))
out.write_text("\n".join(statements) + "\n", encoding="utf-8")
print(
    "Captured Storage configuration only: "
    f"{len(snapshot['buckets'])} buckets and "
    f"{len(snapshot['policies'])} policies. "
    "No Storage objects or file contents were copied."
)
