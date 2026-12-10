# TIMOVO Assigned-Trip Cancellation, Reassignment and Vehicle-Substitution Safety Audit
Date: 2026-12-07

## Status

**READ-ONLY AUDIT + DESIGN REQUIREMENTS. NOT IMPLEMENTED.** This document records the current cancellation functions inspected in the live database and defines a safe future workflow. No production data, schema, function, policy or frontend code was changed.

## Verified current behaviour

The live database contains these assigned/pending cancellation functions:

- `customer_cancel_pending_booking(p_booking_id, p_reason)`: customer-owned pending booking with no assigned driver can be cancelled.
- `customer_cancel_assigned_booking(p_booking_id, p_reason)`: customer-owned booking can be cancelled when a driver is assigned and status is `accepted` or `arrived`.
- `driver_cancel_assigned_booking(p_booking_id, p_reason)`: assigned driver can cancel when status is `accepted` or `arrived`.

All three require a reason between 5 and 300 characters, lock the booking row, set status to `cancelled`, record `cancelled_at`, `cancelled_by` and `cancellation_reason`, and reject pending offers for the booking.

The cancellation functions inspected do not implement reassignment. The assigned cancellation functions do not restore driver availability. The booking status-change notification trigger sends cancellation notifications to the customer and, if assigned, the driver. A separate trigger clears trip location rows when the booking leaves active trip states.

The inspected offer-acceptance function sets the accepted driver's `is_available` to false. The cancellation functions do not set it back to true. This avoids blindly marking a driver online, but means availability restoration needs an explicit safe lifecycle.

The inspected booking columns include customer, driver, service, location, status, cancellation fields and agreed fare. There is currently no vehicle ID, reassignment state or assignment-history reference on the booking.

No dedicated reassignment function was present among the cancellation/booking/offer functions returned by the live function-name inspection. This is a bounded finding, not proof that no external operational workaround exists.

## Safety implications

1. Current cancellation ends the booking rather than releasing the assignment for a new driver.
2. A passenger who still needs a ride may have to create another booking; the old booking and its offers are cancelled.
3. Driver availability remains false after acceptance/cancellation unless another authorized workflow changes it. Do not auto-set availability true: the driver may have gone offline, become unavailable, or lack an eligible approved vehicle.
4. Vehicle substitution is not represented as a controlled booking action in the inspected schema/functions.
5. The future exact-vehicle binding must be integrated with reassignment and substitution; a replacement driver or vehicle must never be silently displayed as the originally accepted one.
6. Cancellation after a trip has started is not supported by these two assigned-cancellation functions. Emergency/incident handling needs a separate operational workflow, not a relaxed status check.

## Target workflow

### A. Customer cancels before trip start

- Permit only the authenticated booking owner.
- Allow cancellation only in explicitly supported pre-start states.
- Lock the booking and validate its current assignment/status.
- Persist reason, actor and timestamp, and append an immutable event to assignment history.
- Reject outstanding offers and prevent late offer acceptance.
- Notify both parties.
- Apply payment/refund rules through the canonical payment lifecycle; do not assume cancellation means no charge or automatic refund.
- Clear or expire location sharing and trip communication access according to retention policy.

### B. Driver cancels before trip start

- Permit only the driver currently assigned to that booking.
- Require a bounded reason and record it in immutable assignment history.
- Remove the driver's authority to publish/read trip-specific location and chat for that booking after the cancellation transaction.
- Notify the passenger immediately and explain that the assigned driver has cancelled.
- Ask the passenger whether they want to request another driver or cancel the booking. Do not silently re-dispatch.
- If the passenger chooses another driver, transition the same booking through a dedicated server-side re-dispatch workflow, preserving an audit trail and re-running service-city, driver, vehicle, fare and payment eligibility checks.
- Do not automatically set the cancelling driver online. Availability restoration must be an explicit driver action that rechecks current verification, vehicle approval, service area and availability constraints.

### C. Controlled re-dispatch

Use a dedicated transactional RPC/state machine, not direct client updates.

- Require an authenticated passenger decision to continue seeking a replacement.
- Lock the booking first, then validate its current state and payment state.
- Close the old assignment and append an immutable assignment-history event.
- Clear the current driver and exact vehicle binding only as part of the approved re-dispatch transition.
- Reject all stale offers from the previous assignment cycle and use an assignment generation/round identifier so delayed requests cannot be accepted.
- Return the booking to a clearly defined offer-seeking state only after all checks pass.
- New drivers submit their own fares; the passenger chooses and accepts. The passenger must not submit a fare offer.
- Acceptance must lock and revalidate booking, offer, driver and the exact approved vehicle, then bind that vehicle to the booking.
- Preserve the fare agreed for the new accepted offer. Do not silently carry over an old driver's fare.
- Enforce idempotency and concurrency so two offers cannot win and a late old offer cannot overwrite a new assignment.
- Notify the passenger when a replacement offer arrives and when a new driver/vehicle is accepted.

### D. Vehicle substitution after driver acceptance

- Treat a vehicle change as a safety-critical assignment change, not a simple profile edit.
- Require the replacement vehicle to be registered to/controlled by the assigned driver and currently approved for the requested service.
- Block changes after trip start unless a dedicated emergency process is designed and tested.
- Notify the passenger with the replacement vehicle's photo, colour, type, make/model and plate.
- Require explicit passenger confirmation before pickup. If the passenger declines or does not confirm within a defined safe policy window, allow cancellation/support escalation rather than silently proceeding.
- Write old and new vehicle IDs, actor, reason, timestamps and passenger decision to immutable history.
- Keep the original vehicle snapshot for audit; never overwrite history.
- Prevent concurrent vehicle edits or substitution races using row locks and version checks.

### E. Emergency and in-progress trips

- Do not reuse pre-start cancellation functions for an in-progress trip.
- Provide a separate incident/emergency workflow with immediate passenger support contact, location-sharing policy, audit events and controlled trip termination.
- Any emergency vehicle change must require human support review and passenger notification; do not represent it as an ordinary substitution.
- Define how payment, partial fare, refunds, driver safety and incident evidence are handled before implementation.

## Data and server-side design requirements

Future schema design should consider:
- immutable `booking_assignment_events` / assignment history;
- assignment generation or round ID;
- explicit reassignment-request state and passenger decision timestamp;
- exact booking vehicle ID and accepted-offer vehicle ID;
- immutable accepted driver/vehicle/fare snapshots for audit;
- vehicle substitution events with passenger confirmation;
- idempotency keys for cancellation and re-dispatch operations.

All state transitions must be implemented in SECURITY DEFINER functions with an empty/locked search path, explicit authorization checks, consistent row-lock ordering, and minimal grants. Client-side status changes are not authoritative. RLS and RPC checks must prevent cross-customer, cross-driver and stale-offer access.

Do not delete assignment history or overwrite prior assignment facts. Notifications should be emitted from committed state changes, with retry-safe delivery where possible.

## Required tests before rollout

- A passenger cannot cancel another customer's booking.
- A driver cannot cancel another driver's assignment.
- Cancellation is rejected after trip start by the pre-start functions.
- Duplicate cancellation requests are idempotent and do not create conflicting events.
- Late offers from a cancelled/reassigned round cannot be accepted.
- Only the passenger can authorize re-dispatch.
- Two concurrent acceptances cannot assign two drivers.
- The new fare is the selected replacement driver's fare and is explicitly accepted by the passenger.
- A replacement driver must be verified, available, in the active service city and have an approved eligible vehicle.
- A vehicle cannot be substituted by direct client update.
- Passenger confirmation is required before a non-emergency replacement vehicle proceeds.
- Old trip location/chat access is revoked when an assignment ends.
- Cancellation/reassignment payment and refund behaviour matches the canonical payment state.
- Driver availability is never restored automatically without a fresh eligibility check and driver intent.

## Dependencies and rollout gates

This work depends on:
1. exact vehicle approval and booking-to-vehicle binding blueprint;
2. payment reservation/finalization hardening and an authoritative payment/refund state;
3. verified database and Storage backup plus successful restore rehearsal;
4. recovered/reviewed migration provenance and disposable staging environment;
5. real-device testing and defined customer-support/emergency operations.

**Do not apply a production migration or deploy reassignment/substitution logic until these gates pass.**

## Final status

**AUDIT COMPLETE; IMPLEMENTATION NOT STARTED.** The live cancellation functions were read only. No production changes were made.
