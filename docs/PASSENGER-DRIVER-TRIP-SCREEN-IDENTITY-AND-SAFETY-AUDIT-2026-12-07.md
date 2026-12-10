# TIMOVO — passenger and driver trip-screen safety and identity audit

**Date:** 7 December 2026  
**Scope:** Static source inspection of `index.html` on `feature/timovo-live-trip-map`, with previously recorded live-schema findings cross-checked.  
**Status:** Audit and remediation recommendations only. No production changes, database writes, live trips, account changes, or device tests.

## Executive summary

The app has useful trip screens: passengers see booking progress, agreed fare, optional driver location, chat, a driver contact link, and cancellation/report controls. Drivers see assigned trip routes, location-sharing controls, cancellation, and status progression.

The most important user-facing gap is vehicle identity. The passenger identity card currently shows driver name, make, model, vehicle type and plate, but it does not show vehicle colour. Prior live-schema and RPC audits found no vehicle colour field or immutable vehicle-to-booking binding; the identity RPC chooses the driver's latest vehicle rather than a booking-specific approved vehicle. This means the screen cannot yet guarantee that the displayed car is the exact car assigned to that booking.

A second important issue is misleading safety-report wording: after a report row is inserted, the UI says TIMOVO's team has been notified. The audited backend path only records the report; no staffed alert/acknowledgement path has been verified. This wording must not ship.

## Findings

### 1. Passenger vehicle identity is incomplete and not immutable — release blocker

The passenger calls `customer_get_assigned_driver_details` and displays:
- verified-driver status and driver name;
- vehicle make, model and type;
- plate number (or “Not provided”);
- a telephone link when a driver phone is returned.

It does not display vehicle colour. Earlier schema/RPC inspection found that `vehicles` has no colour or approval lifecycle field, and `bookings` / `driver_offers` do not bind an exact `vehicle_id`. The RPC uses the driver's latest vehicle record, not an immutable vehicle snapshot for the accepted booking.

**Risk:** a driver could add or change a vehicle after acceptance and the passenger could see a different vehicle from the one physically arriving. A plate marked “Not provided” is not an acceptable identity state for dispatch.

**Required design:** approve each vehicle separately; capture make, model, type, colour, plate, evidence and approval status; bind the exact approved vehicle to the offer/booking under server-side checks; store an immutable trip snapshot; require passenger consent and a controlled re-verification flow for any substitution. Do not mark a vehicle match as verified until these checks pass.

### 2. Driver active-trip card lacks a vehicle identity confirmation panel

The driver active-trip query selects booking ID, service, pickup, destination, city, state, status and trip timestamps. It does not load a booking-bound vehicle snapshot or show a “this is the vehicle assigned to this passenger” confirmation.

**Risk:** drivers do not have a clear screen to verify that they are using the exact approved vehicle attached to the accepted trip. The UI also cannot help prevent a last-minute vehicle swap.

**Required design:** show the assigned approved vehicle and a pre-pickup identity checklist to the driver, with a blocked/exception state if vehicle data is missing, suspended, or mismatched. Any substitution must be recorded and approved before the passenger is told to board.

### 3. Safety report success text overstates human notification — release blocker

Both passenger and driver trip screens submit `submit_trip_safety_report`. On successful row insertion, the UI states: “TIMOVO's team has been notified.” Prior backend audit found the RPC inserts a report but does not prove that a human safety operator was alerted, received it, or acknowledged it.

**Risk:** a passenger or driver may wait for help that has not actually been dispatched.

**Required design:** until an alerting service and staffed response process exist, use truthful wording such as “Your report has been recorded. This is not an emergency response service. If you are in immediate danger, call 112.” Once staffed alerting exists, only say an operator was notified after a delivery acknowledgement is recorded. Keep emergency dialler guidance distinct from in-app reports.

### 4. Safety reports are presented as “confidential” without a clear response expectation

The UI button says “Submit confidential report” and asks whether to send it to the safety team. It does not explain expected response time, whether the report is monitored in real time, what happens next, or how the user should act if the situation is urgent.

**Required design:** provide a clear privacy notice, response expectation, report reference, and explicit statement that reports are not monitored for immediate rescue unless a staffed live-response system is actually operating. Never imply emergency dispatch.

### 5. Trip status actions need stronger recovery and confirmation semantics

Driver status transitions are correctly sent to the server RPC, and the button is disabled while the request is pending. However, an uncertain network response can still leave the driver unsure whether the transition was committed. The current handler displays a failure message and re-enables the action without first re-reading canonical booking state.

**Required design:** after timeout/network interruption, fetch the booking's canonical status before offering a retry. Display a “checking trip status” state. Keep transitions server-authoritative and idempotent. For “Start trip” and “Complete trip”, add clear confirmation/context so the driver does not tap the wrong stage. Never infer success solely from a client timeout or local state.

### 6. Cancellation controls do not distinguish ordinary cancellation from safety exit

Passenger and driver screens provide ordinary cancellation for pending/accepted/arrived trips. The controls ask for a reason and confirmation, which is useful. However, they do not expose the separately designed safety-exit path for threats, harassment, violence, identity mismatch or unsafe vehicle condition.

**Required design:** keep ordinary cancellation and urgent safety exit separate. Safety exit should freeze automatic reassignment, preserve evidence, show safe next steps and trigger a real monitored response only if such operations exist. Do not require a person in immediate danger to navigate an ordinary cancellation flow or confront the other participant.

### 7. Passenger and driver trip screens do not provide a robust stale-data banner

Passenger location text includes a timestamp and warns when the location is older than 30 seconds. The driver card shows the last saved update time. But there is no consistent page-level connection state or stale booking-state warning in these screens, and earlier source inspection found no online/offline or visibility-resume handler.

**Required design:** visibly distinguish “sharing active”, “last location received”, “location delayed”, “sharing stopped”, “connection lost” and “trip status refreshing”. On resume/reconnect, reload canonical booking, assignment, payment and location state before allowing a risky action.

### 8. Location sharing must not be mistaken for guaranteed tracking

The driver UI says location sharing is optional and instructs the driver to keep the page open. This is appropriately cautious. It still depends on browser foreground geolocation and network writes; background/suspended browser tracking is not guaranteed. Preserve this limitation in passenger messaging and never describe the map as guaranteed live tracking.

### 9. Driver trip actions have inconsistent exception recovery

The inspected active-trip status and cancellation handlers disable controls during RPC calls and re-enable them on returned errors. They do not consistently wrap the full operation in `try/catch/finally`, and do not always reconcile the canonical status after a thrown network exception. A thrown exception could leave a disabled control or an ambiguous trip state.

**Required design:** centralize mutation handling with in-flight state, `try/catch/finally`, safe user-facing errors, and a canonical server refresh after any uncertain result. Add request idempotency or server-side transition idempotency to prevent duplicate effects.

## Required release acceptance criteria

1. Every passenger trip shows the exact approved vehicle bound to that booking: type, make, model, colour and plate.
2. Vehicle identity is immutable for the trip; any substitution requires recorded authorization and passenger consent.
3. Drivers see the same booking-bound vehicle identity and cannot start a trip with an unapproved or mismatched vehicle.
4. Missing or incomplete vehicle identity blocks dispatch rather than displaying “Not provided” as a normal state.
5. Safety report wording never claims a team was notified without confirmed delivery to a staffed operator.
6. The emergency flow is separate from ordinary cancellation and does not imply that TIMOVO itself calls emergency services.
7. Uncertain network results trigger canonical state reconciliation before retry.
8. Location freshness and sharing state are explicit; background tracking is never promised.
9. Passenger and driver trip journeys pass iPhone Safari and Android Chrome tests, including network loss, app switching, accessibility and duplicate taps.
10. No public launch until vehicle approval, safety response, payment, backups and real-device test gates are independently passed.

## Source and evidence notes

- Passenger identity UI: `renderAssignedDriverIdentity`.
- Passenger trip screen: `loadBookings`.
- Driver active-trip screen: `loadDriverActiveTrips`.
- Safety report UI: `addTripSafetyReport`.
- Emergency dialler: `addEmergencyAssistance`.
- Prior supporting records: `VEHICLE-APPROVAL-AND-IMMUTABLE-BOOKING-IDENTITY-DESIGN-2026-12-07.md`, `EMERGENCY-RESPONSE-SAFE-EXIT-AND-INCIDENT-HANDLING-DESIGN-2026-12-07.md`, and `TRIP-MESSAGING-VOICE-AND-LOCATION-PRIVACY-AUDIT-2026-12-07.md`.

## Limitations and release decision

This is static source review, not a live browser test, device test, penetration test, safety-operations test or accessibility certification. It does not prove how a real driver or passenger experiences the flow on a device.

**Decision: NO-GO for public trip operations until the vehicle identity, truthful safety-report response, safe-exit, and network-recovery requirements above are implemented and tested.**

No production files, live user records, database settings, payment settings or deployments were changed.
