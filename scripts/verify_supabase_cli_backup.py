#!/usr/bin/env python3
"""Structural checks for Supabase CLI roles/schema/data exports; not a restore proof."""
from pathlib import Path
import re
import sys

MAX_FILE_BYTES = 20 * 1024 * 1024 * 1024
PATTERNS = {
    "roles": re.compile(r"(?im)^\\s*(?:CREATE|ALTER)\\s+ROLE\\b"),
    "schema": re.compile(r"(?im)^\\s*CREATE\\s+(?:TABLE|FUNCTION|SCHEMA|VIEW|TYPE|SEQUENCE|INDEX|TRIGGER|POLICY)\\b"),
    "data": re.compile(r"(?im)^\\s*(?:COPY\\s+|INSERT\\s+INTO\\b|SELECT\\s+pg_catalog\\.setval\\s*\\()"),
}
CONNECTION_URI = re.compile(r"(?i)postgres(?:ql)?://[^\\s'\"]+")
SECRET_ASSIGNMENT = re.compile(r"(?i)\\b(?:service_role_key|supabase_service_role_key|paystack_secret_key|dropbox_access_token)\\s*[:=]")


class BackupVerificationError(RuntimeError):
    pass


def inspect_export(path: Path, kind: str) -> int:
    if kind not in PATTERNS:
        raise BackupVerificationError("Unknown SQL export kind")
    if path.is_symlink() or not path.is_file():
        raise BackupVerificationError(f"{kind} export is missing or not a regular file")
    size = path.stat().st_size
    if size <= 0 or size > MAX_FILE_BYTES:
        raise BackupVerificationError(f"{kind} export has an invalid size")
    try:
        content = path.read_text(encoding="utf-8")
    except (UnicodeDecodeError, OSError):
        raise BackupVerificationError(f"{kind} export is not readable UTF-8 SQL") from None
    if "\\x00" in content:
        raise BackupVerificationError(f"{kind} export contains binary data")
    if CONNECTION_URI.search(content) or SECRET_ASSIGNMENT.search(content):
        raise BackupVerificationError(f"{kind} export appears to contain credentials")
    if not PATTERNS[kind].search(content):
        raise BackupVerificationError(f"{kind} export lacks expected {kind} SQL statements")
    return size


def verify(roles: Path, schema: Path, data: Path) -> dict:
    return {
        "roles": inspect_export(roles, "roles"),
        "schema": inspect_export(schema, "schema"),
        "data": inspect_export(data, "data"),
    }


def main(argv=None) -> int:
    args = sys.argv[1:] if argv is None else argv
    if len(args) != 3:
        print("Usage: verify_supabase_cli_backup.py ROLES_SQL SCHEMA_SQL DATA_SQL", file=sys.stderr)
        return 2
    try:
        sizes = verify(*(Path(arg) for arg in args))
    except BackupVerificationError as exc:
        print(f"Backup export verification failed: {exc}", file=sys.stderr)
        return 1
    for name, size in sizes.items():
        print(f"PASS: {name} SQL export is structurally valid ({size} bytes)")
    print("NOTE: structural checks do not prove completeness or restore readiness.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
