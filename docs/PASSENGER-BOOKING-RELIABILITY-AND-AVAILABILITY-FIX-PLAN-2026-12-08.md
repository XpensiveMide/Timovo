# TIMOVO Passenger Booking Reliability and Availability Fix Plan

**Date:** 8 December 2026  
**Repository:** `XpensiveMide/Timovo`  
**Target branch:** `feature/timovo-live-trip-map`  
**Status:** Engineering plan only — not implemented  
**Production status:** No changes made  
**Product rule:** Upgrade, not destroy. Preserve valid accounts, profiles, bookings, messages, verification records and trip history.

## 1. Purpose

This plan converts the passenger onboarding and booking reliability audits into a safe, ordered engineering programme. The objective is to make every passenger request unique, truthful, recoverable and trackable from submission to final outcome.

TIMOVO is a **request-and-driver-offer marketplace**: a passenger creates a pending request, eligible drivers submit fare offers, and the passenger chooses an offer. Submitting a request does not automatically dispatch a driver. The implementation must preserve that product model.

This document is not permission to alter production. All proposed schema changes require migration-source recovery, verified backup and restore, code review, staging tests and explicit approval before any live application.

## 2. Current verified baseline

The feature-branch frontend currently:
- Inserts a pending booking after updating the passenger's profile phone number.
- Uses the authenticated passenger ID as `customer_id`, sends `customer_offer: null`, and uses NGN.
- Resets the form after a successful insert.
- Tells the passenger that a request is pending and no driver has yet been dispatched.
- Loads the Nigerian state/city directory and displays inactive options as “Coming soon.”
- Says an inactive area can still receive a request, although the server rejects inactive cities.
- Has no in-flight submission lock or client idempotency key in the inspected booking handler.

The database functions inspected:
- `validate_new_booking()` checks the authenticated owner, checks that a city is active, forces status to `pending` and clears `driver_id`.
- `validate_booking_location()` checks that the state/city pair exists in Nigeria and clears the customer fare field.
- The active-city check was observed matching the city name and active flag, rather than the full country/state/city tuple. This should be corrected only after duplicate/normalisation analysis.

Prior booking audit findings:
- Pending bookings and driver offers do not have a verified enforced expiry/deadline lifecycle.
- No complete booking-scoped realtime subscription or polling refresh was verified for passenger offer updates.
- Repeated passenger submissions are not idempotent.
- No database-enforced one-active-trip-per-driver invariant was verified.
- Concurrency tests for acceptance, cancellation and driver availability remain necessary.

Payment audit remains separate and NO-GO: payment attempts and booking lifecycle are not yet atomically reconciled, and there is no complete refund/ledger workflow. This plan must not enable live payment or imply a payment is complete.

## 3. Non-negotiable safety principles

1. **No destructive migration:** never drop/recreate core tables or overwrite existing bookings to simplify implementation.
2. **Additive first:** prefer nullable columns, new constraints after data review, indexes and narrowly scoped RPCs.
3. **Preserve old records:** legacy bookings remain readable and retain their existing IDs, ownership, statuses and history.
4. **Server is authoritative:** client validation improves UX but never replaces database enforcement.
5. **One request, one identity:** retries for the same passenger intent resolve to the same booking.
6. **One final outcome:** expiry, cancellation, acceptance and completion must be race-safe.
7. **Honest UI:** distinguish request submitted, offer received, offer accepted, driver assigned, driver approaching and trip started.
8. **No false dispatch:** a pending request is not a confirmed ride.
9. **No silent price change:** driver offers and accepted fare are explicit and immutable except through a separately agreed, audited change process.
10. **No launch before recovery:** production changes remain blocked until database and Storage backup/restore readiness is proven.

## 4. P0 — Passenger booking idempotency

### 4.1 Desired behaviour

A single passenger action creates at most one booking, even if:
- The passenger double taps the submit button.
- The browser retries after a timeout.
- The phone loses network after the server commits but before the response returns.
- The passenger refreshes or reopens the page while the same submission is unresolved.

The same intent key and same payload must return the original booking. The same key with a different payload must be rejected with a clear conflict response; it must never silently mutate the original booking.

### 4.2 Proposed additive design

- Generate a cryptographically random UUID once when the passenger begins a new booking intent.
- Retain that UUID while the intent is unresolved; do not generate a fresh key for each retry.
- Add a nullable idempotency key to new booking submissions, scoped to the authenticated customer.
- Add a unique constraint/index on `(customer_id, idempotency_key)` for non-null keys. Existing rows with null keys remain valid and untouched.
- Store or calculate a canonical payload fingerprint covering service, pickup, destination, country/state/city, vehicle/service options and other fields that define the request.
- Create a narrowly scoped server RPC that atomically validates the user, validates the payload and active service area, checks the key, creates the booking once, and returns the existing booking for a matching retry.
- If the key exists with a different payload fingerprint, return a conflict requiring the passenger to start a new request.
- Keep the existing booking ID and relationships. Do not create a second booking on retry.
- Restrict direct client inserts only after the RPC path, all app clients and any admin/operational workflows are migrated and tested. Do not revoke privileges prematurely.

A separate idempotency table is an acceptable alternative if it provides a single database transaction and clear retention rules. Choose one design after inspecting existing constraints and all booking creation paths; do not implement two competing idempotency systems.

### 4.3 Client behaviour

- Disable submit immediately after the first tap and show “Submitting request…”.
- Preserve form values until the server confirms a booking ID.
- On network timeout, show “We’re checking whether your request was received” and retry using the same key.
- If the original booking is found, show its status and booking reference.
- Only create a new key when the passenger intentionally starts a new request.
- Re-enable submission after a definite validation failure, while preserving entered details.
- Avoid duplicate profile writes in the booking submit handler; collect and save profile details in a separate explicit step, or make the booking RPC own only booking-related data.

### 4.4 Acceptance tests

- Two simultaneous submissions with the same key create one booking.
- Timeout after commit followed by retry returns the original booking.
- Same key and same payload returns the same booking ID.
- Same key and changed payload returns a conflict.
- Different keys create separate bookings when the passenger intentionally makes separate requests.
- A user cannot use another passenger's key to read or create a booking.
- Legacy bookings with null idempotency keys remain visible and unchanged.

## 5. P0 — Correct city and service availability

### 5.1 Current defect

The interface permits selecting an inactive city and tells the passenger a request may still be recorded. The database rejects inactive-city booking creation. This creates a false promise and an avoidable failure at the end of the form.

### 5.2 Required behaviour

- Query and validate the complete tuple: country, state and city.
- Only cities with an active service configuration may submit a ride request.
- Mark inactive cities “Coming soon” and disable selection/submission, or offer a separate waitlist/notify-me flow that does not create a booking.
- If availability changes between page load and submit, the server rejects the request with a stable error code such as `SERVICE_AREA_UNAVAILABLE`; the client explains that the area is not yet active and preserves the form.
- Do not treat an `is_active` flag as proof that drivers, support, insurance, emergency procedures or local operations are ready. Activation requires an operations checklist.
- Review duplicate city names and normalisation before adding uniqueness constraints. Do not assume city name alone is globally unique.

### 5.3 Acceptance tests

- Active exact country/state/city tuple accepts a request.
- Inactive tuple is disabled in the UI and rejected server-side if submitted directly.
- Unknown tuple is rejected.
- A city name associated with another state cannot be substituted.
- If the area becomes inactive after form load, the passenger receives a clear message and keeps entered details.
- Waitlist interest, if added later, creates a separate consent-based record and never a pending ride booking.

## 6. P0 — Booking expiry and terminal state

### 6.1 Data model proposal

Add nullable server-generated `expires_at` to new pending bookings, with an explicitly chosen configurable duration based on real driver supply and operating conditions. Existing bookings are not assigned a guessed historical expiry.

The server, not the browser, sets the deadline. Use database time as the source of truth. The duration must be decided through a controlled pilot, not invented in this document.

### 6.2 Lifecycle rules

- A pending booking can receive offers only before its deadline.
- At or after expiry, it cannot accept a new offer.
- An expired booking cannot be accepted even if a stale offer card remains open.
- A confirmed/accepted booking is no longer subject to pending-request expiry.
- Cancellation and expiry must be mutually exclusive terminal outcomes.
- Expiry must not overwrite accepted, in-progress, completed or already-cancelled bookings.
- Preserve a clear terminal reason and timestamp for audit and customer support.
- Notify the passenger only through channels that are actually available; do not claim delivery when only an in-app record was created.

### 6.3 Expiry execution

Use a reliable server-side mechanism. Options include a scheduled database job or a trusted backend worker, but availability, plan limits, monitoring and retry behaviour must be confirmed first. If a scheduled job is not yet available, enforce expiry at every state-changing RPC and provide a controlled reconciliation job before public launch. Lazy enforcement alone must not leave stale bookings visible indefinitely.

## 7. P1 — Driver offer expiry and lifecycle

Add server-generated `expires_at` for new offers and explicit offer states for active, accepted, rejected, withdrawn and expired, consistent with the existing status model.

- Driver offer retries must be idempotent and return the original offer for the same booking/driver intent.
- A driver cannot submit an offer after booking expiry or after the booking is no longer pending.
- A passenger cannot accept an expired, withdrawn or rejected offer.
- Acceptance locks the booking and offer rows in a consistent order and validates both deadlines inside the same transaction.
- Competing offers cannot both become accepted.
- Offer expiry must not cancel the entire booking while other valid offers remain.
- The passenger sees fare, driver identity, vehicle information and pickup estimate only when those values are available and accurate.
- Do not invent a countdown or wait-time estimate that the server does not enforce.

## 8. P1 — Passenger status refresh and reconnect

### 8.1 Desired states

Display explicit states:
- Request submitted — waiting for driver offers.
- Offers received — passenger can compare.
- Offer accepted — driver assignment is being confirmed.
- Driver assigned — show verified booking-bound driver and vehicle.
- Driver approaching / arrived — only when supported by current location/status.
- Trip in progress.
- Completed.
- Cancelled or expired, with reason and next action.

### 8.2 Refresh architecture

- Prefer booking-scoped realtime subscriptions with authenticated access and a safe polling fallback.
- Subscribe only to the current passenger's bookings and related offers.
- On reconnect, fetch authoritative booking and offer state before presenting the UI as current.
- Deduplicate events and handle out-of-order delivery by reloading the authoritative record.
- Stop subscriptions when the user signs out, leaves the booking view or the booking reaches a terminal state.
- Provide manual refresh as a fallback, not the only update mechanism.
- Show “Last updated” and a delayed/offline label when data is stale.
- Never leave a stale driver marker styled as live.

### 8.3 Acceptance tests

- New offer appears without a manual page refresh when realtime is functioning.
- Polling fallback works if realtime is unavailable.
- Reconnect restores authoritative state without duplicate booking or offer cards.
- Sign-out stops access to previous passenger subscriptions.
- Terminal bookings stop active polling/subscription.
- Stale location is labelled delayed/unavailable and not shown as live.

## 9. P0 — One active trip per driver and race safety

Before public dispatch, enforce a database-level invariant that prevents a driver from being assigned to two conflicting active trips. Define the exact active statuses and handle legacy rows before adding any constraint.

Test concurrent:
- Two passengers attempting to accept offers from the same driver.
- Two drivers competing for the same booking.
- Passenger cancellation racing with driver offer acceptance.
- Booking expiry racing with offer acceptance.
- Driver going offline while an offer is submitted.
- Duplicate driver offer submission.
- Repeated status transitions and webhook/notification retries.

Every transition must be a server-side transaction with consistent lock ordering, explicit allowed previous states, and a single winning result. Client-side button disabling is not a concurrency control.

## 10. P1 — Fare, receipt and payment boundaries

- Passenger offers remain null under the current driver-proposed-fare model.
- A driver offer displays its proposed fare before passenger acceptance.
- Accepted fare is snapshotted and cannot be silently edited.
- Currency and amount are validated server-side.
- Show the agreed fare separately from any later authorised adjustment.
- Do not show “paid” based only on a completed trip or a client redirect.
- Do not activate payment or refunds as part of this booking reliability release. The separate payment audit remains NO-GO until idempotency, webhook inbox/reconciliation, booking/payment atomicity, immutable ledger and refund workflow are fixed and tested.

## 11. Passenger experience changes

- Keep pickup, destination, city, state, service and vehicle selection after a recoverable error.
- Add a review screen before final submission.
- Clearly explain: “Drivers send fare offers. You choose whether to accept one.”
- Explain that request submission is not a driver assignment.
- Show one clear next action for every state: wait, review offer, retry safely, edit/cancel, or contact support.
- Do not promise response times until local driver coverage and operations support are measured.
- Make service area status truthful and consistent across landing page, city picker and server response.
- Preserve access to old bookings and trip history.

## 12. Engineering sequence and dependencies

| Order | Work package | Depends on | Exit evidence |
|---|---|---|---|
| 0 | Recover original migration sources and establish tested DB + Storage backup/restore | Trusted computer and verified export process | Checksummed backup and successful isolated restore |
| 1 | Inventory all booking/offer creation and status-transition paths | Read-only code/schema review | Complete path map; no hidden client writers |
| 2 | City/state/country validation and truthful inactive-area UX | Step 1 | Direct DB/API tests for active, inactive and mismatched tuples |
| 3 | Booking idempotency RPC and client retry state | Steps 0–2 | Double-submit, timeout and concurrent retry tests |
| 4 | Booking expiry and terminal transition rules | Steps 0–3 | Expiry/acceptance/cancellation race tests |
| 5 | Offer expiry and idempotent offer submission | Steps 3–4 | Duplicate, expired and competing offer tests |
| 6 | One-active-trip constraint and concurrency hardening | Steps 0–5 | Parallel acceptance and driver availability tests |
| 7 | Realtime plus polling fallback and reconnect | Steps 3–6 | Offline/reconnect and event-order tests |
| 8 | Vehicle identity snapshot and passenger UI | Vehicle approval workflow | Correct immutable driver/vehicle per booking |
| 9 | Human support acknowledgement and emergency wording | Staffed operations process | Staff rota, case assignment, escalation and drill evidence |
| 10 | Staged synthetic pilot and independent review | All above | Signed test report and rollback plan |

## 13. Test matrix

Tests must run against a non-production environment with synthetic accounts and seeded test records. No real passenger or driver data should be used for destructive testing.

| Area | Test scenarios | Expected result |
|---|---|---|
| Idempotency | Double tap, timeout after commit, simultaneous retry | One booking ID only |
| Ownership | Cross-account booking key or booking ID | Access denied |
| Availability | Active, inactive, unknown, wrong-state city | Only exact active tuple accepted |
| Expiry | Before, at and after deadline | Server deadline consistently enforced |
| Offers | Duplicate, expired, withdrawn, competing | One valid offer outcome |
| Cancellation | Passenger/driver cancel races acceptance | One valid terminal/assignment result |
| Driver invariant | Concurrent attempts to accept multiple trips | Driver assigned to at most one active trip |
| Realtime | Event loss, duplicate event, reconnect | Authoritative state restored |
| UX | Validation/network error | Form values preserved and one clear next action |
| Privacy | Passenger A attempts to view passenger B's offers/status | Denied |
| Auditability | State transition and retry | Actor, time, reason and outcome traceable |
| Legacy compatibility | Old bookings with no new keys/deadlines | Existing history remains accessible |

## 14. Observability and rollback

Before pilot, add privacy-conscious operational metrics:
- Booking insert attempts versus unique booking IDs.
- Idempotency replay and payload-conflict counts.
- Inactive-area rejection count.
- Pending bookings expired and time-to-expiry.
- Offers created, withdrawn and expired.
- Acceptance/cancellation/expiry race conflicts.
- Driver active-trip invariant violations (target zero).
- Realtime delivery failures and polling fallback usage.
- Booking status age and passenger abandonment.

Do not log passwords, access tokens, full phone numbers, precise pickup/destination coordinates or sensitive report descriptions in analytics.

Every migration needs:
- Reviewed SQL and explicit preconditions.
- A reversible or forward-repair strategy; do not assume dropping a column is a safe rollback.
- A tested backup and restore point.
- Row-count and constraint validation before and after.
- A staged rollout/feature flag where feasible.
- A named operator and stop conditions.
- A post-deploy verification checklist.

If a new RPC or UI fails, disable the new feature path while preserving existing bookings. Do not delete records to force the new flow to pass.

## 15. Current blockers and NO-GO conditions

**Backup and restore blocker:** prior checkpoint found no verified full database dump, Storage archive, checksum manifest or isolated restore. Original SQL for 39 applied migrations was not recovered from the inspected GitHub repository. A healthy database and migration-name list are not a backup.

**Public dispatch NO-GO:** do not open public dispatch until booking idempotency, pending request expiry, one-active-trip enforcement, concurrency tests and truthful status updates pass.

**Payment NO-GO:** do not enable live payment, refund or payment-completion claims through this workstream.

**Operations NO-GO:** do not claim human safety response, emergency dispatch or guaranteed driver availability without real staffed processes and evidence.

No production migrations, code deployment, user-data updates, payment operations or configuration changes are authorised by this plan.

## 16. Decisions required before implementation

These must be resolved from measured pilot data and explicit product approval:
- Pending booking lifetime by service and city.
- Driver offer lifetime and whether drivers may withdraw before expiry.
- What happens when all offers expire: keep request open, close it or ask passenger to resubmit.
- Whether passenger may edit a pending booking or must cancel and create a new request.
- Exact statuses treated as an active driver trip.
- Realtime provider limits and a suitable polling interval.
- Retention period for idempotency keys and expired booking records.
- Operational ownership for expiry job failures and support escalation.

Do not hardcode arbitrary timeout values or claim guaranteed response times before these decisions are approved.

## 17. Final recommendation

Build the reliability foundation in this order: recoverability first, then exact city availability, then idempotent booking creation, then server-enforced expiry and race-safe transitions, then offer refresh and passenger experience polish.

**A passenger should never wonder whether TIMOVO received the request, create duplicate bookings because the network was slow, or wait forever for an offer that has expired.**

Make every booking traceable, every retry safe and every status truthful. Preserve the existing platform while upgrading its reliability.