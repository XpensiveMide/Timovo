# TIMOVO Fleet Foundation Schema Draft Review and Isolated Test Gates

**Date:** 2026-12-09  
**Branch:** `feature/timovo-live-trip-map`  
**Status:** Review-only SQL design draft. Not a Supabase migration and not executed.

## What was prepared

A proposed additive schema draft is saved at:

`docs/proposals/TIMOVO-FLEET-FOUNDATION-SCHEMA-DRAFT-REVIEW-ONLY-2026-12-09.sql`

It introduces eight logical tables:
1. `fleet_accounts` — owner/provider account boundary.
2. `fleet_account_members` — owner and fleet-manager memberships.
3. `fleet_vehicle_assets` — canonical physical vehicle identity and review status.
4. `fleet_vehicle_service_eligibility` — per-vehicle service approval.
5. `fleet_driver_vehicle_access` — explicit driver authorization to use a vehicle.
6. `fleet_legacy_vehicle_map` — explicit bridge from existing `vehicles` rows.
7. `fleet_vehicle_review_events` — vehicle review history.
8. `fleet_vehicle_access_events` — driver access history.

The draft uses existing verified relationships:
- `fleet_accounts.created_by` and membership users reference `profiles(id)`.
- Driver access references `drivers(id)`.
- Legacy mapping references existing `vehicles(id)`.
- Historical evidence uses restrictive foreign keys rather than cascading deletion.

All eight tables enable RLS immediately. The draft creates no policies, so it intentionally provides no direct authenticated Data API access. It explicitly revokes table privileges from `anon` and `authenticated` on the new tables. UUID keys avoid adding sequences.

## Important boundaries

This is a foundation schema only. It does not:
- alter or backfill the existing `vehicles`, `drivers`, `bookings` or `driver_offers` tables;
- automatically assign an existing driver or vehicle to a fleet owner;
- approve any vehicle or driver;
- change the existing global plate uniqueness constraint;
- assign a vehicle to a booking;
- create passenger approval or trip-start gates;
- add Storage buckets or expose vehicle photos/documents;
- add frontend screens, RPCs, triggers, notifications or payment behavior.

The existing customer and driver workflows remain untouched by this draft.

## Review points before isolated execution

1. **Individual ownership:** decide whether an individual driver can own a fleet account and how an existing personal vehicle is claimed and verified.
2. **Plate normalization:** define country-specific plate normalization and manual duplicate resolution. The proposed unique key is country + normalized plate because the model treats one physical vehicle as one canonical asset.
3. **Vehicle identity:** confirm required fields by vehicle category, including colour, capacity, model year and photo requirements.
4. **Service matrix:** approve which physical vehicle types may perform each service. A type label alone must not authorize a service.
5. **Owner/member governance:** define minimum one active owner, invitation acceptance, manager scope, transfer, dispute and offboarding behavior.
6. **Access validity:** define time-bound access, owner revocation during active trips, and prevention of simultaneous physical vehicle use.
7. **Review workflow:** add protected RPCs and immutable event insertion. The draft does not yet enforce append-only behavior at the database privilege/trigger layer.
8. **Timestamp maintenance:** add and test `updated_at` handling; the draft currently defines timestamp columns but no maintenance triggers.
9. **Retention:** confirm legal/operational retention for vehicle and driver audit evidence before allowing any deletion.
10. **Default ACLs:** inspect actual grants under the real migration owner. The current project has broad postgres-created default ACLs; service_role behavior must be explicitly checked and must remain server-only.

## Isolated acceptance tests

| Test | Expected result |
|---|---|
| Create a fleet account with valid profile creator | Succeeds in isolated DB |
| Insert account member for unrelated account without authorization | Denied by eventual RPC/RLS layer |
| Customer queries any fleet table through Data API | Denied |
| Driver queries fleet assets directly | Denied until scoped read policy/RPC is deliberately added |
| Anonymous user queries fleet tables | Denied |
| Two accounts submit same normalized country/plate | Unique conflict; handled as a review case, not silent merge |
| Same plate in different registration countries | Distinct canonical identity permitted |
| Add driver access to a vehicle | Must not approve driver or vehicle by itself |
| Approve vehicle service | Must require separate privileged review workflow |
| Attempt to alter review history | Denied; append-only behavior must be enforced |
| Delete an asset referenced by access or history | Restricted |
| Map a legacy vehicle twice | Rejected by primary key |
| Legacy vehicle has no map | Remains unchanged and is not treated as fleet-approved |
| Authenticated user attempts direct INSERT/UPDATE/DELETE | Denied until an explicit policy/RPC is implemented |
| Service-role access | Verified only in server-side test; never exposed to browser |

## Required implementation sequence after backup

1. Complete and verify database, Auth and Storage backup.
2. Restore to an isolated disposable Supabase project.
3. Reconcile this draft with the restored live schema and migration owner.
4. Run the DDL only in that isolated project.
5. Inspect RLS, grants, default ACL inheritance, foreign keys and indexes.
6. Implement membership and asset RPCs with narrow authorization checks.
7. Add protected review/access event workflows and immutable history.
8. Add driver-vehicle compatibility and booking binding as a coordinated later migration.
9. Test old customer/driver/admin flows and new fleet roles.
10. Preview only after all acceptance gates pass; production remains separately gated.

## Current decision

**Schema design draft prepared; execution remains NO-GO.**

The Dropbox backup inventory showed all five backup subfolders empty. There is no verified full database/Auth/Storage backup and restore. No paid Supabase development branch has been created. Therefore this SQL remains in `docs/proposals/`, not `supabase/migrations/`, and must not be pasted into the live SQL editor.

## Verification and non-actions

The draft was fetched back from GitHub after commit and verified to contain eight table definitions and eight RLS enable statements. No SQL was executed. No Supabase table, policy, grant, function, trigger, Storage bucket, Auth setting, application code or deployment was changed.

## Related files

- [Review-only fleet foundation SQL](proposals/TIMOVO-FLEET-FOUNDATION-SCHEMA-DRAFT-REVIEW-ONLY-2026-12-09.sql)
- [Owner/fleet dashboard specification](TIMOVO-OWNER-AND-FLEET-MANAGER-DASHBOARD-SPECIFICATION-2026-12-09.md)
- [Canonical fleet ownership architecture](TIMOVO-CANONICAL-FLEET-VEHICLE-OWNERSHIP-AND-SHARED-DRIVER-ACCESS-ARCHITECTURE-2026-12-09.md)
- [Vehicle eligibility implementation contract](TIMOVO-VEHICLE-ELIGIBILITY-IMPLEMENTATION-PACKAGE-AND-MIGRATION-BUILD-CONTRACT-2026-12-09.md)
- [Backup recovery execution plan](TIMOVO-BACKUP-RECOVERY-EXECUTION-PLAN-AND-VERIFIED-DROPBOX-INVENTORY-2026-12-09.md)
