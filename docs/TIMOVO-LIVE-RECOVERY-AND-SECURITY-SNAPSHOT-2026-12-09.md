# TIMOVO Live Recovery and Security Snapshot — 2026-12-09

**Project:** Timovo (`xgtqeoeuxlvqwyqyolki`)  
**Branch policy:** application work remains on `feature/timovo-live-trip-map`; production branch `main` untouched.  
**Purpose:** Read-only recovery inventory. This is not a backup archive and does not authorize schema or security changes.

## 1. Live project health

- Supabase project status: `ACTIVE_HEALTHY`.
- PostgreSQL: 17.12, EU West (`eu-west-1`).
- Supabase development branches: none currently listed. No paid database branch was created.
- Migration ledger: 39 applied migrations were returned by the live project.
- Edge Functions:
  - `trip-payment-checkout`: ACTIVE, version 3, JWT verification enabled.
  - `paystack-webhook`: ACTIVE, version 2, JWT verification disabled (webhook must continue its own signature validation).

## 2. Current live record counts

Read-only exact COUNT queries returned:

| Object | Rows |
|---|---:|
| auth.users | 2 |
| auth.identities | 2 |
| public.profiles | 2 |
| public.drivers | 1 |
| public.vehicles | 1 |
| public.bookings | 1 |
| public.driver_offers | 0 |
| public.trip_messages | 0 |
| public.driver_locations | 0 |
| public.trip_payment_attempts | 0 |
| storage.buckets | 2 |
| storage.objects | 1 |

These are live counts at the time of the audit, not a statement that trips or dispatch are operational. Do not export personal fields into this report. The existence of two Auth accounts, one driver, one vehicle and one booking means the earlier assumption that the project was empty is no longer safe. Protect the latest state before any mutation.

## 3. Storage inventory

The read-only bucket inventory returned:
- `driver-documents`: private, 0 objects.
- `profile-photos`: public, 1 object.

Storage object bytes are not included in a PostgreSQL database dump. Preserve actual files separately from Storage metadata. Recheck counts immediately before backup because data can change.

## 4. Security and health warnings (read-only)

The current Supabase issue scan reported:
- Leaked-password protection disabled (warning).
- 17 authenticated-callable `SECURITY DEFINER` RPCs (warning).
- 4 tables with multiple permissive SELECT policy groups: `admin_users`, `driver_verification_documents`, `trip_reviews`, and `trip_safety_reports` (warning).

These are not proof of exploitation. Earlier review found that the RPCs contain ownership/admin checks and fixed search paths, and some multiple-policy groups represent deliberately separate owner/admin paths. Do not blindly revoke EXECUTE privileges or merge policies: the app depends on these functions and policies. Review each caller and authorization condition, then test in an isolated database before any change.

## 5. Backup method verified against current Supabase documentation

Official docs:
- Database backups: https://supabase.com/docs/guides/platform/backups
- CLI backup and restore: https://supabase.com/docs/guides/platform/migrating-within-supabase/backup-restore
- CLI `db dump`: https://supabase.com/docs/reference/cli/introduction
- Restore to a new project (Beta): https://supabase.com/docs/guides/platform/clone-project

Important details:
- Free-plan projects should maintain off-site exports; daily automatic database backups are documented for Pro, Team and Enterprise.
- A CLI `db dump` excludes managed `auth` and `storage` schemas by default. Its default output also omits table data and custom roles unless the corresponding options are requested.
- A full CLI workflow requires a computer environment with Supabase CLI, Docker and PostgreSQL tooling. A phone browser is not a safe substitute.
- The current Supabase “Restore to a new project” flow is documented as Beta and includes Auth user data, but Storage objects/settings and several project settings still require manual reconfiguration. Storage bytes are not copied as part of the database restore.
- A database backup alone is not a complete application recovery package. Include Storage object bytes, Edge Function source, Auth/configuration settings, API/webhook configuration and a tested restore procedure.

## 6. Immediate release gates

Do not apply the proposed service-details migration or any ACL/RLS changes until:
1. A fresh database roles/schema/data export is saved off-site.
2. Auth recovery/clone route is selected and tested.
3. Storage object bytes are downloaded and checksum-verified.
4. Both Edge Function sources and settings are preserved.
5. Secret names and locations are inventoried without copying secret values into GitHub or ordinary Dropbox files.
6. Restore succeeds into a separate project/destination.
7. Existing sign-in, booking, driver offer, trip lifecycle, payment/webhook, RLS, Storage and safety workflows pass regression tests.
8. Any paid project/branch cost is disclosed and explicitly approved before creation.

## 7. Actions performed for this snapshot

Read-only:
- Project status, schema/table inventory, migration ledger, Edge Function inventory, branch inventory, issue scan and exact counts of selected tables/buckets/objects.

Not performed:
- No SQL DDL or data mutation.
- No migration applied.
- No security warning “fixed” by revoking privileges.
- No branch/project created.
- No deployment, secret rotation, Auth change, Storage change, or production branch change.
- No backup archive or restore test created.

**Current truth:** TIMOVO now has real account, driver, vehicle and booking records. It is still not backed up in a verified, restorable form. Preserve this live state before further implementation.
