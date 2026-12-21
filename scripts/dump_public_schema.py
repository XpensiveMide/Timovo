#!/usr/bin/env python3
"""Create a schema-only public/private dump using the runner's PostgreSQL client."""
import os
import re
import subprocess
from urllib.parse import quote, unquote, urlsplit, urlunsplit

source = os.environ.get("TIMOVO_SCHEMA_SOURCE_DB_URL")
if not source:
    raise SystemExit("Missing TIMOVO_SCHEMA_SOURCE_DB_URL.")

# Parse credentials separately from the host. Passwords may contain URL
# characters; they are decoded for PGPASSWORD and never placed in argv.
match = re.fullmatch(
    r"(postgres(?:ql)?)://([^:/@]+)(?::([^@]*))?@([^/?#]+)(/[^?#]*)?(?:\?[^#]*)?(?:#.*)?",
    source,
)
if not match:
    raise SystemExit(
        "TIMOVO_SCHEMA_SOURCE_DB_URL must be a PostgreSQL URI with "
        "username, password and host. Re-copy the Supabase Session Pooler URI."
    )

scheme, raw_username, raw_password, raw_hostport, path = match.groups()
hostport = re.sub(r"^\[([A-Za-z0-9.-]+)\](?=:)", r"\1", raw_hostport)
try:
    host_parts = urlsplit(f"{scheme}://{hostport}")
    host = host_parts.hostname
    port = host_parts.port
except ValueError:
    raise SystemExit(
        "The host or port in TIMOVO_SCHEMA_SOURCE_DB_URL is invalid. "
        "Check the Session Pooler host and port in Supabase."
    )

if not host or not port:
    raise SystemExit(
        "The Session Pooler URI must include a host and port. "
        "Re-copy the URI from Supabase Connect."
    )

username = unquote(raw_username)
password = unquote(raw_password or "")
safe_host = f"[{host}]" if ":" in host and not host.startswith("[") else host
safe_url = urlunsplit(
    (scheme, f"{quote(username, safe='')}@{safe_host}:{port}", path or "/postgres", "", "")
)

env = os.environ.copy()
env["PGPASSWORD"] = password
env["PGSSLMODE"] = "require"
env["PGCONNECT_TIMEOUT"] = "15"
out = "/tmp/timovo-public-private-schema.sql"
command = [
    "pg_dump",
    "--dbname", safe_url,
    "--schema-only",
    "--schema=public",
    "--schema=private",
    "--no-owner",
    "--lock-wait-timeout=30s",
    "--file", out,
]
# pg_dump's --schema-only mode is the authoritative exclusion of table rows.
# Do not scan for INSERT/COPY text: legitimate stored function bodies can
# contain those tokens even though no table data is present in a schema dump.
try:
    subprocess.run(command, check=True, env=env, timeout=180)
except subprocess.TimeoutExpired:
    raise SystemExit(
        "pg_dump exceeded the 180-second safety limit. Check the Session Pooler "
        "host/port and GitHub Actions secret; no database changes were made."
    )

if not os.path.isfile(out) or os.path.getsize(out) == 0:
    raise SystemExit("Schema dump was empty.")
with open(out, encoding="utf-8", errors="replace") as handle:
    sql = handle.read()
# The disposable Supabase stack creates public before baseline restore.
# Keep its existing schema and restore only the objects inside it.
sql, removed_public_schema = re.subn(r"(?m)^CREATE SCHEMA public;\r?\n", "", sql, count=1)
if removed_public_schema != 1:
    raise SystemExit("Expected exactly one CREATE SCHEMA public statement in pg_dump output.")
sql, removed_private_schema = re.subn(r"(?m)^CREATE SCHEMA private;\r?\n", "", sql, count=1)
if removed_private_schema != 1:
    raise SystemExit("Expected exactly one CREATE SCHEMA private statement in pg_dump output.")
# Default-privilege rules affect only future objects. They are role-owned and
# cannot be replayed by the local restore role; existing object ACLs remain intact.
sql, removed_default_privileges = re.subn(
    r"(?m)^ALTER DEFAULT PRIVILEGES\\b[^;]*;[ \\t]*\\r?\\n?",
    "",
    sql,
)
if re.search(r"(?im)^ALTER DEFAULT PRIVILEGES\\b", sql):
    raise SystemExit("Could not safely remove default-privilege statements from schema snapshot.")
with open(out, "w", encoding="utf-8") as handle:
    handle.write(sql)
if re.search(r"(?im)^\s*(CREATE|ALTER)\s+ROLE\b", sql):
    raise SystemExit("Unexpected role statement found in schema dump.")
print("Public/private schema-only dump created; pg_dump schema-only mode excludes table rows and custom roles.")
