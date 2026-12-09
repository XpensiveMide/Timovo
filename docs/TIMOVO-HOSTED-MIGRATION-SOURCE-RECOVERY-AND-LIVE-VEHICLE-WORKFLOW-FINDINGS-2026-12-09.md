# TIMOVO — Hosted Migration Source Recovery and Live Vehicle-Workflow Database Findings

**Date:** 2026-12-09  
**Repository:** `XpensiveMide/Timovo`  
**Branch:** `feature/timovo-live-trip-map`  
**Supabase project:** `xgtqeoeuxlvqwyqyolki`  
**Scope:** Read-only database inspection plus restoration of historical SQL source files to GitHub.  
**Status:** Source recovery completed; no database migration was executed.

## 1. Result

The hosted Supabase migration ledger contains **39 entries**, not 38. The ledger table `supabase_migrations.schema_migrations` stores each migration's:
- version;
- name;
- SQL statement array;
- rollback statement array;
- creator metadata;
- idempotency key.

The SQL statement arrays were read directly from the hosted ledger. All 39 recorded forward migration sources were restored as timestamped SQL files under `supabase/migrations/` on `feature/timovo-live-trip-map`.

**Git commit:** `1ce59a8f488fd4a8d8a38580e26f811594444dff`

The source restoration was performed by creating Git blobs and a tree, then advancing only the feature-branch ref with an expected-head check. It did not connect the files to a deploy or execute any SQL. Three representative restored files (first, trip-lifecycle migration, and final migration) were fetched back from GitHub and their blob SHAs matched the created source blobs. The repository directory and hosted migration ledger both report 39 entries.

## 2. Supabase project and cost boundary

- Project status: `ACTIVE_HEALTHY`.
- PostgreSQL version: 17.12.
- Organization plan: Free.
- Existing Supabase development branches: none.
- A new Supabase development branch was quoted at **US$0.01344 per hour**. No branch was created and no charge was initiated.

The Free plan and the quoted hourly branch cost mean an isolated hosted branch is not currently a zero-cost assumption. Do not create one without the user's explicit cost decision.

## 3. Live function findings

The following current definitions were read directly from `pg_get_functiondef`, including execute ACLs.

### A. `customer_accept_driver_offer(uuid)`

- `SECURITY DEFINER`, empty search path.
- Requires `auth.uid()` and verifies the authenticated user owns the booking.
- Locks booking, then driver, then offer; validates driver approval, availability and active matching service area.
- Sets booking driver, status and fare, closes pending offers and marks driver unavailable.
- Does **not** assign a vehicle ID or record a passenger vehicle decision.
- Execute privileges observed for `authenticated` and `service_role`; no `PUBLIC` or `anon` execution in the ACL.

### B. `customer_get_assigned_driver_details(uuid)`

- `SECURITY DEFINER`, empty search path, authenticated owner check.
- Returns driver identity and vehicle make/model/type/plate.
- Selects the driver's latest vehicle by `created_at DESC LIMIT 1`, rather than a vehicle linked to this booking.
- No passenger accept/reject decision is read or returned.

### C. `driver_update_trip_status(uuid,text)`

- `SECURITY DEFINER`, empty search path.
- Requires authenticated assigned driver and locks the booking.
- Enforces accepted → arrived → in_progress → completed sequence.
- The `arrived → in_progress` branch has no vehicle ID, vehicle eligibility, or passenger-approval check.
- Execute privileges observed for `authenticated` and `service_role`; no `PUBLIC` or `anon` execution in the ACL.

### D. Cancellation and safety functions

Customer and driver cancellation functions also use an empty search path, authenticate the caller, lock the booking and check ownership. The safety-report function checks that the caller is a trip participant. Any future vehicle rejection workflow must be coordinated with these functions and the existing safety-report model.

## 4. Trigger and validation findings

The current public triggers on the reviewed booking and offer tables include:
- `protect_booking_records_trigger` — blocks authenticated direct booking updates/deletes unless the transaction-local authorization setting is enabled by a controlled RPC;
- `validate_booking_location_before_insert`;
- `validate_new_booking_trigger`;
- `trg_notify_booking_status_change`;
- `trg_clear_completed_trip_location`;
- `validate_driver_offer_trigger`;
- `trg_notify_new_driver_offer`.

Two BEFORE INSERT booking validators are active. PostgreSQL orders same-event/same-timing triggers alphabetically by trigger name.

- `validate_booking_location()` requires state and a matching Nigeria state/city row, but does not require `is_active = true`.
- `validate_new_booking()` requires an active service-city row by city, but does not match the booking state or country in that check.

The two validators therefore do not express one canonical exact active state/city/country predicate. The stricter driver-offer and offer-acceptance checks separately validate state, city, Nigeria and active status. This inconsistency should be corrected in a dedicated reviewed migration after compatibility testing; it is not changed in this source-recovery step.

The booking status notification trigger inserts notification rows synchronously in the same transaction. An uncaught insert error can roll back the originating status update. A future outbox/worker design should separate notification delivery from the core trip state transaction.

## 5. RLS and grants findings

The inspected RLS policies show:
- bookings: authenticated customer/assigned-driver/local eligible driver SELECT; customer-owned pending booking INSERT;
- driver offers: participants SELECT; own-driver INSERT;
- vehicles: own-driver SELECT and INSERT, plus an own-driver UPDATE policy;
- drivers: own-driver/admin SELECT and UPDATE; own-driver pending registration INSERT.

Effective table privileges observed:
- authenticated can SELECT and INSERT `vehicles`, but cannot UPDATE, DELETE or TRUNCATE;
- authenticated can SELECT and INSERT `bookings`, but cannot UPDATE, DELETE or TRUNCATE;
- authenticated can SELECT and INSERT `driver_offers`, but cannot UPDATE, DELETE or TRUNCATE;
- anon has no SELECT/INSERT/UPDATE/DELETE/TRUNCATE on `vehicles` or `bookings`.

The existing vehicle UPDATE policy does not itself grant table UPDATE privilege. If new vehicle approval columns are introduced, keep approval/review/inspection fields server/admin-controlled; do not add broad UPDATE grants to drivers. Prefer explicit column privileges or guarded RPCs for driver-editable vehicle identity fields.

## 6. Data and service-area snapshot

At inspection, the core tables had no driver, vehicle, booking or offer test rows. The profile table had one row. The service-city directory had 37 rows; a separate count showed 25 marked active and 12 inactive. An active city record is configuration, not proof of staffed dispatch, available drivers or operational service.

Do not advertise all configured cities as live TIMOVO service locations.

## 7. Supabase CLI compatibility warning

Supabase's CLI v3 changed the default target for database commands: commands such as `db dump`, `migration list` and other database operations target the local stack unless `--remote` is supplied. Hosted mutations require confirmation, and unattended hosted changes need explicit `--yes`. This project must not run `db push` or other hosted mutation commands during source recovery. See the official [CLI v3 migration guide](https://supabase.com/docs/guides/local-development/cli/migrating-to-v3) and [Supabase breaking-change changelog](https://supabase.com/changelog?types=breaking-change).

## 8. Remaining safety gates

Historical migration source is now back in GitHub, but production implementation is still **NO-GO** until:
1. a complete restorable backup exists for database, Auth identities and Storage object bytes;
2. the backup is restored successfully in a separate environment;
3. all 39 repository migration files are compared against the hosted ledger in a controlled local environment;
4. affected RPC callers, Edge Functions, Storage policies, grants and triggers are fully reconciled;
5. a test environment is available without unapproved recurring cost;
6. synthetic passenger/driver/vehicle fixtures and regression tests pass;
7. the vehicle assignment and passenger rejection operational workflow is agreed.

The user currently has phone-only access. Do not ask them to perform lengthy terminal/CLI operations on the iPhone or make production changes through the SQL editor.

## 9. Explicit non-actions

- No SQL was executed as a migration.
- No production table, row, function, trigger, policy, grant, Auth setting, Storage bucket or Edge Function was changed.
- No Supabase branch was created.
- No production or preview deployment was made.
- No service-role or secret key was exposed.
