# TIMOVO authenticated table least-privilege proposal — 2026-12-09

## Status and safety boundary

**Proposal only. Not applied.** This document records a candidate permission reduction for the six public tables where the hosted project currently gives the `authenticated` role more table privileges than the frontend appears to need.

Prepared against the `feature/timovo-live-trip-map` source branch and a read-only inspection of Supabase project `xgtqeoeuxlvqwyqyolki`. No SQL was executed to change permissions. No migration was added to the migration ledger. No deployment, Auth, RLS, Storage, Edge Function, secret, or production configuration was changed.

Do not apply until a complete backup/restore path and an isolated test database are available. A static source scan is not proof that external clients, admin scripts, or future integrations do not depend on these privileges.

## Important historical finding

The migration `20261207085458_apply_least_privilege_public_table_grants.sql` already revokes broad table privileges from `anon` and `authenticated`, then grants only selected table access. It does **not** contain `ALTER DEFAULT PRIVILEGES`.

The current hosted database nevertheless has broad default ACL entries for both `postgres` and `supabase_admin` on future public tables, sequences, and functions. The six table-level privilege excesses are on tables created later. The exact origin and intended platform ownership of those default ACLs must be established before changing them.

**This proposal deliberately does not alter default privileges.** In particular, do not blindly revoke defaults from `supabase_admin`, change sequence defaults, or change function defaults as part of this table-only patch. That is a separate platform-ownership and migration-scope investigation.

## Frontend operations verified

| Table | Frontend operations found | Candidate authenticated privileges |
|---|---|---|
| `driver_locations` | SELECT, UPSERT on conflict `booking_id`, DELETE own location rows | SELECT, INSERT, DELETE, plus UPDATE only on `driver_id, booking_id, latitude, longitude, accuracy_m, heading_deg, speed_mps` |
| `driver_verification_documents` | Driver INSERT and SELECT; admin SELECT and UPDATE review fields | SELECT, INSERT, plus UPDATE only on `review_status, review_note, reviewed_at, reviewed_by` |
| `notifications` | SELECT own notifications; UPDATE `read_at` | SELECT, UPDATE only on `read_at` |
| `trip_messages` | SELECT and INSERT | SELECT, INSERT |
| `trip_reviews` | SELECT; writes use guarded `submit_trip_review` RPC | SELECT only |
| `trip_safety_reports` | SELECT; writes/review use guarded RPCs | SELECT only |

The driver location upsert payload was checked in `index.html`: it supplies `booking_id`, `driver_id`, `latitude`, `longitude`, `accuracy_m`, `heading_deg`, and `speed_mps`, with conflict target `booking_id`. The admin document review update supplies `review_status`, `review_note`, `reviewed_at`, and `reviewed_by`.

RLS policies are separate from SQL privileges. This proposal does not modify or replace RLS. RLS must continue to enforce row ownership, trip participation, and admin membership.

## Candidate forward SQL — do not run yet

This SQL is a review artifact only. It is not an approved migration and has not been tested against an isolated copy.

```sql
begin;

-- Remove table-level and column-level grants to authenticated on only
-- the six reviewed tables, then restore the exact frontend operations.
revoke all privileges on table public.driver_locations from authenticated;
revoke all privileges on table public.driver_verification_documents from authenticated;
revoke all privileges on table public.notifications from authenticated;
revoke all privileges on table public.trip_messages from authenticated;
revoke all privileges on table public.trip_reviews from authenticated;
revoke all privileges on table public.trip_safety_reports from authenticated;

-- Live driver location: upsert + read + cleanup.
grant select, insert, delete on table public.driver_locations to authenticated;
grant update (driver_id, booking_id, latitude, longitude, accuracy_m, heading_deg, speed_mps)
  on table public.driver_locations to authenticated;

-- Driver document submission/read; admins update only review metadata.
grant select, insert on table public.driver_verification_documents to authenticated;
grant update (review_status, review_note, reviewed_at, reviewed_by)
  on table public.driver_verification_documents to authenticated;

-- A user can mark their own notification as read, not rewrite its content.
grant select on table public.notifications to authenticated;
grant update (read_at) on table public.notifications to authenticated;

-- Messaging is append-only from the client.
grant select, insert on table public.trip_messages to authenticated;

-- Reviews and safety reports are read by policy; mutations use guarded RPCs.
grant select on table public.trip_reviews to authenticated;
grant select on table public.trip_safety_reports to authenticated;

commit;
```

The forward SQL does not touch `anon`, `service_role`, table owners, policies, sequences, functions, views, triggers, or default ACLs. It intentionally does not grant direct INSERT/UPDATE on reviews or safety reports.

## Candidate rollback SQL — restore current broad table privileges

Use only if the forward patch has been applied in an isolated environment and a rollback is required. This restores the current table-level ALL grant on these six tables to `authenticated`; it does not restore or modify default ACLs.

```sql
begin;
grant all privileges on table public.driver_locations to authenticated;
grant all privileges on table public.driver_verification_documents to authenticated;
grant all privileges on table public.notifications to authenticated;
grant all privileges on table public.trip_messages to authenticated;
grant all privileges on table public.trip_reviews to authenticated;
grant all privileges on table public.trip_safety_reports to authenticated;
commit;
```

## Permission verification SQL

Run before and after in an isolated database. Compare effective privileges, not only ACL text. Expected after-state:

- `driver_locations`: SELECT/INSERT/UPDATE/DELETE true; TRUNCATE/REFERENCES/TRIGGER false.
- `driver_verification_documents`: SELECT/INSERT true; table-level UPDATE false; DELETE/TRUNCATE/REFERENCES/TRIGGER false. Column-level UPDATE true only for the four review columns above.
- `notifications`: SELECT true; table-level UPDATE false; column-level UPDATE true only for `read_at`; INSERT/DELETE/TRUNCATE/REFERENCES/TRIGGER false.
- `trip_messages`: SELECT/INSERT true; UPDATE/DELETE/TRUNCATE/REFERENCES/TRIGGER false.
- `trip_reviews` and `trip_safety_reports`: SELECT true; INSERT/UPDATE/DELETE/TRUNCATE/REFERENCES/TRIGGER false.
- `anon` and `service_role` must remain unchanged.

```sql
select
  c.relname as table_name,
  has_table_privilege('authenticated', c.oid, 'SELECT') as can_select,
  has_table_privilege('authenticated', c.oid, 'INSERT') as can_insert,
  has_table_privilege('authenticated', c.oid, 'UPDATE') as table_can_update,
  has_table_privilege('authenticated', c.oid, 'DELETE') as can_delete,
  has_table_privilege('authenticated', c.oid, 'TRUNCATE') as can_truncate,
  has_table_privilege('authenticated', c.oid, 'REFERENCES') as can_references,
  has_table_privilege('authenticated', c.oid, 'TRIGGER') as can_trigger
from pg_class c
join pg_namespace n on n.oid = c.relnamespace
where n.nspname = 'public'
  and c.relname in (
    'driver_locations',
    'driver_verification_documents',
    'notifications',
    'trip_messages',
    'trip_reviews',
    'trip_safety_reports'
  )
order by c.relname;

select
  table_name,
  column_name,
  has_column_privilege(
    'authenticated',
    format('%I.%I', table_schema, table_name),
    column_name,
    'UPDATE'
  ) as can_update_column
from information_schema.columns
where table_schema = 'public'
  and (
    (table_name = 'driver_locations' and column_name in
      ('driver_id','booking_id','latitude','longitude','accuracy_m','heading_deg','speed_mps'))
    or (table_name = 'driver_verification_documents' and column_name in
      ('review_status','review_note','reviewed_at','reviewed_by'))
    or (table_name = 'notifications' and column_name = 'read_at')
  )
order by table_name, ordinal_position;
```

A successful privilege query is not sufficient. RLS and real PostgREST calls must also be tested with separate customer, driver, and admin accounts.

## Required regression tests before approval

1. Driver starts location sharing; location UPSERT inserts a new booking row.
2. Driver updates the same booking location using conflict target `booking_id`.
3. Driver reads their active trip location state.
4. Driver stops sharing and deletes only their own booking location row; verify another driver's row cannot be deleted.
5. Driver submits a verification document and reads its own submission status.
6. Admin reads the document queue and updates all four review metadata fields; a normal driver cannot update review fields.
7. Passenger reads notifications and marks only `read_at`; a user cannot change notification title/body/user_id.
8. Passenger and assigned driver read and send trip messages; non-participants cannot read or insert into another trip.
9. Both trip parties can read only reviews allowed by existing RLS; review submission continues through `submit_trip_review`.
10. Reporter/admin safety-report visibility remains as designed; submission and review continue through guarded RPCs.
11. All 17 authenticated-callable SECURITY DEFINER RPCs still work for their authorized caller and reject wrong-user, stale, and concurrent attempts.
12. Verify `anon` remains unable to access these six tables, and `service_role` privileges remain unchanged.
13. Run the current TIMOVO passenger, driver, and admin mobile smoke-test suite after the database tests.

## Approval blockers

- Obtain a complete, restorable backup; current Dropbox backup folders were empty at last verification.
- Create a genuinely isolated test database from a verified backup. Do not create a paid Supabase branch without explicit cost approval.
- Inspect external clients, admin scripts, and all backend callers, not only `index.html`.
- Confirm RLS behavior with real authenticated test accounts.
- Confirm exact SQL migration history and use the Supabase CLI to create a correctly timestamped migration when a computer/local CLI environment is available. Do not hand-invent a migration filename or apply this document directly.
- Only after tests pass, review the migration and rollback together before any production approval.

## Final status

The current excess table privileges are confirmed. The proposed least-privilege target is grounded in the inspected frontend operations, but is **not yet safe to apply** because no verified restore point or isolated database exists, and default ACL ownership remains unresolved.
