# TIMOVO GUEST BOOKING — IMPLEMENTATION-READY MIGRATION PACKAGE
**Date:** 9 December 2026  
**Status:** Design package only — NOT applied to Supabase  
**Repository:** `XpensiveMide/Timovo`  
**Branch:** `feature/timovo-live-trip-map`  
**Supabase project:** `xgtqeoeuxlvqwyqyolki`

## 1. Purpose and non-negotiable safety rules

This package translates the verified guest-booking dependency audit into an additive, reviewable implementation plan for USSD/basic-phone ride requests.

The first pilot should support only:
- verified guest contact;
- a ride request in an enabled service zone;
- server-issued request reference;
- dispatch through the existing driver-offer workflow, after compatibility work;
- passenger review and explicit acceptance/rejection of a driver-proposed fare;
- status checks and cancellation through booking-scoped, expiring access;
- basic SMS/USSD notifications where a contracted provider is configured.

Do not include guest payments, guest chat, guest reviews, parcel/freight, executive/corporate services, or claims of nationwide availability in the first pilot. Those require separate identity, payment, safety and operational designs.

**Never:**
1. weaken existing `auth.uid()` ownership checks to make anonymous requests work;
2. expose Supabase service-role credentials to a browser, USSD client or telecom provider;
3. treat a booking reference, caller ID or phone number alone as authorization;
4. create a fake Auth user to represent a guest;
5. let a guest or provider set driver IDs, fare agreement, trip status, payment status or trusted timestamps;
6. make `bookings.customer_id` nullable as a one-column shortcut;
7. apply schema changes to the live project before a verified backup and isolated test environment exist.

## 2. Proposed identity model

Use two mutually exclusive passenger principal types:

- **Authenticated passenger:** existing Supabase Auth user, represented by `bookings.customer_id`.
- **Verified guest passenger:** a new server-created guest principal, represented by `bookings.guest_principal_id`.

A booking must belong to exactly one principal. The intended database invariant is:

```sql
CHECK (
  (customer_id IS NOT NULL AND guest_principal_id IS NULL)
  OR
  (customer_id IS NULL AND guest_principal_id IS NOT NULL)
)
```

This constraint is a target for a reviewed migration, not executable SQL to paste into production today. Existing rows must be checked before adding it. Keep the existing Auth foreign key on `customer_id`; add a separate FK from `guest_principal_id` to the guest-principal table.

### 2.1 Guest principal table — conceptual schema

Proposed table: `guest_passenger_principals`

| Field | Purpose |
|---|---|
| `id` UUID PK | Opaque internal guest identity |
| `phone_lookup_hash` | Keyed HMAC of normalized phone for controlled lookup; never a plain unsalted hash |
| `phone_ciphertext` | Encrypted phone value; decrypt only in trusted server code when needed |
| `phone_key_version` | Key-rotation support |
| `phone_verified_at` | Server timestamp of successful OTP verification |
| `verification_method` | Provider/method identifier, not OTP content |
| `status` | active, suspended, deletion_pending, closed |
| `created_at`, `updated_at` | Server-managed timestamps |
| `retention_expires_at` | Policy-driven retention boundary |

Controls:
- Normalize Nigerian/international phone numbers on the server (E.164 where valid).
- Use a keyed HMAC with a secret held outside the database for lookup; do not use a reversible hash of a phone number.
- Encrypt the phone at rest using a managed key/envelope-encryption design. Never store OTPs or plaintext access tokens.
- Restrict table access to trusted server-side operations. No direct `anon` or `authenticated` table access unless a later security review explicitly proves a narrowly scoped need.
- A verified phone proves control of that number at that time; it does not prove legal identity or guarantee that the same person will retain the number.

### 2.2 Verification challenges

Proposed table: `guest_contact_challenges`

Fields: `id`, `phone_lookup_hash`, `challenge_hash`, `purpose`, `channel`, `provider_reference`, `attempt_count`, `max_attempts`, `expires_at`, `consumed_at`, `created_at`, `request_fingerprint`.

Requirements:
- Generate a cryptographically random one-time code; store only a keyed hash.
- Bind the challenge to a purpose (initial verification, sensitive status access, fare decision, or cancellation) and the phone/session context.
- Short expiry, strict attempt limits, resend cooldown, per-number/IP/provider rate limits, and abuse monitoring.
- Consume atomically once; a replay must fail.
- Never reveal whether an arbitrary phone number already has a TIMOVO account.
- Do not log OTPs, full phone numbers, or provider secrets.

The precise OTP length, expiry and rate limits must be set after provider capability and abuse-risk review; they are policy parameters, not assumed provider features.

## 3. Booking-scoped guest access grants

Proposed table: `guest_booking_access_grants`

| Field | Purpose |
|---|---|
| `id` UUID PK | Internal grant ID |
| `guest_principal_id` FK | Verified guest identity |
| `booking_id` FK | Exactly one booking |
| `token_hash` | Keyed hash of a high-entropy opaque token |
| `scopes` | Allow-listed actions, e.g. status, decide_offer, cancel |
| `issued_at`, `expires_at` | Server-controlled lifetime |
| `last_used_at` | Abuse/usage monitoring |
| `revoked_at`, `revocation_reason` | Immediate revocation |
| `failed_attempt_count` | Risk controls |

Rules:
- A grant authorizes one guest principal, one booking and a small allow-list of actions.
- Generate high-entropy random bearer tokens; return them only through the verified channel. Store only a keyed hash.
- Compare hashes in trusted server code using constant-time comparison where applicable.
- Never authorize by booking reference alone.
- Use short-lived grants for sensitive actions. Require a fresh challenge for fare acceptance and cancellation when the risk policy says so.
- Revoke grants after completion, expiry, suspected SIM/phone compromise, repeated failed attempts, or support intervention.
- A grant must not authorize another booking, full trip history, driver account data, unrelated passenger data, or administrative actions.

For USSD, the session may carry the short-lived grant context server-side; do not put a reusable long-lived token in the visible menu text.

## 4. Provider sessions, events and idempotency

### 4.1 `channel_provider_sessions`

Store a provider-neutral session record:
- internal UUID;
- provider identifier and service/short-code identifier;
- provider session ID (unique within provider namespace);
- channel (`ussd`, later `sms` or `voice_assisted`);
- caller phone lookup hash / guest principal reference when verified;
- current menu step and minimal validated session state;
- created/updated/expiry timestamps;
- closed/failed status.

Do not store raw sensitive payloads or OTPs in the session state. Encrypt any necessary phone/location data and expire sessions quickly.

### 4.2 `channel_provider_events`

Store a durable event ledger:
- provider and unique provider event ID;
- provider session reference;
- received timestamp and validated provider timestamp;
- signature/authentication result;
- payload digest and redacted payload fields;
- processing status, attempt count, processed timestamp and safe error code.

Unique key: `(provider_id, provider_event_id)`. Duplicate delivery must return the already-known safe result and must not create another booking or repeat an action.

Verify provider signatures/authentication exactly as documented by the contracted provider. Also validate timestamps, replay window, content type, payload size and source controls supported by that provider. IP allow-listing is supplementary, not a replacement for cryptographic authentication.

### 4.3 `channel_idempotency_records`

Use a unique key scoped by provider/channel and operation:
- channel/provider;
- idempotency key;
- operation name;
- guest principal reference;
- request payload digest;
- processing state;
- resulting booking/reference ID;
- created/expiry timestamps.

The same key with the same payload returns the same outcome. The same key with a different payload must be rejected. Use a database uniqueness constraint and transaction-safe claim/complete flow; an in-memory check is insufficient.

## 5. Booking table migration — target shape

Only after backup/restore and staging gates pass:

1. Create guest principal, challenge, access grant, provider session/event and idempotency tables.
2. Add nullable `guest_principal_id` to `bookings` with an FK to guest principals.
3. Preserve `customer_id` and all existing Auth relationships.
4. Verify every existing booking has `customer_id` populated and no guest principal.
5. Change `customer_id` nullability only as part of the reviewed coordinated migration.
6. Add the exactly-one-principal check constraint.
7. Add indexes for guest principal, active grants, provider session lookup, event deduplication and idempotency expiry/lookup.
8. Keep the existing authenticated app path operating through compatibility wrappers until regression tests pass.

Do not create a guest booking by direct client INSERT. A trusted Edge Function or server-side transaction must resolve the guest principal and create the canonical booking.

### 5.1 Cancellation audit actor

Current `bookings.cancelled_by` references `auth.users.id`. Do not put a guest UUID into it.

Add a guest actor reference (for example `cancelled_by_guest_principal_id`) and record the action in a dedicated append-only `booking_actor_events` table:
- booking ID;
- actor type (`authenticated_user`, `guest_principal`, `staff`, `system`);
- actor reference appropriate to that type;
- action and reason code;
- channel;
- authorization/grant reference;
- event timestamp;
- safe metadata and correlation ID.

Enforce that the actor reference matches actor type. Never accept actor identity from an untrusted client; derive it from verified Auth or validated guest grant. Restrict updates/deletes to trusted server roles and retain records according to an approved policy.

## 6. Trigger and notification redesign required before guest lifecycle

Verified current risk: `notify_booking_status_change()` inserts a notification using `new.customer_id`. Since `notifications.user_id` is NOT NULL and references Auth users, a guest booking status change can fail and roll back.

Required redesign:
- Make booking status transitions independent of outbound SMS/USSD delivery.
- Insert a minimal event into a transactional outbox in the same transaction as the status change.
- A separate worker sends notifications after commit and retries safely.
- Outbox rows use a typed recipient reference (Auth user or guest principal), channel preference, template key, safe variables, idempotency key and delivery state.
- Do not create fake Auth notification rows for guests.
- Delivery failure must never undo a valid booking, offer, cancellation or safety report.
- Avoid placing full pickup/destination or sensitive personal details in SMS previews.

Review `notify_new_driver_offer()` too: its current null-customer behavior skips guest notification. Replace with an outbox event for the guest principal while preserving existing authenticated notifications.

The outbox must be access-controlled; clients cannot insert arbitrary notifications or mark another user's messages as read.

## 7. Server-side operation contracts

These are logical operations, not deployed URLs or existing Edge Functions.

| Operation | Required authorization | Result |
|---|---|---|
| `start_guest_verification` | Rate-limited request; no account enumeration | Challenge sent or generic safe response |
| `verify_guest_contact` | Valid, unexpired, single-use challenge | Guest principal / scoped continuation |
| `create_guest_ride_request` | Verified guest + explicit request consent + idempotency key | Opaque request reference and truthful initial state |
| `get_guest_booking_status` | Fresh booking-scoped status grant | Minimal status only |
| `list_guest_driver_offers` | Booking-scoped offer-read grant | Current valid offer summary, no private driver data |
| `decide_guest_driver_offer` | Fresh fare-decision grant + exact current offer + explicit yes/no | Recorded decision; accepted only if transaction rechecks all conditions |
| `cancel_guest_booking` | Booking-scoped cancel grant + lifecycle validation | Cancellation outcome and audit event |
| `provider_ussd_callback` | Authenticated provider signature + replay/idempotency checks | Next menu or safe terminal response |

Every endpoint must:
- validate schema, type, size, enum and lengths server-side;
- apply rate limits and anti-enumeration controls;
- derive identity from verified credentials, never request-supplied UUIDs;
- use database transactions/locking for state-changing decisions;
- return generic errors that do not disclose whether another person's booking exists;
- write correlation and audit events without leaking secrets;
- use the service role only in trusted server code and only where required;
- never log authorization tokens, OTPs, full phone numbers or full sensitive locations.

## 8. Driver-offer and fare decision integration

The current driver-offer insert path is Auth/driver-bound and the existing customer offer acceptance RPC is Auth/customer-bound. Do not relax either routine for anonymous callers.

Instead:
1. Keep driver offer creation authenticated and unchanged.
2. Add a server-only guest decision operation.
3. In one transaction, lock the booking and current offer; verify the guest grant is bound to that booking; verify booking is pending and offer is still valid; verify driver and service-zone eligibility; record the explicit passenger decision; set agreed fare and accepted status using a narrowly privileged internal routine.
4. Prevent accepting two offers for one booking and prevent stale/replayed offer acceptance.
5. Notify the driver and guest through the transactional outbox.
6. Return a confirmed assignment only after the transaction succeeds.

A USSD session ending, timeout, keypress ambiguity, SMS delivery receipt or silence is never fare acceptance.

## 9. RLS and privilege boundaries

Recommended access model:
- `anon`: no direct SELECT/INSERT/UPDATE/DELETE on guest identity, challenges, grants, provider sessions/events, idempotency, outbox or guest-owned booking rows.
- `authenticated`: existing policies remain for current users; do not grant access to guest secrets or provider event tables.
- trusted Edge Function role: narrowly scoped server-side access; use security-definer routines only when necessary, with fixed `search_path`, explicit role checks and strict argument validation.
- provider: can call only its authenticated callback endpoint; it never receives database credentials or direct table access.
- staff: separate staff authentication, role checks, purpose limitation and audit logging; staff access is not equivalent to service role.

For every new table:
- enable RLS;
- define explicit grants and policies rather than relying on default privileges;
- revoke unnecessary table/sequence/function privileges from `PUBLIC`, `anon` and `authenticated`;
- review function EXECUTE grants;
- test cross-guest, cross-booking and cross-channel isolation.

Do not use a broad policy such as `USING (true)` to make guest status pages work.

## 10. Payments, messages, reviews and safety — intentionally deferred

The verified schema shows these depend on Auth UUIDs:
- `trip_payment_attempts.payer_id` is NOT NULL and references Auth users; checkout requires a verified Auth bearer.
- `trip_messages.sender_id` is NOT NULL and references Auth users.
- `trip_reviews.reviewer_id/reviewee_id` reference Auth users.
- `trip_safety_reports.reporter_id/reported_user_id` reference Auth users and the current safety-report RPC is Auth-bound.
- notifications are Auth-user-bound.

Therefore the first guest USSD pilot must not promise guest checkout, in-app chat, reviews or full guest safety-report workflows until each has a separate reviewed principal/authorization model. Emergency access must never be blocked by an OTP challenge; publish accurate local emergency instructions and a staffed support route only when actually operational. Do not claim TIMOVO dispatches emergency responders unless a real agreement and operating capability exist.

## 11. Migration and rollout sequence

### Gate 0 — protect the existing system
- Produce and verify a restorable database backup.
- Separately preserve Auth users/configuration and Storage object bytes; a database dump alone is not a complete platform backup.
- Record current schema, functions, triggers, RLS, grants, Edge Function versions/secrets configuration and production commit.
- Create an isolated Supabase staging project and test provider sandbox.
- Confirm rollback owner and tested restore procedure.

**No production DDL before Gate 0 is signed off.**

### Gate 1 — additive staging schema
- Add new guest tables and indexes in staging.
- Add nullable guest principal and audit/outbox columns.
- Do not change current app behavior.
- Validate RLS, FK and check constraints with seeded synthetic test identities only.

### Gate 2 — server-side vertical slice
- Implement contact challenge, provider callback authentication, session storage, idempotency and guest request creation in staging.
- Route all creation through one canonical server operation.
- Keep the existing authenticated booking path unchanged.
- Prove guest cannot read another guest's booking or call driver-only functions.

### Gate 3 — lifecycle compatibility
- Refactor booking/offer notifications to transactional outbox.
- Implement guest status, fare decision and cancellation with audit actor.
- Regression-test existing passenger and driver flows.
- Validate concurrency, provider retries, duplicate callbacks, stale offers and worker failures.

### Gate 4 — limited field pilot
- Only after provider contract, short-code, pricing, consent wording, support coverage and city readiness are confirmed.
- One approved service zone and a small controlled participant group.
- Human support escalation and incident logging available during pilot hours.
- Monitor delivery, duplicate requests, failed verification, cancellation, dispatch and complaint rates.
- Clear opt-out and retention process.

### Gate 5 — wider rollout
- Expand city-by-city only after measured service quality and safety gates pass.
- Design separate migration packages before adding guest payment, messaging, parcel/freight or reviews.

## 12. Rollback strategy

Before deployment, rehearse rollback on staging.

- Feature flag off: stop accepting new guest requests immediately while leaving authenticated app bookings unchanged.
- Provider callback returns a safe unavailable message; do not silently create requests.
- Keep guest records and actor events intact for investigation/retention obligations; do not delete audit history as a rollback shortcut.
- Revert Edge Function versions and disable provider credentials/short code routing if necessary.
- Additive tables/columns can remain dormant while compatibility is assessed.
- Do not drop guest columns/tables during an incident until references, outbox events, payment/safety dependencies and retention requirements are reconciled.
- If a schema migration has changed existing constraints, use a rehearsed forward-fix or tested restore plan; never improvise destructive rollback on production.

## 13. Required automated acceptance tests

### Identity and authorization
- Existing authenticated passenger can still create, view, cancel and accept offers under existing ownership checks.
- Guest A cannot read, decide, cancel or enumerate Guest B's booking.
- A booking cannot have both principal IDs set or both null.
- Guest access token alone is insufficient after expiry/revocation.
- Booking reference and caller ID alone never authorize access.
- OTP expiry, replay, wrong purpose, brute force and resend limits are enforced.
- Recycled phone number does not expose previous guest history.

### Provider integrity and idempotency
- Invalid signature, stale timestamp, oversized payload and malformed fields are rejected.
- Duplicate provider event creates no duplicate booking.
- Same idempotency key and same payload returns same result.
- Same key with different payload is rejected.
- Provider session IDs are unique in provider namespace.
- Provider cannot set trusted booking/driver/fare/payment fields.

### Booking and dispatch
- Unsupported city/service zone is rejected before dispatch.
- No driver available is reported truthfully; no fake assignment or ETA.
- Driver offer remains driver-authenticated.
- Stale/expired offer cannot be accepted.
- Two concurrent fare acceptances cannot both win.
- Silence or USSD timeout never accepts a fare.
- Guest cancellation is recorded with guest actor reference, not an Auth UUID.

### Reliability and privacy
- SMS/USSD delivery outage does not roll back booking creation or status change.
- Outbox retries do not send duplicate logical notifications.
- Logs contain no OTP, access token, full phone or unnecessary location details.
- No guest data is exposed through public storage or direct REST table access.
- Support/admin access is role-gated and audited.

### Regression and recovery
- Existing authenticated booking, driver offer, passenger acceptance, cancellation, trip status and payment flows pass in staging.
- Backup restore is demonstrated, including separate Auth and Storage recovery steps.
- Rollback/feature-flag shutdown is rehearsed.

## 14. Current implementation status and blockers

Verified current state at time of audit:
- Existing booking validation and RLS require `auth.uid()`.
- No guest/USSD/SMS/IVR booking Edge Function was listed.
- Booking customer ID is NOT NULL and Auth/profile-bound.
- Status notification trigger assumes an Auth customer and can fail for a null customer.
- Driver offer acceptance, cancellation, messages, reviews, safety reports, notifications and payment attempts contain Auth-bound dependencies.
- Database inspection found zero driver and vehicle rows at that time; configured service-city rows alone do not prove operational coverage or dispatch capacity.

Consequently:
- **Guest USSD booking is not live.**
- **No telecom/USSD provider has been connected by this package.**
- **No live database schema or Edge Function has been changed.**
- **No production deployment has been made.**
- **The package is not a claim that rides can currently be fulfilled.**

## 15. Immediate next engineering sequence

1. Complete and verify full backup/restore plan, including Auth and Storage.
2. Create isolated Supabase staging project and test credentials.
3. Build the additive guest schema in staging only.
4. Implement the outbox/notification compatibility layer before guest status transitions.
5. Implement one end-to-end guest ride request with verified contact, idempotency and booking-scoped access.
6. Test authenticated-user regression and guest isolation before any limited pilot.

**Decision:** documentation is ready for engineering review. Production migration remains blocked until backup, restore and staging gates are proven.
