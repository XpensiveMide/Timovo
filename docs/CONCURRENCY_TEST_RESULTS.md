# TIMOVO two-session concurrency test results

Date: 10 December 2026
Scope: disposable PostgreSQL 17 CI fixtures only. No production database or deployment was used.

## Scheduled-booking passenger acceptance race

Files:
- `supabase/tests/scheduled_booking_concurrency_setup.sql`
- `supabase/tests/run_scheduled_booking_concurrency.sh`
- `.github/workflows/scheduled-bookings.yml`

The fixture seeds one pending scheduled booking and two valid offers from separate eligible drivers. A test-only trigger holds the winning transaction while it updates the booking, forcing the second independent `psql` session to contend on the same booking row. Both sessions call the real branch migration RPC `customer_accept_driver_offer(uuid)` as the passenger.

Assertions:
- Exactly one database session succeeds and the other fails.
- The booking is accepted and assigned to exactly one of the two eligible drivers.
- Exactly one offer is `accepted` and the competing offer is `rejected`.

CI: run `48618124468` completed successfully for the scheduled-booking fixture, including the two-session race.

## Concurrent driver edits to the same vehicle

Files:
- `supabase/tests/vehicle_edit_concurrency_setup.sql`
- `supabase/tests/run_vehicle_edit_concurrency.sh`
- `.github/workflows/vehicle-edit-rpc.yml`

The fixture uses two independent authenticated PostgreSQL sessions for the same driver and vehicle. Both call the branch migration RPC `driver_update_vehicle_details(uuid,text,text,text,text)` with different complete vehicle identities. A test-only trigger holds the first update after the RPC acquires the driver/vehicle locks, making the second session overlap and wait.

Assertions:
- Both valid edits complete without deadlock.
- The final vehicle identity is wholly from edit A or wholly from edit B; no mixed/partial combination is allowed.
- Vehicle verification is reset to `pending`.
- The driver is taken offline.

CI:
- Push run `48618107414`: passed.
- Pull-request run `48618129531`: passed.

## What this does not prove

These are focused minimal-schema PostgreSQL fixtures, not full Supabase migration-chain or authenticated application integration tests. The booking fixture uses simplified readiness helpers and explicit trigger bindings. The vehicle fixture uses a simulated identity-change trigger. They do not exercise real Supabase Auth JWT verification, Storage, actual document rows, every production RLS policy, or all existing triggers.

Still outstanding before any release:
1. Two-session race between passenger acceptance and a driver editing the same vehicle. Expected safe outcomes: acceptance wins and edit is blocked by active-trip protection, or edit wins and acceptance rechecks the now-pending vehicle and rejects it.
2. Two-session race between admin vehicle review and driver vehicle edits, using the actual aal2 admin RPC and complete vehicle-document migration chain.
3. Full isolated Supabase staging with real Auth, RLS, Storage and document records.
4. Production rollout review and explicit approval.

Do not use the live TIMOVO Supabase project or EquipMarket as staging. No migration, Edge Function, PR merge or production deployment was performed by these tests.


## Passenger acceptance versus driver vehicle edit

A third race fixture was added:
- `supabase/tests/acceptance_vehicle_edit_race_setup.sql`
- `supabase/tests/run_acceptance_vehicle_edit_race.sh`

It runs the branch migration's real `customer_accept_driver_offer(uuid)` and `driver_update_vehicle_details(uuid,text,text,text,text)` RPCs in two independent sessions against the same driver/vehicle. The fixture deliberately overlaps the edit while the RPC holds its driver/vehicle locks.

Safe outcomes asserted:
- Acceptance wins: the booking is assigned to the approved vehicle; the attempted edit is blocked by active-trip protection; original vehicle identity remains approved.
- Edit wins: vehicle identity changes, verification resets to pending, driver goes offline, and acceptance fails its post-lock readiness recheck.
- Exactly one operation succeeds; no unsafe accepted-trip / changed-vehicle combination is possible.

## Admin vehicle review versus driver edit

A fourth race fixture was added:
- `supabase/tests/admin_review_vehicle_edit_race_setup.sql`
- `supabase/tests/run_admin_review_vehicle_edit_race.sh`

It executes the branch `driver_update_vehicle_details` RPC alongside a fixture copy of `admin_review_vehicle` from migration `202612100013_admin_mfa_aal2_enforcement.sql`, with an isolated test `is_admin_aal2()` helper and allow-listed admin identity. Two independent authenticated sessions overlap on the same driver and vehicle. A new CI parity script compares the fixture function to the migration function after whitespace normalization, so behavioral edits to the migration cannot silently leave this race fixture stale. This still does not apply the full admin/MFA migration chain or real Supabase Auth.

Assertions:
- Both valid operations serialize and complete without deadlock.
- Final vehicle identity is complete and matches the driver's edit, never a mixed set.
- Final verification state is consistent with lock order: either pending with review metadata cleared, or approved with the admin review attribution preserved.
- Driver remains offline after identity change.

CI:
- Earlier push run `48619585909`: passed, including all four two-session race suites.
- Latest corrected push run `48622769895`: passed after isolating the admin race from the preceding suite's temporary vehicle triggers.
- Pull-request run `48622783536`: passed, including all four two-session race suites.

Important scope note: the admin race uses a copied review RPC body with a CI parity guard, a minimal schema and test MFA helper; it does not apply the entire admin/MFA migration chain or real Supabase Auth. The earlier run numbers above were prior successful branch checks. Latest combined push run `48625688278` and pull-request run `48625699215` both passed the scheduled booking, competing acceptance, acceptance-versus-edit, and admin-review-versus-edit fixture steps. Full isolated Supabase staging remains required before production rollout.


## Admin review fixture drift guard

`supabase/tests/check_admin_review_fixture_parity.py` extracts the
`public.admin_review_vehicle` function from migration
`202612100013_admin_mfa_aal2_enforcement.sql` and from the race fixture,
normalizes whitespace, and fails CI if the definitions differ. The guard is
included in the scheduled-booking workflow's push and pull-request path filters
and runs immediately before the admin-review race.


## Driver-document NULL decision and review-trigger regression

The branch now explicitly rejects NULL review decisions in both migration
202612100011 and the final MFA-enforced trigger in 202612100013. CI checks both
source definitions, and the focused PostgreSQL fixture exercises the final
trigger body with NULL, valid approval and active-trip rejection cases.

- Static null-guard push run [48627216757](https://github.com/XpensiveMide/Timovo/actions/runs/48627216757): passed.
- Static null-guard PR run [48627231281](https://github.com/XpensiveMide/Timovo/actions/runs/48627231281): passed.
- Driver/vehicle document review push run [48627712783](https://github.com/XpensiveMide/Timovo/actions/runs/48627712783): passed.
- Driver/vehicle document review PR run [48627729714](https://github.com/XpensiveMide/Timovo/actions/runs/48627729714): passed.

The database fixtures remain scoped tests, not a full Supabase migration-chain
or real Auth/Storage integration.
