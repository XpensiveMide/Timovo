# TIMOVO account suspension and reinstatement — implementation design

Date: 2026-12-07  
Status: design only; no production schema, policy, function, account, or deployment changes.

## Executive decision

Add a server-enforced account restriction lifecycle that is separate from driver verification, vehicle approval, and driver online availability. A restriction must prevent new platform activity without deleting an account, changing its role, silently changing verification, or stranding a passenger or driver who is already on an active trip.

This is a design blueprint, not an applied migration. Production implementation remains blocked until a trusted database and private Storage backup has been completed and a restore has been rehearsed.

## Live implementation facts verified

The live project currently has these relevant surfaces:

- `bookings` allows authenticated customers to insert their own pending bookings. A BEFORE INSERT trigger validates ownership, city, and initial state. The existing insert path must also check customer restriction state.
- `bookings` SELECT policy lets customers and assigned drivers see their own bookings, and lets eligible online drivers see pending bookings in their active service area. The pending-driver branch must exclude restricted drivers.
- `driver_offers` has an authenticated INSERT policy and a BEFORE INSERT validation trigger. `validate_driver_offer()` checks caller identity, fare floor, approved driver, availability, operating city, pending booking, and active service city. It does not currently check a general account restriction.
- `customer_accept_driver_offer()` locks the booking and driver and checks ownership, booking state, driver approval/availability/location, and offer status. It also needs restriction checks for both parties, while preserving the active-trip exception described below.
- `driver_set_availability(true)` checks driver approval, a registered vehicle, vehicle arrangement, and active service city. It needs to reject a restricted driver. Turning availability off should remain allowed during a restriction.
- `driver_update_trip_status()` currently permits the assigned driver to move an accepted trip to arrived, arrived to in_progress, and in_progress to completed. A driver suspended after assignment must still be able to complete a safe active trip; a blanket restriction check here would strand the passenger.
- Customer and driver cancellation RPCs currently permit cancellation only before a trip starts (pending customer booking, or accepted/arrived assigned booking). Restriction rules must not bypass those state checks.
- `driver_locations` writes are validated by `validate_driver_location_write()`, which checks caller ownership, approved driver, and active assigned booking. Active-trip location sharing should remain possible during a non-emergency suspension; new trip location sharing must not become possible.
- `trip_messages` INSERT policy requires the sender to be an assigned participant on an active trip. This supports continuing safety coordination during an existing trip. Do not remove historical message read access merely because an account is suspended.
- Admin authorization currently uses the `admin_users` allow-list. New moderation RPCs must check this server-side; a UI-only admin check is insufficient.
- The profile and driver records have protection triggers. Do not overload profile role, driver verification status, or availability as the account restriction flag.

## Proposed data model

### 1. Current restriction state

Create a private-schema table (not directly exposed through the Data API), for example `private.account_restrictions`, with one current row per user:

- `user_id uuid primary key references auth.users(id)`
- `state text not null check (state in ('active','suspended','disabled'))`
- `reason_code text not null` from a controlled list (fraud, safety, harassment, payment_abuse, identity_review, policy_violation, other)
- `public_message text` — short neutral message safe to show to the affected user; never put internal evidence here
- `internal_note text` — admin-only, access-controlled, limited to necessary facts
- `created_by uuid not null`, `created_at timestamptz not null`
- `expires_at timestamptz null` — null means no automatic expiry
- `resolved_by uuid null`, `resolved_at timestamptz null`
- `updated_at timestamptz not null`

Use a row for the current state, including an explicit active state after reinstatement. Do not store sensitive evidence or identity documents in this table. A missing row can be treated as active only after the lookup path has been designed to fail closed on database errors.

### 2. Append-only moderation history

Create `private.account_restriction_events` with a generated event ID, target user ID, actor admin ID, action, prior state, new state, reason code, public message, internal note, expiry, timestamp, and a small structured metadata object.

Actions include `suspend`, `disable`, `reinstate`, `change_expiry`, and `record_appeal_outcome`. Restrict INSERT to the moderation RPC; deny UPDATE and DELETE to application roles. The history table must not be directly readable by ordinary authenticated users. Admin reads should go through a narrowly scoped admin RPC or view with explicit allow-list checks.

Do not log access tokens, payment secrets, full payment payloads, private document URLs, or unnecessary personal data.

## Enforcement model

Implement one central restriction lookup/helper in a non-exposed schema, with a clearly documented return contract. It must use a trusted server-side identity (`auth.uid()` for end-user RPCs) and must not rely on editable user metadata or client-supplied user IDs.

The helper must distinguish:

1. **New activity** — blocked for suspended or disabled users.
2. **Existing active-trip safety actions** — narrowly allowed only when the caller is already the passenger or assigned driver on that exact booking and its state is accepted, arrived, or in_progress.
3. **Emergency intervention** — a separate admin/safety workflow, not a client bypass flag.

A suspension must not be implemented as only a frontend banner or by setting `drivers.is_available=false`. Both are insufficient as authorization controls.

### Required server-side gates

Before rollout, update and test all of these:

- Booking INSERT trigger/RPC: reject a restricted customer creating a new booking.
- Booking SELECT policy: do not expose pending bookings to restricted drivers; preserve a user's own historical/active booking access as appropriate.
- Driver offer trigger: reject a restricted driver creating a new offer.
- Offer acceptance RPC: reject a restricted customer accepting a new assignment and reject a restricted driver being assigned; lock and recheck restriction state in the same transaction as assignment.
- Driver availability RPC: reject going online while restricted; permit explicit going offline.
- Driver trip-status RPC: allow only the already-assigned driver to advance the exact active trip through the existing legal state transitions. No new booking or reassignment is allowed.
- Customer/driver cancellation RPCs: preserve existing ownership and status checks; define a safe support escalation for restricted users rather than weakening the transition rules.
- Location write trigger: allow only the already-assigned driver to publish location for the exact active trip; block location writes for new/non-active trips.
- Trip-message INSERT policy: preserve messages for active assigned participants to coordinate safety; prevent messages for new/unassigned activity. Keep SELECT access for the existing trip participants so they can review trip history.
- Payment checkout/creation and any payment retry/finalization entry points: reject new payment attempts for restricted accounts except for a documented existing-trip settlement/refund path. Do not prevent reconciliation of a payment already initiated or webhook processing.
- Any account-specific call/voice-note signalling or upload endpoints added later: apply the same exact-trip participant exception and private-storage controls.

Every privileged function must have a fixed safe search_path, explicit authentication and authorization checks, and least-privilege EXECUTE grants. For SECURITY DEFINER functions, revoke default PUBLIC execute and grant only the intended role(s); verify ACLs after implementation.

## Active-trip policy

A routine suspension must not cancel an accepted, arrived, or in-progress trip automatically.

- Customer and assigned driver retain access to the exact active booking, driver/passenger details needed for the trip, live location, and trip messages.
- The assigned driver can complete the trip through the existing status state machine.
- No new booking, offer, assignment, or new trip can be started by a restricted account.
- No new participant can be attached to the trip.
- A routine suspension must not delete location, message, booking, or payment history.
- Once the trip reaches a terminal state, the active-trip exception ends.
- For an immediate threat, an authorized safety operator needs a separate incident procedure to coordinate safe termination/assistance. Do not invent an automatic cancellation rule that could leave a passenger stranded.

## Expiry and reinstatement

Do not require a paid scheduler. A restriction with `expires_at` can be considered expired by a trusted server-side helper when checking current state, while recording a durable expiry event through a safe idempotent server path. Alternatively, a free scheduled mechanism may be evaluated later, but it is not a launch dependency.

Reinstatement must:

- be performed only by an allow-listed admin through an RPC;
- append an immutable event with actor, time, reason, and prior/new state;
- preserve the previous history and evidence references;
- not automatically approve a driver, approve a vehicle, restore payment privileges, or set a driver online;
- require a separate explicit online action after all existing driver and vehicle checks pass.

Disabling an account is a stronger restriction than suspension and should require a reason, explicit confirmation, and a documented appeal/support route. It must not be confused with deleting the Auth user.

## Admin operation requirements

The admin interface should show the current state, reason category, start date, expiry, and safe user-facing message. Internal notes and history must be visible only to authorized admins. Require a reason for every action and confirmation before applying it. Provide a reinstatement action, but never a silent toggle.

Before production, add admin MFA and session protection appropriate to the available plan, review the admin allow-list, and test that a normal authenticated user cannot read or invoke moderation history/actions.

## Migration and rollout sequence

1. Complete a trusted full database backup, private Storage object backup, offsite copy, checksums, and successful restore rehearsal.
2. Build schema and helper functions in a reviewed migration on a non-production test environment.
3. Add admin-only moderation RPCs and immutable event logging; test non-admin denial and ACLs.
4. Add restriction gates to each server-side entry point listed above.
5. Test routine suspension during pending booking, offer creation, offer acceptance, accepted trip, arrived trip, in-progress trip, completion, cancellation, payment pending, webhook delivery, and reinstatement.
6. Test both passenger and driver restrictions, expired and non-expiring restrictions, concurrent suspension/offer acceptance, and concurrent suspension/checkout.
7. Add a clear user-facing restriction message and support/appeal path without exposing internal notes.
8. Roll out behind a feature flag, observe audit events and errors, then enable only after real-device and end-to-end tests.

## Acceptance tests

- A restricted customer cannot insert a booking or accept a new driver offer.
- A restricted driver cannot go online, create offers, or be assigned to a new booking.
- A pending booking is no longer visible to restricted drivers through the driver discovery policy.
- A restricted assigned driver can still share location and complete the exact active trip.
- A restricted passenger and assigned driver can still exchange trip messages while the trip is active.
- Neither party can use the active-trip exception for another booking.
- Existing payment webhooks and reconciliation continue; no duplicate charge or false unpaid state is introduced.
- Reinstatement does not change driver verification, vehicle approval, or online state.
- Non-admins cannot create, change, or read internal restriction history.
- Every moderation action creates exactly one durable event; retries are idempotent.
- A database lookup failure does not silently grant new activity.
- Existing accounts, profiles, bookings, messages, and verification records remain intact.

## Current release decision

**NO-GO for production enforcement or public launch based on this feature.** This document is a design artifact only. Do not apply SQL, alter RLS, change accounts, merge the feature branch, or deploy this design until backup/restore, implementation review, and all acceptance tests are complete.
