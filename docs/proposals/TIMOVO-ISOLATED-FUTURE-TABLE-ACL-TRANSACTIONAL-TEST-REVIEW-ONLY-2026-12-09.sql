-- REVIEW-ONLY TEST SCRIPT. NEVER RUN AGAINST PRODUCTION.
-- Run only in a disposable, restored Supabase development project.
-- This script verifies postgres-created future TABLE defaults only.
-- It does not test sequence/function defaults, RLS behavior, or Edge Function auth.
-- The transaction is deliberately rolled back at the end.

BEGIN;

DO $$
BEGIN
  IF current_user <> 'postgres' THEN
    RAISE EXCEPTION 'Stop: expected current_user=postgres, got %', current_user;
  END IF;
  IF to_regclass('public.__timovo_acl_default_test') IS NOT NULL THEN
    RAISE EXCEPTION 'Stop: test table already exists';
  END IF;
END
$$;

-- Capture existing defaults in the test environment before making changes.
SELECT
  pg_get_userbyid(d.defaclrole) AS creator_role,
  n.nspname AS schema_name,
  d.defaclobjtype AS object_type,
  d.defaclacl AS default_acl
FROM pg_default_acl d
LEFT JOIN pg_namespace n ON n.oid = d.defaclnamespace
WHERE pg_get_userbyid(d.defaclrole) = 'postgres'
  AND (d.defaclnamespace = 'public'::regnamespace OR d.defaclnamespace = 0)
ORDER BY d.defaclobjtype, n.nspname;

-- Proposed staged change: no automatic table privileges for API roles
-- on future public tables created by postgres.
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public
  REVOKE ALL ON TABLES FROM anon, authenticated, service_role;

CREATE TABLE public.__timovo_acl_default_test (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  note text
);

DO $$
BEGIN
  IF has_table_privilege('anon', 'public.__timovo_acl_default_test', 'SELECT') THEN
    RAISE EXCEPTION 'FAIL: anon unexpectedly has SELECT';
  END IF;
  IF has_table_privilege('authenticated', 'public.__timovo_acl_default_test', 'SELECT') THEN
    RAISE EXCEPTION 'FAIL: authenticated unexpectedly has SELECT';
  END IF;
  IF has_table_privilege('service_role', 'public.__timovo_acl_default_test', 'SELECT') THEN
    RAISE EXCEPTION 'FAIL: service_role unexpectedly has SELECT';
  END IF;
END
$$;


-- Sequence defaults are deliberately out of scope and remain unchanged.
-- The identity sequence demonstrates that this proposal only narrows TABLE ACLs.
SELECT
  has_sequence_privilege('anon', 'public.__timovo_acl_default_test_id_seq', 'USAGE') AS anon_sequence_usage,
  has_sequence_privilege('authenticated', 'public.__timovo_acl_default_test_id_seq', 'USAGE') AS authenticated_sequence_usage,
  has_sequence_privilege('service_role', 'public.__timovo_acl_default_test_id_seq', 'USAGE') AS service_sequence_usage;

-- Explicitly grant a narrow server-side example, then verify it.
GRANT SELECT, INSERT, UPDATE ON TABLE public.__timovo_acl_default_test TO service_role;

DO $$
BEGIN
  IF NOT has_table_privilege('service_role', 'public.__timovo_acl_default_test', 'SELECT') THEN
    RAISE EXCEPTION 'FAIL: explicit service_role SELECT grant missing';
  END IF;
  IF NOT has_table_privilege('service_role', 'public.__timovo_acl_default_test', 'INSERT') THEN
    RAISE EXCEPTION 'FAIL: explicit service_role INSERT grant missing';
  END IF;
  IF NOT has_table_privilege('service_role', 'public.__timovo_acl_default_test', 'UPDATE') THEN
    RAISE EXCEPTION 'FAIL: explicit service_role UPDATE grant missing';
  END IF;
  IF has_table_privilege('service_role', 'public.__timovo_acl_default_test', 'DELETE') THEN
    RAISE EXCEPTION 'FAIL: service_role unexpectedly has DELETE';
  END IF;
  IF has_table_privilege('service_role', 'public.__timovo_acl_default_test', 'TRUNCATE') THEN
    RAISE EXCEPTION 'FAIL: service_role unexpectedly has TRUNCATE';
  END IF;
END
$$;

SELECT
  has_table_privilege('anon', 'public.__timovo_acl_default_test', 'SELECT') AS anon_select,
  has_table_privilege('authenticated', 'public.__timovo_acl_default_test', 'SELECT') AS authenticated_select,
  has_table_privilege('service_role', 'public.__timovo_acl_default_test', 'SELECT') AS service_select,
  has_table_privilege('service_role', 'public.__timovo_acl_default_test', 'INSERT') AS service_insert,
  has_table_privilege('service_role', 'public.__timovo_acl_default_test', 'UPDATE') AS service_update,
  has_table_privilege('service_role', 'public.__timovo_acl_default_test', 'DELETE') AS service_delete,
  has_table_privilege('service_role', 'public.__timovo_acl_default_test', 'TRUNCATE') AS service_truncate;

-- Do not remove this. It reverts the test table, grants, and default ACL edit.
ROLLBACK;
