#!/usr/bin/env python3
"""Restore a synthetic Supabase CLI dump into a separate disposable PostgreSQL target.

This is deliberately limited to a synthetic fixture. It does not claim to restore
Supabase-managed Auth/Storage runtime behavior or hosted project configuration.
"""
import argparse
import os
import subprocess
from urllib.parse import urlparse


def validate_target_url(database_url):
    parsed = urlparse(database_url)
    if parsed.scheme not in ("postgres", "postgresql"):
        raise ValueError("target must be a PostgreSQL connection URL")
    if parsed.hostname not in ("127.0.0.1", "localhost", "::1"):
        raise ValueError("restore target must be loopback-only; refusing a remote database")
    if not parsed.path or parsed.path == "/":
        raise ValueError("target database name is required")
    return parsed


def run_psql(database_url, *args, input_text=None):
    command = [
        "psql", database_url, "--no-psqlrc", "--set", "ON_ERROR_STOP=1",
        "--quiet", *args,
    ]
    subprocess.run(
        command, input=input_text, text=True, check=True,
        stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=120,
    )


def scalar(database_url, sql):
    result = subprocess.run(
        ["psql", database_url, "--no-psqlrc", "--set", "ON_ERROR_STOP=1",
         "--tuples-only", "--no-align", "--quiet", "--command", sql],
        text=True, check=True, stdout=subprocess.PIPE,
        stderr=subprocess.PIPE, timeout=30,
    )
    return result.stdout.strip()


def restore_synthetic_bundle(database_url, roles_path, schema_path, data_path):
    validate_target_url(database_url)
    for path in (roles_path, schema_path, data_path):
        if not os.path.isfile(path) or os.path.getsize(path) == 0:
            raise ValueError("all three non-empty dump files are required")

    # Refuse a non-empty target. The CI target is a separate PostgreSQL service,
    # not the source service and not a hosted Supabase project.
    existing = scalar(
        database_url,
        "SELECT count(*) FROM information_schema.tables "
        "WHERE table_schema='public' AND table_type='BASE TABLE'",
    )
    if existing != "0":
        raise ValueError("target public schema is not empty; refusing to overwrite")

    # Supabase's CLI filters managed-schema DDL from the schema dump. Create only
    # the minimal synthetic fixture tables needed to replay the synthetic COPY
    # sections; these are not substitutes for Supabase's managed table schemas.
    fixture = """
    CREATE SCHEMA auth;
    CREATE SCHEMA storage;
    CREATE TABLE auth.users (id uuid PRIMARY KEY, email text);
    CREATE TABLE auth.identities (id uuid PRIMARY KEY, user_id uuid, provider text);
    CREATE TABLE auth.refresh_tokens (id bigint PRIMARY KEY, user_id uuid, token text);
    CREATE TABLE storage.buckets (id text PRIMARY KEY, name text);
    CREATE TABLE storage.objects (id uuid PRIMARY KEY, bucket_id text, name text);
    """
    run_psql(database_url, "--command", fixture)
    run_psql(database_url, "--file", roles_path)
    run_psql(database_url, "--file", schema_path)
    run_psql(database_url, "--file", data_path)

    checks = {
        "public synthetic marker": (
            "SELECT count(*) FROM public.synthetic_probe "
            "WHERE id=1 AND marker='synthetic-only'", "1"
        ),
        "synthetic Auth user": (
            "SELECT count(*) FROM auth.users "
            "WHERE id='00000000-0000-4000-8000-000000000001' "
            "AND email='synthetic@example.invalid'", "1"
        ),
        "synthetic Auth identity": (
            "SELECT count(*) FROM auth.identities "
            "WHERE id='00000000-0000-4000-8000-000000000002' "
            "AND provider='synthetic'", "1"
        ),
        "synthetic refresh-token row": (
            "SELECT count(*) FROM auth.refresh_tokens "
            "WHERE id=1 AND token='synthetic-token-never-valid'", "1"
        ),
        "synthetic private bucket metadata": (
            "SELECT count(*) FROM storage.buckets "
            "WHERE id='synthetic-private' AND name='synthetic-private'", "1"
        ),
        "synthetic Storage object metadata": (
            "SELECT count(*) FROM storage.objects "
            "WHERE id='00000000-0000-4000-8000-000000000003' "
            "AND bucket_id='synthetic-private' AND name='synthetic.txt'", "1"
        ),
    }
    for label, (query, expected) in checks.items():
        if scalar(database_url, query) != expected:
            raise RuntimeError(f"restore verification failed: {label}")
        print(f"PASS: {label} restored and matched")

    print("PASS: synthetic roles/schema/data bundle restored into a separate empty loopback PostgreSQL target")
    print("LIMITATION: this fixture does not validate managed Supabase Auth/Storage schema compatibility, sign-in, MFA, object bytes, RLS, or hosted project configuration.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--target-db-url", required=True)
    parser.add_argument("--roles", required=True)
    parser.add_argument("--schema", required=True)
    parser.add_argument("--data", required=True)
    args = parser.parse_args()
    restore_synthetic_bundle(args.target_db_url, args.roles, args.schema, args.data)


if __name__ == "__main__":
    main()
