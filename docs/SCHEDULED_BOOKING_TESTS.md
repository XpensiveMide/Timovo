# TIMOVO scheduled-booking dispatch and vehicle-readiness test gate

Status: branch-only migration; not applied to production. Runtime integration tests remain outstanding.

## Booking timing and visibility

- Passenger creates an immediate booking with `scheduled_at = NULL`; it remains eligible for the existing immediate dispatch flow.
- Passenger creates a scheduled booking at least 1 hour and no more than 30 days ahead; it is stored as pending.
- Reject scheduled times less than 1 hour ahead or more than 30 days ahead.
- Before the 30-minute dispatch window, an unrelated driver cannot read the scheduled booking through RLS.
- At exactly 30 minutes before pickup, an eligible local driver can read it.
- After the scheduled pickup time passes, a driver cannot submit an offer or accept the booking.
- Customer and assigned driver retain participant access to their booking.
- Inactive service areas do not accept new bookings or driver offers.

## Driver and vehicle readiness

- A driver with pending/rejected verification or no current approved licence cannot submit an offer.
- A driver cannot offer using another driver's vehicle.
- A vehicle that is pending/rejected, has expired/missing mandatory documents, or does not match the requested vehicle class cannot be used for an offer.
- Passenger acceptance rechecks the driver's current licence and the exact vehicle's approval/current documents under the booking lock.
- Race two drivers accepting/offering for one booking; only one valid acceptance may win.
- Verify lock ordering remains booking, driver, then vehicle/offer where applicable, and that failed attempts leave booking and availability unchanged.

## Vehicle classes

- motorcycle booking accepts motorcycle.
- van booking accepts van.
- truck booking accepts truck.
- car, economy car, comfort car and executive car bookings accept car.
- Unknown booking vehicle types must fail closed.

## Required isolated staging setup

1. Apply prerequisite migrations in timestamp order to an isolated TIMOVO staging database.
2. Deploy a staging frontend connected only to staging Auth/database.
3. Use separate passenger and driver identities with current and expired document fixtures.
4. Run the timing, RLS, offer and acceptance cases above.
5. Run concurrency tests with two sessions.
6. Confirm immediate bookings still work.
7. Request explicit production approval only after staging passes.

Do not use the live TIMOVO database or EquipMarket as a test environment. The current Cloudflare preview is visual-only because it points at live Supabase and blocks authentication/writes.


## Vehicle-detail edit and acceptance concurrency gate

Migration `202612100015_serialize_vehicle_detail_edits.sql` routes driver edits through `driver_update_vehicle_details(uuid,text,text,text,text)`. The browser must not update `public.vehicles` directly; authenticated UPDATE is revoked and the RPC locks the driver before the vehicle, matching offer acceptance and admin vehicle review.

Run these checks on an isolated database after applying migrations in timestamp order:

1. As an authenticated driver, call the RPC for an owned vehicle with valid non-empty details. Confirm the details change, the vehicle returns to `pending`, review metadata is cleared by the existing trigger, and the driver is taken offline.
2. Attempt direct `UPDATE public.vehicles` as `authenticated`; it must fail for lack of UPDATE privilege.
3. Attempt the RPC for another driver's vehicle; it must fail without changing either record.
4. Attempt the RPC with null/blank or overlength fields; it must fail without changing the vehicle.
5. Attempt an edit while that vehicle is assigned to an `accepted`, `arrived`, or `in_progress` booking; it must fail.
6. Run two concurrent sessions: session A accepts an offer for a vehicle while session B edits that same vehicle. Confirm there is no deadlock, and the outcome is serializable in effect: either acceptance wins and the active-trip edit is rejected, or the edit wins and acceptance sees the vehicle as pending and rejects the offer.
7. Run two concurrent sessions: admin vehicle review versus driver vehicle edit. Confirm both use driver-then-vehicle lock order and no deadlock occurs.

This migration and its frontend RPC call are branch-only. These cases have not yet been executed against PostgreSQL or Supabase; CI success for the Paystack workflow does not cover them.


## Focused PostgreSQL 17 fixture — scheduled dispatch and acceptance

A disposable CI fixture is defined in:
- `supabase/tests/scheduled_booking_setup.sql`
- `supabase/tests/scheduled_booking_bind_triggers.sql`
- `supabase/tests/scheduled_booking_test.sql`
- `.github/workflows/scheduled-bookings.yml`

It applies migration `202612100003_scheduled_bookings_foundation.sql` to a minimal PostgreSQL schema and models the existing booking/offer trigger bindings. The fixture currently exercises:
- Immediate bookings and the 1-hour / 30-day scheduled-booking boundaries.
- Rejection of inactive service locations.
- Driver RLS visibility at 31 minutes versus the 30-minute dispatch boundary.
- Rejection of early and expired offers.
- Driver approval, current licence, availability, vehicle ownership, vehicle approval, current-document, and vehicle-class checks.
- Fail-closed behavior for unknown vehicle classes.
- Passenger acceptance binding the exact driver and vehicle, agreeing the offered fare, taking the driver offline, rejecting competing offers, and refusing a second acceptance.

This fixture is intentionally **not** a full Supabase migration-chain integration test. It uses minimal tables and simplified boolean readiness helpers instead of real Auth, Storage, document rows, RLS policies on every related table, and the full existing trigger stack. A separate two-session CI race now verifies that two simultaneous passenger acceptance calls for one booking serialize correctly: exactly one succeeds, the other is rejected after it acquires the booking lock, and the two offers finish as one accepted/one rejected. Push run `48618124468` and PR run `48618124468` passed the scheduled-booking fixture including this race. Full Supabase staging remains mandatory before release. Acceptance-versus-vehicle-edit and admin-review-versus-driver-edit races are now covered by separate focused two-session PostgreSQL CI fixtures; see `docs/CONCURRENCY_TEST_RESULTS.md`.


## Scheduled passenger and driver reminder reliability — production

The scheduled participant reminder function is deployed to the production Supabase project. Its migrations are:

- `20261223141000_scheduled_trip_participant_reminders.sql`
- `20261223142000_lock_scheduled_trip_reminder_runs.sql`
- `20261223143000_improve_scheduled_reminder_reliability.sql`

The active cron job is `timovo-scheduled-trip-participant-reminders`, scheduled every minute. It sends separate in-app reminders to the passenger and assigned driver for accepted/arrived scheduled bookings, targeting approximately 24 hours, 1 hour and 15 minutes before pickup. Wider catch windows tolerate scheduler jitter. A transaction-scoped advisory lock prevents overlapping executions; notification-type and booking/recipient checks prevent repeat reminders. Pending, unassigned and unscheduled bookings are excluded. The function does not change booking status, assign drivers, or bypass market compliance gates.

A focused disposable PostgreSQL regression fixture is maintained in:

- `supabase/tests/scheduled_trip_reminders_setup.sql`
- `supabase/tests/scheduled_trip_reminders_test.sql`

The fixture executes the three production migration definitions in order, checks that all six passenger/driver notifications are inserted across the three reminder windows, checks that pending/unassigned/unscheduled bookings are excluded, and reruns the function to prove idempotency. It is wired into `.github/workflows/timovo-single-session-validation.yml`.

GitHub Actions push run `51270975089` passed, including the isolated reminder regression test, inline JavaScript parsing, Edge Function type checks, SQL parsing and isolated session-migration checks. Production cron execution was also observed succeeding on consecutive minute runs. The live project currently has no assigned or pending scheduled bookings, so there are no live reminder recipients to demonstrate; this is not a scheduler failure.
