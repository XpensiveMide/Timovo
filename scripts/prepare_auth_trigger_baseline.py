#!/usr/bin/env python3
"""Capture only TIMOVO's three custom auth.users trigger attachments for isolated restore."""
import json
import os
import subprocess
from pathlib import Path
from urllib.parse import parse_qs, unquote, urlparse

EXPECTED = {
    "on_auth_user_created": "handle_new_user",
    "timovo_create_communication_preferences": "timovo_create_communication_preferences",
    "timovo_record_signup_consent": "timovo_record_signup_consent",
}
QUERY = r"""
SELECT COALESCE(
  jsonb_agg(
    jsonb_build_object(
      'trigger_name', t.tgname,
      'function_name', p.proname,
      'function_schema', pn.nspname
    ) ORDER BY t.tgname
  ),
  '[]'::jsonb
)::text
FROM pg_trigger t
JOIN pg_class c ON c.oid = t.tgrelid
JOIN pg_namespace n ON n.oid = c.relnamespace
JOIN pg_proc p ON p.oid = t.tgfoid
JOIN pg_namespace pn ON pn.oid = p.pronamespace
WHERE n.nspname = 'auth'
  AND c.relname = 'users'
  AND NOT t.tgisinternal;
"""


def build_trigger_sql(rows):
    actual = {row["trigger_name"]: row["function_name"] for row in rows}
    actual_schemas = {row["trigger_name"]: row["function_schema"] for row in rows}
    if actual != EXPECTED or any(
        actual_schemas.get(name) != "public" for name in EXPECTED if name in actual
    ):
        missing = sorted(set(EXPECTED) - set(actual))
        unexpected = sorted(set(actual) - set(EXPECTED))
        wrong = sorted(
            name for name in set(actual) & set(EXPECTED)
            if actual[name] != EXPECTED[name] or actual_schemas.get(name) != "public"
        )
        raise RuntimeError(
            "Unexpected TIMOVO Auth trigger inventory "
            f"(missing={missing}, unexpected={unexpected}, mismatched={wrong})"
        )

    statements = [
        "-- TIMOVO custom auth.users trigger attachments only.",
        "-- Trigger functions are restored from the public/private schema dump.",
        "BEGIN;",
    ]
    for trigger_name in sorted(EXPECTED):
        function_name = EXPECTED[trigger_name]
        statements.extend([
            f'DROP TRIGGER IF EXISTS "{trigger_name}" ON auth.users;',
            f'CREATE TRIGGER "{trigger_name}" AFTER INSERT ON auth.users '
            f'FOR EACH ROW EXECUTE FUNCTION public."{function_name}"();',
        ])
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
        output_path = os.environ.get("TIMOVO_AUTH_TRIGGER_BASELINE_OUTPUT", "/tmp/timovo-auth-trigger-baseline.sql")
    result = runner(
        ["psql", "-X", "-A", "-t", "-v", "ON_ERROR_STOP=1", "-c", QUERY],
        check=True,
        capture_output=True,
        text=True,
        env=connection_environment(url),
        timeout=60,
    )
    rows = json.loads(result.stdout.strip() or "[]")
    sql = build_trigger_sql(rows)
    Path(output_path).write_text(sql, encoding="utf-8")
    return len(rows)


if __name__ == "__main__":
    try:
        count = capture()
        print(f"Captured {count} TIMOVO custom Auth trigger attachments; no Auth user records were read.")
    except Exception as exc:
        print("Auth trigger baseline capture failed: " + type(exc).__name__, file=__import__("sys").stderr)
        raise SystemExit(1)
