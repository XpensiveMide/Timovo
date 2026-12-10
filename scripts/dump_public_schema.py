#!/usr/bin/env python3
"""Create a schema-only public dump using the runner's PostgreSQL client."""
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
safe_host = f"[{host}]" if ":" in host and not host.startswith("[") else host
safe_url = urlunsplit(
    (scheme, f"{quote(username, safe='')}@{safe_host}:{port}", path or "/postgres", "", "")
)

env = os.environ.copy()
env["PGPASSWORD"] = password
env.setdefault("PGSSLMODE", "require")
out = "/tmp/timovo-public-schema.sql"
command = [
    "pg_dump",
    "--dbname", safe_url,
    "--schema-only",
    "--schema=public",
    "--no-owner",
    "--no-acl",
    "--file", out,
]
subprocess.run(command, check=True, env=env)

if not os.path.isfile(out) or os.path.getsize(out) == 0:
    raise SystemExit("Schema dump was empty.")
with open(out, encoding="utf-8", errors="replace") as handle:
    sql = handle.read()
if any(line.lstrip().upper().startswith(("COPY ", "INSERT INTO ")) for line in sql.splitlines()):
    raise SystemExit("Unexpected table data statement found in schema dump.")
if any(
    line.lstrip().upper().startswith(("CREATE ROLE", "ALTER ROLE"))
    or "PASSWORD " in line.upper()
    for line in sql.splitlines()
):
    raise SystemExit("Unexpected role/password statement found in schema dump.")
print("Public schema-only dump created and passed data/role exclusion checks.")
