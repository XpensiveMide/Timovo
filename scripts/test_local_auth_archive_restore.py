#!/usr/bin/env python3
"""Synthetic Auth archive round-trip against the disposable local Supabase stack.

Exports every auth-schema table's data except managed migration history and
append-only audit logs, encrypts the SQL with a throwaway GPG passphrase,
deletes the synthetic account through GoTrue, restores through psql, then
proves password sign-in, identity continuity and TOTP MFA still work.

Both database and API endpoints are required to be loopback-only. This script
cannot export from or restore into a hosted Supabase project.
"""
import base64
import hashlib
import hmac
import json
import os
import re
import secrets
import shutil
import subprocess
import tempfile
import time
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path
from urllib.parse import urlsplit, urlunsplit


EXCLUDED_TABLES = {"audit_log_entries", "schema_migrations"}
LOOPBACK_HOSTS = {"127.0.0.1", "localhost", "::1"}


def fail(message):
    raise RuntimeError(message)


def local_db_connection(db_url):
    parsed = urlsplit(db_url)
    if parsed.scheme not in ("postgres", "postgresql"):
        fail("Local Auth archive test requires a PostgreSQL URL")
    if (parsed.hostname or "").lower() not in LOOPBACK_HOSTS or not parsed.port:
        fail("Auth archive test is restricted to an explicit loopback database URL")
    if not parsed.username or parsed.password is None or not parsed.path.strip("/"):
        fail("Local database URL is incomplete")
    host = parsed.hostname
    if ":" in host:
        host = "[" + host + "]"
    safe_netloc = urllib.parse.quote(urllib.parse.unquote(parsed.username), safe="") + "@" + host + ":" + str(parsed.port)
    safe_url = urlunsplit((parsed.scheme, safe_netloc, parsed.path, parsed.query, parsed.fragment))
    return safe_url, {
        "host": parsed.hostname,
        "port": str(parsed.port),
        "database": parsed.path.lstrip("/"),
        "username": urllib.parse.unquote(parsed.username),
        "password": urllib.parse.unquote(parsed.password),
    }


def pgpass_escape(value):
    return str(value).replace("\\", "\\\\").replace(":", "\\:")


def make_pgpass(directory, credentials):
    path = Path(directory) / "pgpass"
    line = ":".join(pgpass_escape(credentials[k]) for k in ("host", "port", "database", "username", "password"))
    path.write_text(line + "\n", encoding="utf-8")
    path.chmod(0o600)
    return path


def run_private(command, env, timeout=120):
    result = subprocess.run(command, env=env, capture_output=True, text=True, timeout=timeout)
    if result.returncode:
        fail("Local Auth archive command failed (" + Path(command[0]).name + ", exit " + str(result.returncode) + ")")
    return result.stdout.strip()


def sql_scalar(psql, env, dsn, query):
    return run_private(
        [psql, "-X", "-A", "-t", "-v", "ON_ERROR_STOP=1", "--dbname", dsn, "-c", query],
        env, timeout=30
    )


def auth_table_counts(psql, env, dsn):
    names = sql_scalar(
        psql, env, dsn,
        "SELECT tablename FROM pg_tables WHERE schemaname='auth' ORDER BY tablename"
    ).splitlines()
    counts = {}
    for name in names:
        if name in EXCLUDED_TABLES:
            continue
        quoted = '"' + name.replace('"', '""') + '"'
        value = sql_scalar(psql, env, dsn, "SELECT count(*) FROM auth." + quoted)
        counts[name] = int(value)
    return counts


def require_empty_auth_data(psql, env, dsn):
    counts = auth_table_counts(psql, env, dsn)
    occupied = {name: count for name, count in counts.items() if count}
    if occupied:
        fail("Disposable Auth target is not empty before the synthetic restore drill")


def local_api_credentials():
    status = run_private(["supabase", "status", "-o", "env"], os.environ.copy(), timeout=45)
    values = {}
    for line in status.splitlines():
        match = re.match(r'^\s*(API_URL|ANON_KEY|SERVICE_ROLE_KEY)\s*=\s*["\']?(.*?)["\']?\s*$', line)
        if match:
            values[match.group(1)] = match.group(2)
    api, anon, service = (values.get(k) for k in ("API_URL", "ANON_KEY", "SERVICE_ROLE_KEY"))
    if not all((api, anon, service)):
        fail("Local Supabase status did not return API URL and local keys")
    parsed = urlsplit(api)
    if parsed.scheme != "http" or (parsed.hostname or "").lower() not in LOOPBACK_HOSTS:
        fail("Auth archive test is restricted to a loopback Supabase API")
    return api.rstrip("/"), anon, service


def api_request(method, url, anon, service=None, token=None, body=None, expected=(200,)):
    headers = {"apikey": anon}
    if service:
        headers["Authorization"] = "Bearer " + service
    elif token:
        headers["Authorization"] = "Bearer " + token
    data = None
    if body is not None:
        data = json.dumps(body).encode("utf-8")
        headers["Content-Type"] = "application/json"
    req = urllib.request.Request(url, data=data, headers=headers, method=method)
    try:
        with urllib.request.urlopen(req, timeout=30) as response:
            status, raw = response.status, response.read()
    except urllib.error.HTTPError as exc:
        status, raw = exc.code, exc.read()
    if status not in expected:
        fail("Local GoTrue request failed at " + urllib.parse.urlparse(url).path + " (HTTP " + str(status) + ")")
    try:
        return json.loads(raw.decode("utf-8")) if raw else {}
    except Exception:
        return {}


def totp(secret):
    key = base64.b32decode(secret.upper() + "=" * ((8 - len(secret) % 8) % 8))
    counter = int(time.time()) // 30
    digest = hmac.new(key, counter.to_bytes(8, "big"), hashlib.sha1).digest()
    offset = digest[-1] & 0x0F
    number = (int.from_bytes(digest[offset:offset + 4], "big") & 0x7fffffff) % 1_000_000
    return f"{number:06d}"


def sign_in(api, anon, email, password):
    result = api_request(
        "POST", api + "/auth/v1/token?grant_type=password", anon,
        body={"email": email, "password": password}, expected=(200,)
    )
    if not result.get("access_token") or not result.get("user", {}).get("id"):
        fail("Restored synthetic account did not complete password sign-in")
    return result


def main():
    db_url = os.environ.get("LOCAL_DB_URL", "")
    if not db_url:
        fail("LOCAL_DB_URL is required")
    dsn, credentials = local_db_connection(db_url)
    api, anon, service = local_api_credentials()
    psql = shutil.which("psql")
    pg_dump = shutil.which("pg_dump")
    gpg = shutil.which("gpg")
    if not all((psql, pg_dump, gpg)):
        fail("psql, pg_dump and gpg must be installed on the runner")

    with tempfile.TemporaryDirectory(prefix="timovo-auth-restore-") as temp:
        passfile = make_pgpass(temp, credentials)
        env = os.environ.copy()
        env["PGPASSFILE"] = str(passfile)
        env["PGCONNECT_TIMEOUT"] = "10"
        require_empty_auth_data(psql, env, dsn)
        schema_versions = sql_scalar(
            psql, env, dsn,
            "SELECT COALESCE(string_agg(version, ',' ORDER BY version), '') FROM auth.schema_migrations"
        )

        run_tag = secrets.token_hex(6)
        email = "auth-archive-" + run_tag + "@timovo.invalid"
        password = "T!movo-Archive-" + secrets.token_urlsafe(24) + "aA9"
        created = api_request(
            "POST", api + "/auth/v1/admin/users", anon, service=service,
            body={"email": email, "password": password, "email_confirm": True,
                  "user_metadata": {"full_name": "TIMOVO Synthetic Auth Archive"}},
            expected=(200, 201)
        )
        user = created.get("user") or created
        user_id = user.get("id")
        if not user_id:
            fail("GoTrue did not create the synthetic Auth archive account")

        try:
            first_session = sign_in(api, anon, email, password)
            if first_session["user"]["id"] != user_id:
                fail("Initial sign-in returned a different synthetic user ID")

            enrolled = api_request(
                "POST", api + "/auth/v1/factors", anon, token=first_session["access_token"],
                body={"factor_type": "totp", "friendly_name": "TIMOVO archive drill", "issuer": "TIMOVO CI"},
                expected=(200, 201)
            )
            factor_id = enrolled.get("id")
            secret = (enrolled.get("totp") or {}).get("secret")
            if not factor_id or not secret:
                fail("GoTrue did not return a synthetic TOTP factor and secret")
            challenge = api_request(
                "POST", api + "/auth/v1/factors/" + factor_id + "/challenge",
                anon, token=first_session["access_token"], body={}, expected=(200, 201)
            )
            challenge_id = challenge.get("id")
            if not challenge_id:
                fail("GoTrue did not create the synthetic TOTP enrollment challenge")
            verified = api_request(
                "POST", api + "/auth/v1/factors/" + factor_id + "/verify",
                anon, token=first_session["access_token"],
                body={"challenge_id": challenge_id, "code": totp(secret)},
                expected=(200,)
            )
            if not verified.get("access_token"):
                fail("Synthetic TOTP enrollment did not reach a verified session")

            before_counts = auth_table_counts(psql, env, dsn)
            if before_counts.get("users") != 1 or before_counts.get("identities") != 1 or before_counts.get("mfa_factors") != 1:
                fail("Synthetic Auth account, identity or verified MFA factor was not present before export")

            plain = Path(temp) / "auth-data.sql"
            encrypted = Path(temp) / "auth-data.sql.gpg"
            decrypted = Path(temp) / "auth-data-restored.sql"
            passphrase_file = Path(temp) / "gpg-passphrase"
            passphrase = secrets.token_urlsafe(48)
            passphrase_file.write_text(passphrase, encoding="utf-8")
            passphrase_file.chmod(0o600)

            run_private([
                pg_dump, "--data-only", "--schema=auth",
                "--exclude-table-data=auth.schema_migrations",
                "--exclude-table-data=auth.audit_log_entries",
                "--no-owner", "--no-privileges", "--no-acl",
                "--file", str(plain), "--dbname", dsn
            ], env, timeout=120)
            if not plain.is_file() or plain.stat().st_size == 0:
                fail("Auth schema data export was empty")

            run_private([
                gpg, "--batch", "--yes", "--pinentry-mode", "loopback",
                "--passphrase-file", str(passphrase_file), "--symmetric",
                "--cipher-algo", "AES256", "--output", str(encrypted), str(plain)
            ], env, timeout=60)
            run_private([
                gpg, "--batch", "--quiet", "--pinentry-mode", "loopback",
                "--passphrase-file", str(passphrase_file), "--output", str(decrypted),
                "--decrypt", str(encrypted)
            ], env, timeout=60)
            if plain.read_bytes() != decrypted.read_bytes():
                fail("Encrypted synthetic Auth archive did not decrypt byte-for-byte")

            api_request(
                "DELETE", api + "/auth/v1/admin/users/" + user_id,
                anon, service=service, expected=(200, 204)
            )
            require_empty_auth_data(psql, env, dsn)
            current_versions = sql_scalar(
                psql, env, dsn,
                "SELECT COALESCE(string_agg(version, ',' ORDER BY version), '') FROM auth.schema_migrations"
            )
            if current_versions != schema_versions:
                fail("Auth schema migration versions changed during the synthetic archive drill")

            run_private([
                psql, "-X", "--single-transaction", "--set", "ON_ERROR_STOP=1",
                "--command", "SET session_replication_role = replica",
                "--file", str(decrypted), "--dbname", dsn
            ], env, timeout=120)

            after_counts = auth_table_counts(psql, env, dsn)
            if after_counts != before_counts:
                fail("Restored Auth table row counts do not match the synthetic pre-export snapshot")
            restored_session = sign_in(api, anon, email, password)
            if restored_session["user"]["id"] != user_id:
                fail("Restored password sign-in did not preserve the original Auth user ID")
            if sql_scalar(psql, env, dsn, "SELECT count(*) FROM auth.identities WHERE user_id='" + user_id + "'") != "1":
                fail("Restored Auth identity row is missing")
            if sql_scalar(psql, env, dsn, "SELECT count(*) FROM auth.mfa_factors WHERE user_id='" + user_id + "' AND status='verified'") != "1":
                fail("Restored verified TOTP factor row is missing")

            challenge = api_request(
                "POST", api + "/auth/v1/factors/" + factor_id + "/challenge",
                anon, token=restored_session["access_token"], body={}, expected=(200, 201)
            )
            restored_challenge_id = challenge.get("id")
            if not restored_challenge_id:
                fail("Restored TOTP factor could not create a challenge")
            mfa_session = api_request(
                "POST", api + "/auth/v1/factors/" + factor_id + "/verify",
                anon, token=restored_session["access_token"],
                body={"challenge_id": restored_challenge_id, "code": totp(secret)},
                expected=(200,)
            )
            claims = mfa_session.get("access_token", "").split(".")
            if len(claims) != 3:
                fail("Restored TOTP verification did not return a JWT")
            payload = json.loads(base64.urlsafe_b64decode(claims[1] + "=" * (-len(claims[1]) % 4)))
            if payload.get("aal") != "aal2":
                fail("Restored TOTP verification did not issue an AAL2 session")
            print("PASS: synthetic Auth users, password hashes, identities, sessions and verified TOTP factor restored from AES-256 encrypted SQL; password sign-in, same user ID and AAL2 MFA verified")

        finally:
            try:
                api_request(
                    "DELETE", api + "/auth/v1/admin/users/" + user_id,
                    anon, service=service, expected=(200, 204, 404)
                )
            except Exception:
                pass


if __name__ == "__main__":
    try:
        main()
    except Exception as exc:
        # Never print SQL, credentials, user records, passwords, or token payloads.
        print("Local Auth archive restore drill failed: " + str(exc), file=os.sys.stderr)
        raise SystemExit(1)
