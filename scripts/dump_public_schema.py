#!/usr/bin/env python3
"""Create a schema-only public dump without exposing the DB password in argv."""
import os
import re
import subprocess
from urllib.parse import quote, urlparse, urlunparse

source = os.environ.get("TIMOVO_SCHEMA_SOURCE_DB_URL")
if not source:
    raise SystemExit("Missing TIMOVO_SCHEMA_SOURCE_DB_URL.")

# Some copied connection strings wrap a DNS pooler hostname in square
# brackets, although brackets are reserved for IPv6 literals in URI syntax.
# Remove brackets only around ordinary DNS names; preserve valid IPv6 hosts.
source = re.sub(
    r"@\\[([A-Za-z0-9.-]+)\\](?=:\\d|/|$)",
    r"@\\1",
    source,
)
try:
    parsed = urlparse(source)
    host = parsed.hostname
    port = parsed.port
except ValueError as exc:
    raise SystemExit(
        "TIMOVO_SCHEMA_SOURCE_DB_URL is not a valid PostgreSQL URI. "
        "Check the Session Pooler URI format in Supabase."
    ) from exc

if parsed.scheme not in ("postgres", "postgresql") or not host:
    raise SystemExit("TIMOVO_SCHEMA_SOURCE_DB_URL must be a PostgreSQL URI.")

username = quote(parsed.username or "postgres", safe="")
if ":" in host and not host.startswith("["):
    host = f"[{host}]"
netloc = f"{username}@{host}"
if port:
    netloc += f":{port}"
safe_url = urlunparse((parsed.scheme, netloc, parsed.path, parsed.params, parsed.query, ""))

env = os.environ.copy()
env["PGPASSWORD"] = parsed.password or ""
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
