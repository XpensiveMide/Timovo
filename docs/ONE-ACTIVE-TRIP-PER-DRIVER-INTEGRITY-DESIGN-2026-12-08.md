# One-Active-Trip-Per-Driver Integrity Design
Date: 2026-12-08
Repository: XpensiveMide/Timovo
Target branch: feature/timovo-live-trip-map
Status: Read-only design; NOT applied to production.

## Executive summary

TIMOVO must enforce a hard database invariant that a driver can have no more than one active booking at a time. Hiding the availability toggle or disabling an accept button is not sufficient: two customers can race, clients can retry, and multiple sessions can act concurrently.

The live schema inspection found that `public.bookings` has `driver_id` and `status`, with statuses used by the assigned-driver details RPC of `accepted`, `arrived`, and `in_progress`. The current offer-acceptance RPC locks the selected booking and driver rows, then assigns the driver. It does not check for another active booking belonging to that driver. The availability RPC also does not check for an active booking.

The only aggregate booking status/state row returned by the read-only audit was one `pending` booking and no active booking rows at the time of inspection. No customer or driver identifiers or booking contents were retrieved.

## Verified current-state findings

- `public.bookings` includes `id`, `customer_id`, `driver_id`, `status`, `state`, `city`, `created_at`, and trip lifecycle timestamps.
- Existing booking indexes include primary key, customer/created time, driver_id, city/status/created time, and cancellation actor. No unique partial index limits active bookings per driver.
- `customer_accept_driver_offer(p_offer_id uuid)` locks the selected booking, driver and offer. It checks driver approval, availability, service area, booking pending state and offer pending state. It does not check whether that driver already has another active booking.
- The acceptance RPC marks the selected booking `accepted`, sets driver availability false, and rejects other pending offers for that driver.
- `driver_set_availability(true)` checks driver approval, registered vehicle, arrangement and active service city, but does not check for an active booking.
- The assigned-driver details RPC recognizes `accepted`, `arrived`, and `in_progress` as active trip states. These are the initial candidate active statuses for the invariant and must be reconciled with every booking transition RPC before implementation.
- Existing RLS permits relevant booking participants to read bookings and eligible local drivers to see pending bookings. RLS is not a substitute for the database invariant.

## Required invariant

At most one row per driver may have a non-null `driver_id` and a status in the canonical active-trip set. Initially observed active statuses are:

- `accepted`
- `arrived`
- `in_progress`

Before implementation, inspect every booking transition, cancellation, completion, admin override, and scheduled cleanup function to confirm there are no additional active aliases (for example `driver_arrived`, `started`, or legacy values). Use one canonical status set consistently across the index, RPC checks, UI and tests.

## Proposed database enforcement

After a read-only duplicate scan and status reconciliation, add a unique partial index conceptually equivalent to:

```sql
create unique index bookings_one_active_trip_per_driver_uidx
on public.bookings (driver_id)
where driver_id is not null
  and status in ('accepted', 'arrived', 'in_progress');
```

This is a design example only. Do not run it until:
1. all lifecycle status values have been inventoried;
2. duplicate active assignments have been checked and safely resolved;
3. a verified database backup and restore rehearsal exist;
4. the original migration history/source has been recovered and reconciled;
5. the migration is reviewed and tested against a staging copy.

The unique index is the final concurrency barrier: even if two independent transactions race, PostgreSQL will reject the second conflicting active assignment. A friendly error should be returned to the losing caller.

## RPC changes required

### Offer acceptance

Within `customer_accept_driver_offer`:
1. Authenticate the customer and validate ownership of the pending booking.
2. Lock the booking, driver and offer in a consistent documented lock order.
3. Confirm the offer is pending and still belongs to the selected booking and driver.
4. Confirm the driver is approved, available, not restricted, in the correct active service area, and has an approved eligible vehicle bound to the offer.
5. Check for any other active booking for the driver.
6. Assign driver, exact vehicle and agreed fare in one transaction.
7. Let the unique partial index arbitrate concurrent acceptance races; catch unique_violation and return a safe “driver is no longer available” result without leaving partial changes.
8. Mark competing offers rejected and set driver unavailable only after successful assignment.

Do not rely solely on a pre-check: it can race. The unique index is mandatory.

### Availability

Within `driver_set_availability(true)`:
- Refuse to set a driver online if an active booking already exists.
- The availability UI must show a clear reason and direct the driver to the active trip.
- A driver must not be able to force availability true via direct table update; preserve/strengthen the protected-RPC and RLS boundary.

### Completion and cancellation

- Completion and valid cancellation must move the booking out of the canonical active status set transactionally.
- Only then may the driver become eligible to go online again, and the default should remain offline until the driver explicitly opts in.
- Do not automatically set a driver online after a trip.
- An active trip must not be released by an arbitrary client update or an unverified admin action.

## Concurrency and recovery behaviour

- Two customers accept two offers for the same driver at the same time: exactly one succeeds; the other receives a safe unavailable response.
- A client retries the same acceptance: idempotent response for the same accepted booking where safe; never creates a second active trip.
- Driver has two browser/device sessions: database invariant still holds.
- Network drops after commit: re-fetch canonical booking state; do not blindly submit a new acceptance.
- If an active booking is found during repair, do not automatically cancel it or assign another driver. Escalate for an audited, human-reviewed resolution.
- Preserve historical completed/cancelled bookings; do not rewrite old booking history to make the index pass.

## Test plan

1. One driver, one offer, one booking: acceptance succeeds.
2. One driver, two bookings, two simultaneous acceptance transactions: one succeeds and one is rejected; exactly one active booking remains.
3. Same customer double taps / retries: no duplicate active trip.
4. Different customers concurrently accept offers for the same driver: only one assignment succeeds.
5. Driver attempts to go online while an active trip exists: rejected.
6. Driver attempts direct availability update: blocked by the existing protected write boundary.
7. Driver completes trip: booking exits active set; driver remains offline until explicit opt-in.
8. Customer cancellation before assignment: no active driver reservation is created.
9. Valid post-assignment cancellation: booking exits active set only through authorized lifecycle RPC.
10. Admin repair/override: requires authorization, reason, audit event, and must not silently violate the invariant.
11. Existing historical rows: completed/cancelled records remain unchanged.
12. Unique-index violation is translated to a safe user-facing message, not a raw database error.

## Rollout and rollback

- First recover and verify the full database migration source and backups; Phase 0 remains blocked.
- Apply to a staging clone, run all lifecycle and concurrency tests, and inspect query plans.
- Deploy database enforcement before enabling any client-side dispatch changes.
- Roll out RPC/UI changes in a controlled feature-branch review and production maintenance window.
- Monitor unique-index conflicts and dispatch failure rates.
- Rollback must not simply drop the invariant while dispatch remains enabled. If an application rollback is needed, disable new dispatch/availability first, preserve existing active trips, then restore the prior RPC implementation under an explicit incident plan.

## Release gate

**NO-GO for public dispatch** until the unique database invariant, RPC handling, active-state lifecycle audit, and concurrency tests pass on a restored staging copy. Phase 0 backup and migration provenance must be satisfied before any production migration.

## Scope and safety statement

This report is a design document based on read-only schema/function inspection. No SQL migration was applied. No booking, driver, customer, account, payment, Storage object, Auth setting, Cloudflare configuration, or production deployment was changed.
