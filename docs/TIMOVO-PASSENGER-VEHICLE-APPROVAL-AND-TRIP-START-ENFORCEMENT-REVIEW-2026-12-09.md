# TIMOVO — Passenger Vehicle Approval Gate and Trip-Start Enforcement Review

**Date:** 2026-12-09  
**Repository:** `XpensiveMide/Timovo`  
**Branch:** `feature/timovo-live-trip-map`  
**Scope:** Read-only review of the feature-branch `index.html` and live PostgreSQL trip-status RPC. No source files, database objects, rows, or deployments were changed in this review.

## Executive finding

The driver UI exposes a `Start trip` action when a booking is in `arrived` status. The action calls `driver_update_trip_status(p_booking_id, 'in_progress')`. The live RPC verifies the authenticated driver owns the booking and that its current status is `arrived`, then changes the status to `in_progress`.

The RPC does not check a booking-bound vehicle assignment or a passenger's explicit approval of the vehicle. The reviewed passenger UI renders driver/vehicle details, but the displayed vehicle is sourced from the latest vehicle record for the driver, and the inspected flow does not record a passenger accept/reject response.

Therefore the intended safety rule — passenger sees and approves the exact vehicle assigned to this booking before the trip starts — is not enforced by the current backend transition.

## Evidence reviewed

### 1. Driver frontend

In the feature branch's `index.html`, the driver active-trip UI:
- shows the `I've arrived at pickup` action for accepted trips;
- shows the `Start trip` action for arrived trips;
- calls `db.rpc("driver_update_trip_status", { p_booking_id: trip.id, p_next_status: next })` for the transition;
- refreshes the driver's active trips and booking list after a successful RPC response.

### 2. Backend trip-status RPC

The live `public.driver_update_trip_status(p_booking_id uuid, p_next_status text)` function:
- requires a signed-in user;
- allows only `arrived`, `in_progress`, or `completed` as requested next statuses;
- locks the booking row;
- verifies `booking.driver_id = auth.uid()`;
- enforces `accepted → arrived → in_progress → completed` status order;
- writes `trip_started_at` when changing to `in_progress`.

It does not query a booking vehicle assignment, vehicle inspection/approval, passenger confirmation record, or confirmation timestamp before allowing `in_progress`.

### 3. Passenger-facing identity display

The feature-branch frontend calls `customer_get_assigned_driver_details` and renders the driver's name, vehicle make/model/type and plate number. That RPC selects the most recently created vehicle belonging to the assigned driver rather than a vehicle ID stored on the booking.

The reviewed display is informational. It does not present an explicit vehicle accept/reject gate or persist a passenger confirmation decision.

## Risk and impact

A driver can satisfy the current backend's identity and status checks and start the trip without a recorded passenger decision confirming that the arriving vehicle matches the vehicle assigned to the booking.

This is a control gap, not evidence that an incident has occurred. It is particularly important because a passenger needs to identify the arriving vehicle before entering it.

## Required target contract

The backend, not just a frontend button, must enforce this invariant:

**A booking cannot transition to `in_progress` unless its exact assigned vehicle is eligible and the authenticated passenger has explicitly confirmed that vehicle for that booking.**

Required sequence:
1. Driver is assigned to booking.
2. A specific eligible vehicle belonging to that driver is assigned to the booking.
3. Passenger receives authorized vehicle identity details: vehicle type, make/model, colour, plate and suitable vehicle photo.
4. Passenger explicitly accepts or rejects the displayed vehicle.
5. Backend records passenger identity, booking, vehicle ID, immutable identity snapshot, decision and timestamp.
6. Driver may mark arrival.
7. The trip-start RPC locks the booking and verifies the assigned vehicle remains eligible and that the passenger's confirmation matches the current vehicle assignment.
8. Only then may the trip transition to `in_progress`.

If the vehicle changes after confirmation, the old confirmation must be invalidated. A new vehicle must be presented and accepted before trip start. A rejected vehicle must lead to a defined reassignment or cancellation/support path.

## Authorization requirements

- Passenger confirmation must require `auth.uid() = bookings.customer_id`.
- Driver trip-start must require `auth.uid() = bookings.driver_id`.
- Vehicle assignment must verify the vehicle belongs to the assigned driver and is currently eligible.
- A caller-supplied booking ID, vehicle ID, or boolean such as `confirmed=true` must never be trusted without database-side ownership and state validation.
- Keep the status transition and confirmation check in one transaction with row locking to prevent a vehicle-change race.
- Preserve an audit trail of vehicle substitutions and passenger decisions.

## Isolated regression tests

| Scenario | Expected result |
|---|---|
| Passenger has not responded to vehicle identity | Driver cannot start trip |
| Passenger rejects the vehicle | Driver cannot start trip |
| Passenger approves the currently assigned vehicle | Start may proceed if all other checks pass |
| Vehicle is changed after approval | Prior approval invalidated; start blocked |
| Vehicle is suspended or fails eligibility | Start blocked |
| Driver tries to start another driver's booking | Denied |
| Passenger tries to approve another customer's booking | Denied |
| Passenger approval references a different vehicle ID | Denied |
| Two concurrent vehicle-change/start requests | Locking preserves a single valid outcome |
| Trip reaches completed | Vehicle and approval audit history remains available under retention policy |

## Rollout boundary

- This is a read-only source and database review.
- No source or database modifications were made.
- No deployment was triggered.
- The existing production and feature branch behavior should not be described as satisfying passenger vehicle approval.
- Do not patch the live RPC until a restorable backup and isolated test database are available.

## Next recommended work

Prepare one coordinated implementation proposal covering the booking-bound vehicle foreign key, vehicle eligibility fields, passenger confirmation record, authorized passenger RPC, and a revised trip-start RPC. Then add automated regression tests for the full state machine. Keep this as a feature-branch proposal until the recovery workspace has a verified restorable backup and an isolated environment.
