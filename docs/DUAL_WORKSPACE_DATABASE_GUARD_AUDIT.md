# Dual-Workspace Database Guard Audit

Status: read-only audit on 2026-12-16. No SQL has been applied.

## Current schema and account constraints

- `profiles.role` has a CHECK constraint allowing only `customer` and `driver`.
- `drivers.id` references `profiles.id`; a driver application is a separate row tied to the same auth identity.
- `handle_new_user()` inserts a new profile with role `customer`.
- Existing migration history includes:
  - `20261211132842_enforce_exclusive_passenger_driver_admin_roles`
  - `20261211133608_enforce_role_checks_in_trip_rpcs`
  - `20261211133022_block_admin_accounts_from_driver_controls`
  These changes intentionally enforced exclusive roles and must be superseded carefully, not blindly reversed.

## Exact RLS finding

Policy `Passenger accounts create their own pending bookings` on `public.bookings` currently requires:
- `customer_id = auth.uid()`
- `status = 'pending'`
- `driver_id IS NULL`
- no row in `public.drivers` for the caller
- no row in `public.admin_users` for the caller

For dual-workspace accounts, the driver-row exclusion is the blocker. The admin exclusion must remain. The owner/status/assignment checks must remain.

Driver-offer INSERT policy still requires the caller's own driver row, approved verification and availability. Do not relax it.

## Passenger RPC guard inventory

The following functions currently reject driver membership, require `profiles.role='customer'`, or both. Each must be reviewed individually before changing its guard:

| Function | Current blocker found |
|---|---|
| `customer_accept_driver_offer(uuid)` | Rejects admin membership OR driver-row membership |
| `customer_cancel_assigned_booking(uuid,text)` | Requires customer profile role; rejects admin and driver membership |
| `customer_cancel_pending_booking(uuid,text)` | Requires customer profile role; rejects admin and driver membership |
| `customer_counter_driver_offer(uuid,numeric)` | Requires customer profile role |
| `customer_decline_driver_offer(uuid)` | Rejects admin membership OR driver-row membership |
| `customer_find_nearby_drivers(...)` | Requires profile role = customer |
| `customer_get_assigned_driver_details(uuid)` | Rejects admin membership OR driver-row membership |
| `customer_get_driver_offer_summary(uuid,uuid)` | Rejects admin membership OR driver-row membership |
| `customer_request_trip_refund(uuid,text)` | Rejects admin and driver membership; requires customer profile role |

The exact current definitions must be retained as the starting point when authoring replacements. Do not reconstruct function bodies from abbreviated audit snippets.

## Other trip actions

- `get_trip_counterpart_profile(uuid)` authorizes based on booking participation and returns the profile role as descriptive data; review UI role-label assumptions, but do not weaken participant checks.
- `submit_trip_safety_report(uuid,text,text,boolean)` rejects admin membership but allows either booking participant. Preserve this participant authorization.
- Driver-side RPCs and triggers continue to require a registered driver and, where applicable, approved identity/licence, approved vehicle and current vehicle documents, valid operating area, availability, fresh location, no conflicting active trip, and pickup verification.
- Admin functions continue to require admin allow-list membership and, for sensitive operations, MFA. Never infer admin rights from a driver record or active workspace.

## Required safe database design

1. Treat `admin_users` membership as a hard boundary for ordinary passenger/driver actions unless an individual admin operation explicitly supports an audited admin workflow.
2. For a non-admin signed-in user, passenger permission should be based on identity and booking ownership, not absence of a driver row.
3. Do not rely on `profiles.role` as a dual-capability source. It is currently constrained to one value and protected by prior migrations. The frontend should represent active workspace separately from database authorization.
4. Preserve booking owner checks in every passenger RPC. Keep state checks, row locks, payment/refund checks, and driver/vehicle eligibility unchanged.
5. Driver capability means a driver row exists; it does not mean the driver is approved or dispatch-ready.
6. Do not automatically migrate or rewrite existing profile roles, driver records, bookings, vehicles, documents, or admin memberships.

## Migration preparation blockers

- No complete database backup exists yet. A previous audit found the project is on the Free plan and profile photo objects are not included in database-only backups.
- Supabase migration history is present, but the current live definitions of every affected RPC and trigger must be fetched in full before a replacement migration is authored.
- The Supabase MCP migration operation applies directly to the connected database. It is not a harmless way to save a draft. Therefore no migration has been applied.
- The project has no local CLI workflow available in this session to run `supabase migration new`, generate a schema diff, or run local pgTAP regression tests.

## Next safe work

1. Fetch complete current definitions for the nine passenger RPCs above, plus any frontend-called passenger RPCs not yet inventoried.
2. Fetch complete trigger/policy definitions for profile-role protection, booking INSERT, driver application INSERT and driver security guards.
3. Build a proposed additive migration file on the feature branch using exact existing function bodies as the base; change only the authorization predicates that block dual-role passenger use.
4. Independently review every changed function for preserved ownership, state, admin, MFA, payment and driver eligibility controls.
5. Do not apply the migration to the live Supabase project until the user has a usable backup/export and explicitly approves the database change.

