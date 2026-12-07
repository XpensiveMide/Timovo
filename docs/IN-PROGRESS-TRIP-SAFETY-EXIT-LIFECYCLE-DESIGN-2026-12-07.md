# TIMOVO In-Progress Safety Exit — Lifecycle and Database Design
Date: 2026-12-07
Branch: feature/timovo-live-trip-map

**Status: design only. No production SQL, frontend changes, or deployment.**

## 1. Verified live lifecycle

The live booking lifecycle uses:
- `pending`
- `accepted`
- `arrived`
- `in_progress`
- `completed`
- `cancelled`

The current driver status RPC only permits:
- accepted → arrived
- arrived → in_progress
- in_progress → completed

The current customer assigned-booking cancellation RPC permits only `accepted` or `arrived`, and the driver cancellation RPC has the same pre-trip restriction. Neither is an in-progress emergency exit.

The existing booking protection trigger blocks direct authenticated booking updates/deletes unless an authorized service sets a transaction-local flag. The current status-change notification and location-cleanup triggers are attached to booking status changes.

**Conclusion:** Do not make the emergency button directly update `bookings.status` from the client. Do not reuse ordinary cancellation RPCs for a trip already in progress.

## 2. Safety exit must be a separate authoritative operation

Design a narrowly scoped RPC such as `request_trip_safety_exit(p_booking_id, p_reason_code, p_optional_note)`.

It must:
1. Require an authenticated user.
2. Lock the booking row with `FOR UPDATE`.
3. Confirm the caller is the passenger or assigned driver on that exact booking.
4. Confirm the booking is in an eligible active state.
5. Create one safety-exit case/event with server timestamp and caller role.
6. Be idempotent: retries for the same active case return the same case reference, not duplicate cases.
7. Trigger a separate urgent escalation workflow.
8. Prevent ordinary completion/cancellation/status transitions from silently overwriting an unresolved safety exit.
9. Return a neutral confirmation and clear emergency instructions.

The RPC must not depend on a client-supplied user ID, status, timestamp, driver ID, passenger ID, or urgency flag. Those values must be derived and validated server-side.

## 3. Separate records; do not overload bookings

Recommended records:

### Safety incident / exit case
- immutable case UUID;
- booking UUID;
- initiating user UUID and role;
- reason code;
- opened timestamp;
- severity and triage state;
- case status;
- resolved timestamp and authorized reviewer;
- optional short non-sensitive initial note.

### Append-only case events
- case UUID;
- event type;
- actor UUID and role;
- server timestamp;
- structured metadata with strict validation.

### Protective intervention
- case UUID;
- action (for example, pause matching, hold driver availability, or temporary account restriction);
- scope and duration;
- authorizing reviewer or automated rule ID;
- reason code;
- created, expiry and reversal timestamps.

Use foreign keys and retention controls that do not silently cascade-delete evidence. Restrict read access to the reporter and assigned safety reviewers according to the approved disclosure policy. Avoid storing unnecessary sensitive details in notification text.

## 4. State-machine safeguards

A safety exit is not equivalent to an ordinary cancellation. Proposed case states:
- `opened`
- `urgent_triage`
- `response_in_progress`
- `awaiting_parties`
- `resolved`
- `closed`

A booking with an unresolved safety exit must not:
- be reassigned to another driver;
- be completed through the normal driver status RPC;
- silently return the driver to available status;
- be charged/refunded through an unreviewed shortcut;
- lose trip evidence or location history before the approved retention decision.

Do not automatically terminate a trip's location stream merely because an exit was requested. First define what location sharing is needed to protect people, who can see it, and when it must stop. Do not expose a participant's location to the other party after the trip has been safely separated unless a clear safety need and lawful basis exist.

A safety exit should trigger a carefully designed state transition only after the operational team has defined how the driver and passenger are physically separated and how the trip can safely end. It must never instruct someone to remain in danger while waiting for support.

## 5. Human emergency guidance

The UI must say plainly:
- If there is immediate danger, move to a safer public place if possible and contact local emergency services now.
- Do not wait for TIMOVO to respond to an in-app report.
- The app's safety report is not a substitute for police, ambulance, or other emergency services.
- Do not confront or pursue another person to collect evidence.

Do not advertise 24/7 TIMOVO emergency response until a staffed, tested response operation exists. A database notification alone is not proof of human acknowledgement.

## 6. Fare, payment, and availability decisions

Before implementing the feature, write and test explicit rules for:
- whether a payment authorization/capture is pending, complete, or absent;
- preventing duplicate capture;
- fare calculation when a trip ends early;
- passenger refund or driver compensation review;
- preventing automatic driver re-dispatch while a safety case is unresolved;
- when driver availability may be restored;
- whether a vehicle can be offered to a different passenger.

A safety exit must not itself mark a fare as earned, authorize a charge, or issue a refund without the separately verified payment workflow.

## 7. Required adversarial tests

- Unauthenticated user cannot initiate an exit.
- A user not on the booking cannot initiate an exit.
- Passenger and assigned driver can each initiate an exit.
- Repeated taps and network retries create one case.
- Concurrent exit requests serialize safely.
- Ordinary completion cannot race past an unresolved safety exit.
- Ordinary cancellation cannot overwrite a safety exit.
- No automatic reassignment occurs.
- Driver availability is not restored prematurely.
- Location access is restricted and retained only under the approved rules.
- Payment capture/refund is not duplicated or inferred from the safety event.
- Case review, appeal, and intervention changes are audited.
- iPhone Safari and Android Chrome behavior is verified under poor connectivity.

## 8. Safe implementation order

1. Finish database and Storage backup and restore rehearsal.
2. Recover exact authoritative migration history.
3. Implement schema and RPC in a disposable staging project.
4. Add server-side state-machine checks and least-privilege grants.
5. Integrate the passenger and driver interfaces without changing ordinary cancellation behavior.
6. Test concurrency, duplicate requests, payment edge cases, retention and permissions.
7. Confirm real human response operations and local emergency copy.
8. Only then consider a controlled release.

**Launch status:** not implemented. Existing cancellation functions do not provide an in-progress safety exit. No production changes were made in this audit.
