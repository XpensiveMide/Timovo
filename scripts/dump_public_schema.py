#!/usr/bin/env python3
"""Create a schema-only public dump without exposing the DB password in argv."""
import os
import re
import subprocess
from urllib.parse import quote, unquote, urlsplit, urlunsplit

source = os.environ.get("TIMOVO_SCHEMA_SOURCE_DB_URL")
if not source:
    raise SystemExit("Missing TIMOVO_SCHEMA_SOURCE_DB_URL.")

# Parse credentials separately from the host. Passwords can contain characters
# (including brackets) that confuse URL parsers when left unescaped.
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
# Supabase connection strings may incorrectly bracket a DNS pooler host.
hostport = re.sub(
    r"^\[([A-Za-z0-9.-]+)\](?=:)",
    r"\1",
    raw_hostport,
)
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
safe_host = host
if ":" in safe_host and not safe_host.startswith("["):
    safe_host = f"[{safe_host}]"
safe_url = urlunsplit((scheme, f"{quote(username, safe='')}@{safe_host}:{port}", path or "/postgres", "", ""))

env = os.environ.copy()
env["PGPASSWORD"] = password
env.setdefault("PGSSLMODE", "require")
command = [
    "supabase", "db", "dump",
    "--db-url", safe_url,
    "--schema", "public",
    "--file", "/tmp/timovo-public-schema.sql",
]
subprocess.run(command, check=True, env=env)
out = "/tmp/timovo-public-schema.sql"
if not os.path.isfile(out) or os.path.getsize(out) == 0:
    raise SystemExit("Schema dump was empty.")
with open(out, encoding="utf-8", errors="replace") as handle:
    sql = handle.read()
if any(line.lstrip().upper().startswith(("COPY ", "INSERT INTO ")) for line in sql.splitlines()):
    raise SystemExit("Unexpected table data statement found in schema dump.")
if any(line.lstrip().upper().startswith(("CREATE ROLE", "ALTER ROLE")) or "PASSWORD " in line.upper() for line in sql.splitlines()):
    raise SystemExit("Unexpected role/password statement found in schema dump.")
print("Public schema-only dump created and passed data/role exclusion checks.")
