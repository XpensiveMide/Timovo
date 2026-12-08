# TIMOVO Booking State Machine and Transaction Integrity Specification

**Date:** 8 December 2026  
**Repository:** `XpensiveMide/Timovo`  
**Target branch:** `feature/timovo-live-trip-map`  
**Status:** Product/engineering specification only — not implemented  
**Production status:** No changes made  
**Baseline:** Current booking database/RPC dependency audit and passenger booking reliability plan  
**Product rule:** Upgrade, not destroy. Preserve existing accounts, booking IDs, valid trip history and current request-and-driver-offer marketplace.

## 1. Purpose and authority

This document defines the intended booking lifecycle, authorized actors, transition preconditions, transaction boundaries, concurrency outcomes and recovery rules for TIMOVO.

It is a design contract for later implementation and testing. It does not authorize schema changes, function replacement, permission changes, data repair, deployment or production rollout.

The current verified workflow remains:
1. Passenger creates a pending request.
2. Eligible drivers in an active service area may submit fare offers.
3. Passenger chooses whether to accept an offer.
4. The selected driver is assigned.
5. Driver advances the trip through arrival, start and completion.
6. Passenger or driver may cancel only before the trip starts, using the current cancellation RPC rules.

TIMOVO does not automatically dispatch a driver when a passenger submits a request.

## 2. State vocabulary

### 2.1 Existing persisted states observed

The current database and frontend establish these booking statuses:
- `pending`
- `accepted`
- `arrived`
- `in_progress`
- `completed`
- `cancelled`

The current driver-offer statuses observed include:
- `pending`
- `accepted`
- `rejected`

The existing schema did not show an enforced booking or offer expiry status/deadline. The design below proposes `expired` as a future terminal booking and offer outcome, but it must not be written until the schema, UI, notifications, analytics and every status filter have been migrated and tested. Until then, the existing six booking statuses remain the live contract.

### 2.2 Lifecycle classification

| Status | Classification | Meaning |
|---|---|---|
| pending | Non-terminal | Request is open; no driver assigned; eligible drivers may offer |
| accepted | Active | Passenger accepted one driver offer; driver is assigned |
| arrived | Active | Assigned driver marked arrival at pickup |
| in_progress | Active | Driver started the trip |
| completed | Terminal | Driver marked trip complete |
| cancelled | Terminal | Authorized passenger or driver cancelled before trip start |
| expired (proposed) | Terminal | Server closed a request after its disclosed deadline; not live today |

Do not treat an offer as an assignment. An offer is only a quote until the passenger accepts it and the acceptance transaction commits.

## 3. Authoritative transition matrix

### 3.1 Current live transitions

| From | To | Authorized actor | Required preconditions | Existing enforcement |
|---|---|---|---|---|
| no booking | pending | Authenticated passenger | Customer owns insert; active Nigerian service city; no driver assigned | RLS INSERT + booking validation triggers |
| pending | accepted | Owning passenger | Selected offer exists and pending; booking still pending/unassigned; driver approved, available and serves exact active area | `customer_accept_driver_offer` locks booking, driver and offer |
| pending | cancelled | Owning passenger | Booking pending and unassigned; reason 5–300 characters | `customer_cancel_pending_booking` locks booking |
| accepted | arrived | Assigned driver | Caller is assigned driver | `driver_update_trip_status` |
| arrived | in_progress | Assigned driver | Caller is assigned driver | `driver_update_trip_status` |
| in_progress | completed | Assigned driver | Caller is assigned driver | `driver_update_trip_status` |
| accepted | cancelled | Owning passenger or assigned driver | Trip has not started; reason 5–300 characters | Customer/driver cancellation RPC |
| arrived | cancelled | Owning passenger or assigned driver | Trip has not started; reason 5–300 characters | Customer/driver cancellation RPC |

The matrix above reflects current observed RPC behaviour. It does not imply that every transition has been stress-tested under concurrent transactions.

### 3.2 Proposed future transition

| From | To | Actor | Required preconditions | Status |
|---|---|---|---|---|
| pending | expired | Trusted server-side expiry worker/RPC only | Server time is at/after request deadline; booking remains pending and unassigned | Proposed, not implemented |
| pending offer | expired offer | Trusted server-side expiry worker/RPC only | Offer deadline passed; offer remains pending; booking still permits offers | Proposed, not implemented |

Expiry must never be performed by a passenger/driver browser clock. A stale client timestamp is not authoritative.

### 3.3 Forbidden transitions

The system must reject:
- pending → arrived, in_progress or completed.
- accepted → in_progress without first recording arrived.
- arrived → completed without first recording in_progress.
- completed → any other status.
- cancelled → any other status.
- expired → any other status.
- A booking being assigned to a second driver after acceptance.
- A rejected, withdrawn or expired offer being accepted.
- A passenger accepting an offer for another passenger's booking.
- A driver changing a booking not assigned to their authenticated driver account.
- Any browser-side direct status update that bypasses authorized transition routines.

Administrative correction, if ever needed, must be a separately authorized, reasoned and auditable process. It must not silently rewrite historical state.

## 4. Transition invariants

These are the core business rules that all future database functions, client screens, admin tools and background workers must preserve.

### 4.1 Ownership and assignment
- Every new booking belongs to the authenticated passenger who created it.
- A new booking starts pending and has no assigned driver.
- At most one driver is assigned to a booking.
- Only the owning passenger may accept an offer.
- Only the assigned driver may advance trip status.
- Only the owning passenger or assigned driver may use their respective cancellation path.
- A driver cannot offer on their own customer booking.

### 4.2 Driver eligibility
At offer submission and again at acceptance, verify driver approval, availability, matching operating state/city and active service area. Acceptance must re-check eligibility because driver state can change after an offer is sent.

A pending offer does not reserve the driver. This is the current behaviour. TIMOVO must make that clear to drivers and passengers until a future reservation/commitment model is explicitly designed.

### 4.3 Fare integrity
- A driver offer is a quote, not a charge.
- Passenger acceptance commits the selected offered fare to the booking's agreed fare in the same transaction as assignment.
- Other offers for the booking become rejected in the same transaction.
- No silent fare change after acceptance.
- Payment status must remain separate from booking completion until the payment integrity programme is resolved.

### 4.4 Terminal immutability
Completed and cancelled bookings are terminal. Proposed expired bookings are also terminal. Corrections require a dedicated audited administrative mechanism, not ordinary participant RPCs.

### 4.5 Vehicle identity
The exact vehicle assigned for a booking must eventually be stored as a booking-bound snapshot or immutable assignment record. A lookup that returns a driver's latest vehicle is not sufficient to prove which vehicle was approved and shown to the passenger at acceptance time.

This snapshot must identify the approved vehicle and capture the passenger-visible details (vehicle type, make/model, colour, registration plate and approved photo reference where available). The vehicle assignment must be validated before acceptance commits. This is a future dependency, not a current verified capability.

## 5. Transaction and locking contract

### 5.1 General rule

A transition is successful only when its complete database transaction commits. The browser must not display success before the RPC returns successfully.

For every state-changing operation:
1. Authenticate the caller.
2. Lock the authoritative booking row.
3. Re-read the current state after acquiring the lock.
4. Validate ownership, role, state and deadline.
5. Lock other rows in a consistent documented order when needed.
6. Apply all related writes atomically.
7. Insert durable in-app notification/outbox events as part of the same transaction.
8. Return the committed booking/offer state and stable IDs.
9. Let the client refresh from the database; do not assume a local optimistic update is final.

### 5.2 Lock ordering

Current offer validation and acceptance routines use booking-first then driver locking. Preserve a consistent lock order across every operation that touches both rows.

Proposed canonical order for routines that require all relevant records:
1. Booking row.
2. Driver row(s), sorted by stable driver ID if more than one.
3. Offer row(s), sorted by stable offer ID if more than one.
4. Vehicle assignment row(s), sorted by stable vehicle ID.
5. Payment-attempt/ledger rows only in a separately designed payment transaction contract.

Do not introduce a new function that locks driver first and then booking if another path locks booking first and then driver. That inversion can create deadlocks.

A transaction should touch only the rows required for its action. The order above is a shared rule, not an instruction to lock every table on every request.

### 5.3 Acceptance versus acceptance

If two offers for the same booking are accepted concurrently:
- Both transactions contend on the same booking row.
- The first valid transaction to lock and commit may assign the driver.
- The second must re-read the booking and fail with a stable “booking no longer available” result.
- Only one offer can be accepted.
- All other pending offers for that booking must be rejected in the winning transaction.
- The loser must not alter driver availability or notifications.

### 5.4 Acceptance versus cancellation

If passenger acceptance and passenger pending cancellation race:
- Both lock the same booking.
- Whichever transaction commits first determines the outcome.
- If cancellation wins, acceptance must fail because the booking is cancelled.
- If acceptance wins, pending cancellation must fail because the booking is no longer pending/unassigned; the passenger may use the assigned-trip cancellation path if the trip has not started.
- Never allow the booking to become both accepted and cancelled, or to retain a driver after cancellation.

### 5.5 Driver cancellation versus trip start

If driver cancellation and driver start race:
- Both lock the same booking.
- If cancellation wins while state is accepted/arrived, the trip becomes cancelled and start must fail.
- If start wins, state becomes in_progress and cancellation must fail.
- The browser must refresh to show the committed state, not retry a stale action blindly.

### 5.6 Competing bookings for one driver

The current audit did not find a database-wide one-active-trip constraint. A driver may submit offers on several pending bookings before accepting one. Acceptance marks the driver unavailable, but that alone is not a complete concurrency guarantee.

Future enforcement must:
- Define active booking statuses as accepted, arrived and in_progress.
- Prevent the same driver from having more than one active booking at a time at the database level.
- Make acceptance and driver availability changes transactionally consistent.
- Re-check availability after acquiring the driver lock.
- Account for historical data conflicts before adding a unique partial index or equivalent constraint.
- Ensure driver cancellation/completion releases availability in a deterministic way.
- Ensure a driver cannot be set online while an active trip exists.

The exact constraint implementation must be selected after checking existing data, current triggers and every assignment path. Do not add a partial unique index blindly.

## 6. Offer lifecycle integrity

### 6.1 Current offer lifecycle

A driver submits one pending offer for a booking. The unique index on `(booking_id, driver_id)` prevents a second offer row for that same driver/booking pair. Passenger acceptance marks the selected offer accepted and other pending offers on that booking rejected. A driver's other pending offers are also rejected when that driver is assigned.

### 6.2 Required future retry behaviour

A repeated request with the same stable intent key and same fare must return the original offer, not create a second row or leave the driver unsure whether the quote was received.

A repeated key with a different fare/payload must return a conflict. Changing a quote should be an explicit edit/withdraw-and-resubmit policy with an audit trail, not an accidental retry side effect.

### 6.3 Offer expiry and withdrawal

Future offer deadlines must be server-generated and visible to the passenger. The acceptance RPC must check the deadline at transaction time. A worker and acceptance racing must result in one terminal outcome only:
- accepted before expiry, or
- expired/rejected before acceptance.

A driver may only withdraw an offer while it is pending and the booking is still open. No withdrawal after acceptance.

## 7. Booking request expiry integrity

A future booking deadline must:
- Be assigned by the server when the booking is created.
- Be disclosed clearly to the passenger.
- Be used by driver open-job queries.
- Be checked again by offer submission and acceptance.
- Be closed by a trusted server process, not client-side timers.
- Be processed idempotently; repeated worker runs do not create duplicate terminal events.
- Never expire an accepted or in-progress trip.
- Preserve historical booking and offer records.
- Notify the passenger of expiry and allow a new request with a new intent key.

The precise timeout duration is a product/operations decision requiring pilot data. Do not invent a universal time limit or silently impose one.

## 8. Notification and event consistency

Current status triggers insert in-app notification rows. An inserted notification row is not proof that a human support agent saw an event, that a push notification was delivered or that a recipient read it.

Required future event rules:
- Booking transition and durable event creation should commit together.
- Each event should have a stable event ID and deduplication key.
- Duplicate retries must not create duplicate customer-visible notices.
- Notifications must identify the booking and event type without exposing unnecessary personal data.
- Delivery state (queued, sent, failed, read) must be distinct from event creation.
- A support escalation requires a human acknowledgement record and service-level tracking; a normal notification row is not an acknowledgement.
- User-facing text must say “in-app notification created” or “message sent” only when that is what the system can prove.

## 9. Payment boundary

Payment is not a booking status. A completed trip does not prove that payment succeeded, and a payment provider success response does not by itself prove that the booking is eligible for settlement.

Until the separate payment integrity blockers are fixed:
- Keep payment attempts separate from booking state.
- Do not mark a booking paid based only on browser response.
- Do not allow a late webhook to silently settle a cancelled trip.
- Do not make driver payout or commission calculations from an unverified payment-attempt row.
- Design immutable payment ledger, provider event inbox, idempotent webhook processing, refunds and reconciliation separately.
- Do not enable live payments as part of booking-state implementation.

## 10. Failure and recovery matrix

| Failure scenario | Required system result | Client/support behaviour |
|---|---|---|
| Passenger double taps submit | One booking for one intent key | Show original request, not duplicate |
| Network drops after booking commit | Retry returns same booking | “Checking your request…” then show confirmed pending state |
| Driver retries offer after timeout | Original offer returned | Show quote as already sent |
| Two passengers? (unrelated users) accept same booking | Only owner can accept | Other user receives authorization/unavailable response |
| Two offers accepted simultaneously | One assignment commits | Losing passenger action receives “no longer available” |
| Acceptance races with cancellation | One state wins under booking lock | Refresh and explain current state |
| Driver goes offline during offer | Acceptance re-check fails | Passenger sees offer no longer available |
| Driver loses network during status update | Retry returns current committed status without duplicate event | Refresh status; never repeat transition blindly |
| Expiry worker runs twice | One expiry transition/event | No duplicate notices |
| Notification delivery fails | Booking transition remains committed; event stays retryable | Show current trip state and delivery/support status honestly |
| App reloads mid-trip | Server state is restored | Rebuild trip UI from authoritative booking record |
| Payment webhook arrives late | Payment reconciliation handles separately | Do not change booking lifecycle based solely on webhook |

## 11. Client interaction contract

### Passenger
- Show “Request submitted — waiting for driver offers” only after booking commit.
- Clearly state that no driver is assigned until the passenger accepts an offer.
- Keep request form data available if the result is uncertain.
- Disable duplicate taps, but rely on database idempotency as the true protection.
- Show offer status and deadline if/when offer expiry is implemented.
- Confirm selected driver and booking-bound vehicle before pickup.
- If cancellation races with acceptance, reload the server state and present the correct next action.

### Driver
- Clearly label offers as quotes, not confirmed trips.
- Warn that sending an offer does not reserve the booking or guarantee assignment.
- Prevent repeated quote submission while a request is in flight.
- Show active trip state from server, not stale local memory.
- Do not permit driver availability to be toggled online while an active trip exists.
- Display passenger conduct and safety rules, with fair reporting and appeal paths.

### Both parties
- Use respectful conduct standards.
- Keep safety report submission separate from booking cancellation.
- Provide a clear route to human support for serious incidents.
- Never claim emergency services, support or the other party were contacted unless delivery/acknowledgement is actually confirmed.

## 12. Required automated test suite

No live customer data should be used. Run in an isolated staging project with synthetic passenger, driver, vehicle and booking records.

### Authorization and state tests
- Anonymous caller cannot create, accept, cancel or advance a trip.
- Passenger A cannot view or mutate Passenger B's booking.
- Passenger cannot use driver status RPC.
- Driver A cannot advance Driver B's trip.
- Unassigned driver cannot cancel or complete a booking.
- Direct authenticated status update is rejected by database protections.
- Terminal states cannot be reopened through participant RPCs.

### Transition tests
- Valid pending → accepted → arrived → in_progress → completed.
- Valid pending → cancelled.
- Valid accepted → cancelled.
- Valid arrived → cancelled.
- Reject every forbidden transition in Section 3.3.
- Verify timestamps are written once and remain coherent.

### Concurrency tests
- Two offers accepted simultaneously.
- Acceptance racing with pending cancellation.
- Acceptance racing with driver availability toggle.
- Two different bookings accepted for the same driver simultaneously.
- Driver start racing with cancellation.
- Offer expiry racing with acceptance.
- Booking expiry racing with offer submission.
- Duplicate booking request retries with same and different payloads.
- Duplicate offer retries with same and different payloads.

### Reliability tests
- Network timeout before commit.
- Network timeout after commit.
- App refresh after every state transition.
- Realtime/polling interruption and reconnect.
- Duplicate notification event delivery.
- Worker restart and repeated expiry processing.
- Driver location cleanup after terminal state.

### Release criteria
All tests must pass repeatedly under transaction concurrency. No test may depend on browser-only button disabling as its sole protection. Capture database state, RPC response, notification event IDs and logs for every case.

## 13. Rollout and rollback contract

1. Recover the original SQL bodies for all applied migrations; 39 migration bodies remain an unresolved recovery item in the project notes.
2. Prove a full database and Storage backup with checksums and an isolated restore.
3. Create a separate staging environment with synthetic accounts and no production customer data.
4. Implement additive schema changes only after a reviewed design and data inventory.
5. Deploy database functions and frontend in a compatible order, retaining old paths during a controlled migration window.
6. Verify every client/admin/automation path before tightening direct table grants.
7. Use feature flags or a reversible routing switch where appropriate.
8. Monitor booking creation, acceptance conflicts, cancellation conflicts, expired requests, stuck active trips, driver availability and notification delivery.
9. Have a tested forward-repair and rollback plan. Do not assume rolling back frontend code can reverse committed database data.
10. Obtain explicit user approval before any production migration or release.

### Current hard blockers
- Original SQL for 39 applied migrations has not been recovered in the project record.
- Full database and Storage backup plus isolated restore proof is not yet established.
- Payment integrity remains NO-GO for live payments.
- No concurrent transaction test suite has been run as part of this read-only audit.

## 14. Decisions still requiring product approval

Do not silently decide these in code:
- Booking request response window and offer response window.
- Whether drivers may keep multiple pending offers open, and what happens to them when one trip is accepted.
- Whether an accepted trip may be cancelled after driver arrival and what fair cancellation fees, if any, apply.
- How no-show, passenger unavailable, driver unavailable, breakdown, emergency termination and disputed completion should be represented.
- Whether a trip can be marked complete by passenger confirmation, driver confirmation or an agreed dual-confirmation policy.
- Which events require human support acknowledgement and what response target applies.
- Retention periods and anonymisation rules for trip, offer, location, safety and payment records.

## 15. Final engineering rule

**The database is the authority; the browser is the interface.** Every important booking action must be authenticated, authorized, serialized against the current booking state, committed atomically and recoverable after a network failure.

Preserve TIMOVO's current request-and-offer model and existing trip history. Strengthen it with idempotency, expiry, active-driver uniqueness, immutable vehicle assignment, durable event handling and concurrency tests—only after backup and restore readiness are proven.

This specification is documentation, not a production change request.
