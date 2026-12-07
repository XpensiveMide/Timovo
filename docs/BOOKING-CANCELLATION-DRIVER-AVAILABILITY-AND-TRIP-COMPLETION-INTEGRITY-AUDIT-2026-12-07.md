# TIMOVO — booking cancellation, driver availability and trip-completion integrity audit

**Date:** 7 December 2026  
**Scope:** Read-only review of live booking/driver/offer/location schema, cancellation and trip-state RPCs, triggers, RLS, and the feature-branch customer/driver trip UI.  
**Status:** Audit only. No trip, driver, customer, booking, location, database, deployment or production settings were changed.

## Executive decision

**NO-GO for public launch until driver availability is made mutually exclusive with active trips and lifecycle concurrency is tested.**

The core trip progression is protected by server-side row locks and an explicit state sequence. Both customers and drivers can cancel assigned trips before pickup departure, and location rows are automatically deleted when a booking leaves the active states. Driver availability is deliberately not switched back on automatically after a trip, which is a good safety choice.

However, the live `driver_set_availability(true)` RPC checks approval, vehicle arrangement, registered vehicle and active service city, but it does **not** check whether the driver already has an accepted, arrived or in-progress booking. This can allow a driver to go online during an active trip and submit offers for another passenger. The offer-validation and offer-acceptance paths check availability but do not independently enforce a one-active-trip-per-driver invariant.

## 1. Trip state progression

The live `driver_update_trip_status` RPC:
- requires the signed-in user to be the assigned driver;
- locks the booking row;
- allows only accepted → arrived → in_progress → completed;
- records arrival, start and completion timestamps;
- rejects invalid or out-of-order transitions.

This is a strong foundation. It prevents a driver from completing a trip that has not started through this RPC.

The current RPC does not write a separate immutable trip-event history, and no event timeline table was found in the inspected schema. The booking row stores current state and milestone timestamps, but a durable history of every transition and actor is still needed for disputes and investigations.

## 2. Cancellation controls

The live database provides:
- `customer_cancel_pending_booking`: customer can cancel only their own unassigned pending booking;
- `customer_cancel_assigned_booking`: customer can cancel their own assigned booking while accepted or arrived;
- `driver_cancel_assigned_booking`: assigned driver can cancel only their own accepted or arrived booking.

Each requires a reason between 5 and 300 characters, locks the booking row, records cancellation time, actor and reason, and rejects pending offers for that booking.

**Positive:** customers and drivers both have a pre-trip cancellation path, and the database prevents cancellation after the trip reaches in_progress through these ordinary cancellation RPCs.

**Gap:** cancellation reasons are stored on the mutable booking record, not in an append-only event history. There is no distinct safety-exit state for an urgent threat or violence report. Ordinary cancellation must not be the only escape route when someone is in danger.

## 3. Critical driver availability gap

The live `driver_set_availability(true)` function verifies:
- approved driver status;
- an eligible vehicle arrangement;
- at least one registered vehicle;
- active service city.

It does not query for an existing booking in accepted, arrived or in_progress state. It can therefore set `is_available=true` while an active trip is still assigned to that driver.

Both `validate_driver_offer()` and `customer_accept_driver_offer()` check that the driver is approved and currently available, and they verify the booking city. Neither function checks for another active booking assigned to the driver.

**Practical risk:** a driver could be carrying one passenger and become eligible to offer on another customer's booking. If that second offer is accepted, the driver may have overlapping assignments. That creates passenger safety, pickup reliability, location-sharing and payment-dispute risks.

**Required P0 fix:** enforce a database-level one-active-trip-per-driver invariant across availability changes, offer creation and offer acceptance. It must be concurrency-safe, not merely a frontend button disable or a non-locking `EXISTS` check. Use one consistent driver-scoped serialization/locking strategy across all paths; review lock order carefully to avoid deadlocks. Add a partial unique index or equivalent authoritative constraint where the data model permits it.

## 4. Driver availability after completion or cancellation

When an offer is accepted, `customer_accept_driver_offer` sets the winning driver's `is_available=false`. The cancellation RPCs do not automatically set the driver online again. The completion RPC also does not automatically set the driver online again.

This conservative behavior is appropriate: TIMOVO should not silently mark a driver available after a cancellation or completed trip. The driver should choose when to return online.

But this safety depends on the active-trip exclusion rule above. Since the current availability RPC allows manual reactivation during an active trip, the intended one-trip-at-a-time behavior is not fully enforced.

## 5. Offer lifecycle and expiry

Offer insertion is protected by `validate_driver_offer()`, which locks the booking and driver, checks the driver is approved and available, verifies operating area and active city, and requires the booking to remain pending. The trigger forces the new offer status to pending.

Acceptance locks the booking, driver and selected offer, then accepts one offer and rejects competing pending offers for that booking. This reduces conflicting acceptances.

No offer-expiry/timeout RPC, scheduled cleanup function or automatic expiry job was found in the inspected public functions. Pending offers can remain pending until a customer accepts/cancels or another workflow changes them. There is also no explicit server-enforced maximum age on an offer at acceptance.

**Required:** define a clear offer lifetime and expire offers server-side. Acceptance must reject expired offers even if the browser still displays them. Use a scheduled job or durable queue with a tested retry policy; do not rely on a browser timer.

## 6. Location cleanup

A booking trigger runs after status updates. `clear_completed_trip_location()` deletes the driver's location row whenever the new booking status is not accepted, arrived or in_progress. This includes completed and cancelled bookings.

The customer location RLS policy exposes a driver's location only when the row matches the assigned booking/customer and the booking is active. Drivers can delete their own location rows. The driver dashboard also attempts to clean up stale own location rows when it loads.

**Positive:** database-trigger cleanup is more reliable than relying only on the browser closing a page.

**Limit:** the trigger removes the latest location row but does not prove that the browser's geolocation watch or Realtime subscription was stopped. A stale browser tab may continue attempting writes; the location write trigger should reject them after the booking is no longer active. There is no verified background location service or guaranteed iOS/Android background tracking.

## 7. Frontend behavior and recovery

The customer and driver screens call the server-side cancellation and status RPCs, disable the clicked action while the request is in flight, show an error if the RPC fails, and reload booking/trip state after success.

The UI does not provide proof of:
- a server-side offer expiry countdown;
- reliable automatic refresh/reconciliation after a network interruption;
- an explicit urgent safety-exit workflow;
- a durable trip event timeline;
- automatic background location operation.

A failed request can leave the user uncertain whether the server committed before the response was lost. The UI should refresh the canonical booking state before allowing a retry or showing a final success message.

## 8. Required P0 tests

1. A driver with an accepted booking cannot go online.
2. A driver with an arrived booking cannot go online.
3. A driver with an in-progress booking cannot go online.
4. Two customers cannot obtain accepted active bookings for the same driver concurrently.
5. Simultaneous availability-on and offer acceptance cannot create overlapping trips.
6. An expired offer cannot be accepted, even if a stale browser still displays it.
7. Customer and driver cancellation race safely with offer acceptance; exactly one terminal outcome wins.
8. Neither party can ordinarily cancel after the trip has started.
9. Completion and cancellation delete the location row in the same committed transaction.
10. A stale browser location update after cancellation/completion is rejected.
11. Driver remains offline after cancellation/completion until they deliberately choose to go online.
12. Network loss during cancellation/completion is reconciled by reading the canonical booking state before retry.
13. Urgent safety exit preserves incident evidence, prevents unsafe reassignment and routes to a real staffed response process when that service exists.
14. Trip state events and actor/reason are durably recorded and cannot be silently edited by ordinary users.

## 9. Safe implementation order

1. Add a concurrency-safe one-active-trip-per-driver invariant and test simultaneous calls.
2. Add server-enforced offer expiry and stale-offer rejection.
3. Add append-only trip lifecycle events.
4. Add a distinct passenger/driver safety-exit workflow and incident handling.
5. Improve client reconciliation after timeouts, reconnects and uncertain RPC outcomes.
6. Test location cleanup and rejection on real iOS Safari and Android Chrome devices.
7. Run cancellation/acceptance/availability concurrency tests in isolated staging before production migration.

## Release decision

**NO-GO.** Trip status transitions and pre-trip cancellation have meaningful server-side protections, and location rows are deleted when trips end. But a driver can currently turn availability back on while already assigned to an active trip, and offer eligibility does not independently enforce a one-active-trip limit. Offer expiry, append-only trip history and an urgent safety exit also remain incomplete.

No production writes, schema changes, driver availability changes, trip cancellations, location changes or deployments were performed.
