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
