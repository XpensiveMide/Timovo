# TIMOVO Dispatch and Live Pilot Readiness Snapshot — 2026-12-10

## Scope and safety
Read-only inspection of operational counts in the live Supabase project and the feature-branch frontend. No records were edited, no driver was contacted, no booking was changed, no offer was created, and no deployment or payment was initiated.

## Verified live operational snapshot
The live database currently reports:
- 1 booking, status `pending`.
- 1 driver record, verification status `approved`, availability `false`.
- 0 driver offers.
- 25 active service-city rows out of 37 total rows.

This is an important distinction: an approved driver record is not the same as an available driver, and active city configuration is not proof that dispatch, support, driver supply, insurance, or local operations are ready in those cities.

## What this means for the pilot
The current live data does not demonstrate an operationally ready ride marketplace:
1. The only driver is not marked available.
2. There are no driver offers in the database.
3. The only booking remains pending.
4. The service-city table contains configured active rows, but city-level launch readiness has not been evidenced by verified driver supply and support coverage.

Do not advertise these 25 active city rows as 25 cities currently served. Do not claim that a passenger can reliably get a driver merely because a city is active in configuration.

## Safe activation gates
Before a city is marked operational:
- At least one locally verified, approved driver must have a verified reachable phone and a valid approved vehicle arrangement.
- Driver availability must be an explicit opt-in, accurately expire or go offline, and be enforced by dispatch.
- A real test booking must be offered to an eligible driver, accepted, and completed in a controlled test environment.
- Fare agreement, cancellation, arrival, trip start/completion, customer messaging and location-sharing permissions must be tested end-to-end.
- Passenger vehicle identity must be bound to the specific booking and approved by the passenger before pickup; a generic “latest vehicle” lookup is not sufficient.
- Local emergency escalation, customer support ownership, driver conduct rules, incident handling, and payment/refund procedures must be staffed and documented.
- The city should only be shown as live after supply and service checks pass, not merely because `service_cities.is_active` is true.

## Immediate engineering priorities
1. Complete a restorable backup and prove restoration before schema or permission changes.
2. Build an isolated test environment; do not test dispatch using the one live pending booking.
3. Review driver availability expiry, location freshness, eligibility checks, and dispatch matching as one connected control.
4. Bind vehicle evidence and passenger approval to the booking, not to whichever vehicle record happens to be newest.
5. Add operational readiness states distinct from city configuration: planned, recruiting, pilot, live, paused.
6. Add monitoring for pending bookings without offers, available drivers without fresh locations, and bookings stuck in a lifecycle state.

## Honest public-facing status
Until these gates pass, describe TIMOVO as preparing its pilot and inviting driver/passenger interest. Avoid saying that nationwide rides are already available or that all configured cities are operational.

## Explicit non-actions
No live data mutation, no driver availability toggle, no booking or offer change, no schema migration, no policy change, no payment request, no Edge Function deployment, and no production deployment occurred.
