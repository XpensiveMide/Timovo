#!/usr/bin/env python3
"""Offline tests for the Storage metadata restore SQL builder."""
import importlib.util
from pathlib import Path

spec = importlib.util.spec_from_file_location(
    "storage_baseline", Path(__file__).with_name("prepare_storage_schema_baseline.py")
)
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)

def run():
    snapshot = {
        "buckets": [{
            "id": "profile-photos", "name": "profile-photos", "public": True,
            "file_size_limit": 5242880, "allowed_mime_types": ["image/png", "image/jp'g"],
        }],
        "policies": [{
            "schema": "storage", "table": "objects", "name": 'owner"policy',
            "permissive": "PERMISSIVE", "command": "SELECT",
            "roles": ["authenticated"], "using": "(bucket_id = 'profile-photos')",
            "check": None,
        }],
    }
    sql = module.build_restore_sql(snapshot)
    assert "INSERT INTO storage.buckets" in sql
    assert "ARRAY['image/png', 'image/jp''g']::text[]" in sql
    assert 'DROP POLICY IF EXISTS "owner""policy" ON "storage"."objects";' in sql
    assert 'TO "authenticated" USING ((bucket_id = \'profile-photos\')' in sql
    assert sql.startswith("-- TIMOVO Storage metadata only")
    assert sql.endswith("COMMIT;\n")
    assert "storage.objects" not in module.QUERY.split("from pg_policies")[0].lower()

    for bad in (
        {"buckets": "not-a-list", "policies": []},
        {"buckets": [{"id": "x", "name": "x", "public": "true",
                      "file_size_limit": 5, "allowed_mime_types": []}], "policies": []},
        {"buckets": [], "policies": [{"schema": "storage", "table": "objects",
            "name": "x", "permissive": "EVIL", "command": "SELECT",
            "roles": [], "using": None, "check": None}]},
    ):
        try:
            module.build_restore_sql(bad)
        except RuntimeError:
            pass
        else:
            raise AssertionError("Malformed Storage metadata was accepted")
    print("Storage baseline offline tests passed")

if __name__ == "__main__":
    run()
