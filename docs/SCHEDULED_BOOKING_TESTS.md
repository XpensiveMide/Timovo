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
