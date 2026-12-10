# TIMOVO authenticated table-grant narrowing — review-only package

Date: 2026-12-09  
Branch: `feature/timovo-live-trip-map`  
Supabase project: `xgtqeoeuxlvqwyqyolki`  
Status: **Prepared and read back from GitHub; NOT applied**

## Executive result

A review-only SQL package has been prepared for the six public tables where the authenticated role currently has broader direct table privileges than the inspected frontend needs.

The proposal narrows only the authenticated role's direct table grants. It deliberately does not change RLS policies, functions, Storage, sequences, service-role grants, table ownership, default privileges, or production deployment.

## What the source history and live database confirmed

- The hosted migration ledger and recovered repository contain 39 migrations.
- Migration `20261207085458_apply_least_privilege_public_table_grants.sql` revokes existing table grants broadly, then restores SELECT on all public tables and a short list of INSERT/UPDATE grants. It does **not** establish per-table defaults for future objects.
- A read-only scan of all 39 hosted migration statement sets found zero migrations containing `ALTER DEFAULT PRIVILEGES`.
- Current PostgreSQL default ACLs in schema `public` include broad table privileges for `anon`, `authenticated`, `postgres`, and `service_role`, under both `postgres` and `supabase_admin` as object creators. Default sequence and function grants are also present.
- The default ACLs are a separate issue from the six existing table ACLs. This package does not change them. In particular, the Supabase-managed `supabase_admin` defaults should not be altered casually.
- The six tables currently have direct authenticated grants for SELECT, INSERT, UPDATE, DELETE, TRUNCATE, REFERENCES, TRIGGER, and MAINTAIN. The same six have service_role grants and owner privileges; the proposal leaves those unchanged.
- The inspected ACLs show no direct anon grant on these six tables. Existing RLS remains enabled.

## Proposed direct-grant matrix

| Table | Keep for authenticated | Remove from authenticated |
|---|---|---|
| `driver_locations` | SELECT, INSERT, UPDATE, DELETE | TRUNCATE, REFERENCES, TRIGGER, MAINTAIN |
| `driver_verification_documents` | SELECT, INSERT, UPDATE | DELETE, TRUNCATE, REFERENCES, TRIGGER, MAINTAIN |
| `notifications` | SELECT, UPDATE | INSERT, DELETE, TRUNCATE, REFERENCES, TRIGGER, MAINTAIN |
| `trip_messages` | SELECT, INSERT | UPDATE, DELETE, TRUNCATE, REFERENCES, TRIGGER, MAINTAIN |
| `trip_reviews` | SELECT | INSERT, UPDATE, DELETE, TRUNCATE, REFERENCES, TRIGGER, MAINTAIN |
| `trip_safety_reports` | SELECT | INSERT, UPDATE, DELETE, TRUNCATE, REFERENCES, TRIGGER, MAINTAIN |

The matrix follows the inspected `index.html` callers: location upsert and own-row cleanup; driver-document upload and admin review; notification read-state update; message insert/read; review and safety-report writes through guarded RPCs.

## Files prepared

1. Forward proposal: [TIMOVO authenticated table-grant narrowing SQL](https://github.com/XpensiveMide/Timovo/blob/feature/timovo-live-trip-map/docs/proposals/TIMOVO-AUTHENTICATED-TABLE-GRANT-NARROWING-REVIEW-ONLY-2026-12-09.sql)
2. Rollback companion: [TIMOVO authenticated table-grant rollback SQL](https://github.com/XpensiveMide/Timovo/blob/feature/timovo-live-trip-map/docs/proposals/TIMOVO-AUTHENTICATED-TABLE-GRANT-ROLLBACK-REVIEW-ONLY-2026-12-09.sql)
3. Read-only privilege verification query: [TIMOVO authenticated table-grant verification SQL](https://github.com/XpensiveMide/Timovo/blob/feature/timovo-live-trip-map/docs/proposals/TIMOVO-AUTHENTICATED-TABLE-GRANT-VERIFICATION-REVIEW-ONLY-2026-12-09.sql)

All three files were fetched back from the feature branch after creation. The forward and rollback scripts are explicitly labelled review-only. The verification query reports expected versus actual SQL privileges; it does not test RLS or app behaviour.

## Important limits and risks

- The rollback restores the pre-proposal direct table-level grant state (ALL privileges for authenticated on these six tables). It does not restore a database backup and is not a substitute for a tested restore.
- Table-level grant verification does not prove RLS behaviour, ownership boundaries, PostgREST behaviour, or frontend flows. Those require authenticated test identities and negative tests for other users.
- The default ACLs need a separate, carefully scoped design. Before changing them, identify which role actually creates each future app table, understand Supabase-managed defaults, and decide the least-privilege default policy. Do not blindly revoke defaults from `supabase_admin` or remove function/sequence defaults.
- A Supabase Free development branch was not created; no paid or hourly resource was started.
- The migration package is not in `supabase/migrations/`. The Supabase skill requires creating a migration through the CLI workflow first; no local CLI workspace is available in this phone-only session. The SQL is therefore kept under `docs/proposals/` until a proper isolated migration workflow exists.

## Release gate

Do not run the forward SQL on the live project yet. First complete a verified backup and restore test, create an isolated test environment with explicit cost approval, exercise the privilege verification query, run RLS and negative authorization tests, and complete mobile smoke tests for location tracking, document upload/admin review, notification read state, messaging, reviews, and safety reports. Only then should a proper timestamped migration and deployment plan be created.

## Change record

This work changed only three documentation/proposal files on `feature/timovo-live-trip-map`. No SQL was executed against the database except read-only catalog and migration-ledger queries. No RLS, grants, default ACLs, functions, Auth settings, secrets, Storage objects, app code, preview deployments, or production resources were changed.
