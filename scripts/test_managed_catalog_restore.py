#!/usr/bin/env python3
"""Prove custom Auth trigger and Storage policy catalog survive an isolated logical restore.

This test is for the disposable local Supabase stack only. It creates one synthetic
trigger and one synthetic policy, dumps the relevant schemas, restores to a fresh
local database, compares the exact catalog definitions, then removes its fixtures.
"""
import json
import os
import subprocess
import urllib.parse
import uuid


def run(args, timeout=300):
    return subprocess.run(args, check=True, capture_output=True, text=True, timeout=timeout)


def query(url, sql):
    return run(["psql", url, "-X", "-A", "-t", "-v", "ON_ERROR_STOP=1", "-c", sql], 90).stdout.strip()


def main():
    source = os.environ.get("LOCAL_DB_URL", "")
    parsed = urllib.parse.urlparse(source)
    if parsed.hostname not in ("127.0.0.1", "localhost", "::1"):
        raise SystemExit("FAIL: refusing to run unless LOCAL_DB_URL points to localhost")
    target = urllib.parse.urlunparse(parsed._replace(path="/timovo_catalog_restore_test"))
    tag = uuid.uuid4().hex[:12]
    trigger_name = "timovo_ci_restore_trigger_" + tag
    function_name = "timovo_ci_restore_fn_" + tag
    policy_name = "timovo_ci_restore_policy_" + tag
    function_sql_name = "public." + function_name

    catalog_sql = f"""
      SELECT json_build_object(
        'trigger', (
          SELECT pg_get_triggerdef(t.oid, true)
          FROM pg_trigger t
          WHERE t.tgrelid = 'auth.users'::regclass
            AND t.tgname = '{trigger_name}' AND NOT t.tgisinternal
        ),
        'function', (
          SELECT pg_get_functiondef(p.oid)
          FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
          WHERE n.nspname='public' AND p.proname='{function_name}'
        ),
        'policy', (
          SELECT json_build_object(
            'command', cmd, 'permissive', permissive, 'roles', roles,
            'using', qual, 'check', with_check
          )
          FROM pg_policies
          WHERE schemaname='storage' AND tablename='objects' AND policyname='{policy_name}'
        )
      )::text;
    """

    try:
        run(["psql", source, "-X", "-v", "ON_ERROR_STOP=1", "-c",
             f"DROP TRIGGER IF EXISTS {trigger_name} ON auth.users; "
             f"DROP POLICY IF EXISTS {policy_name} ON storage.objects; "
             f"CREATE OR REPLACE FUNCTION {function_sql_name}() RETURNS trigger "
             "LANGUAGE plpgsql AS $body$ BEGIN RETURN NEW; END $body$; "
             f"CREATE TRIGGER {trigger_name} AFTER INSERT ON auth.users "
             f"FOR EACH ROW EXECUTE FUNCTION {function_sql_name}(); "
             f"CREATE POLICY {policy_name} ON storage.objects FOR SELECT TO authenticated "
             "USING (bucket_id = 'timovo-ci-restore-probe');"], 90)
        source_catalog = json.loads(query(source, catalog_sql))
        if not all(source_catalog.values()):
            raise SystemExit("FAIL: synthetic trigger, function, or policy was not created")

        dump_path = "/tmp/timovo-managed-catalog-restore.dump"
        run(["pg_dump", "--format=custom", "--no-owner", "--no-privileges",
             "--schema=public", "--schema=auth", "--schema=storage",
             "--file", dump_path, source], 300)
        if not os.path.isfile(dump_path) or os.path.getsize(dump_path) == 0:
            raise SystemExit("FAIL: logical catalog archive is empty")

        run(["psql", source, "-X", "-v", "ON_ERROR_STOP=1", "-c",
             "DROP DATABASE IF EXISTS timovo_catalog_restore_test;"], 90)
        run(["psql", source, "-X", "-v", "ON_ERROR_STOP=1", "-c",
             "CREATE DATABASE timovo_catalog_restore_test TEMPLATE template0;"], 90)
        run(["psql", target, "-X", "-v", "ON_ERROR_STOP=1", "-c",
             "DROP SCHEMA IF EXISTS public CASCADE;"], 90)
        run(["pg_restore", "--exit-on-error", "--no-owner", "--no-privileges",
             "--dbname", target, dump_path], 300)

        restored_catalog = json.loads(query(target, catalog_sql))
        if restored_catalog != source_catalog:
            raise SystemExit("FAIL: custom Auth trigger/function or Storage policy differs after isolated restore")
        print("PASS: custom auth.users trigger attachment, trigger function definition, and storage.objects policy restored exactly into a separate local database")
    finally:
        run(["psql", source, "-X", "-v", "ON_ERROR_STOP=1", "-c",
             f"DROP TRIGGER IF EXISTS {trigger_name} ON auth.users; "
             f"DROP POLICY IF EXISTS {policy_name} ON storage.objects; "
             f"DROP FUNCTION IF EXISTS {function_sql_name}();"], 90)
        run(["psql", source, "-X", "-v", "ON_ERROR_STOP=1", "-c",
             "DROP DATABASE IF EXISTS timovo_catalog_restore_test;"], 90)
        try:
            os.remove("/tmp/timovo-managed-catalog-restore.dump")
        except FileNotFoundError:
            pass


if __name__ == "__main__":
    main()
