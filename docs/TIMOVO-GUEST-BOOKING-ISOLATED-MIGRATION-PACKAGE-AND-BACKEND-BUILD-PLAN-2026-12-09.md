# TIMOVO GUEST BOOKING — ISOLATED MIGRATION PACKAGE AND BACKEND BUILD PLAN
**Date:** 9 December 2026  
**Status:** Design package only — NOT executable against production  
**Repository:** XpensiveMide/Timovo  
**Target branch:** feature/timovo-live-trip-map  
**Supabase project reviewed:** xgtqeoeuxlvqwyqyolki

## 1. Non-negotiable safety rule

This package is for a disposable isolated Supabase project or a verified development database branch only. It must not be run on the live TIMOVO database.

Before any database migration:
- obtain a full logical backup of database data and schema;
- separately preserve Auth users/configuration and Storage object bytes/metadata;
- restore the backup into an isolated project;
- verify row counts, constraints, policies, functions, Storage objects and Auth sign-in;
- rehearse rollback and recovery;
- confirm the isolated environment does not incur unapproved charges.

A schema dump alone is not a complete backup. Do not assume a successful export proves a successful restore.

## 2. Existing compatibility facts

The inspected live schema has these relevant constraints:
- bookings.customer_id is NOT NULL and references profiles.id, which is Auth-bound;
- validate_new_booking() requires auth.uid() and matching customer ID;
- booking INSERT RLS requires authenticated ownership;
- status-change notification trigger inserts into notifications using new.customer_id; notifications.user_id is NOT NULL and Auth-bound;
- offer acceptance and cancellation functions require Auth ownership;
- trip messages, reviews, safety reports and payment attempts use Auth-bound actor IDs;
- payment attempts restrict booking deletion;
- current driver offer and dispatch flow is authenticated-driver based.

Guest booking therefore requires a coordinated identity, trigger, policy, RPC and notification design. Making customer_id nullable alone is prohibited.

## 3. Target architecture

    USSD/SMS/voice provider
             |
             v
    Signed provider callback adapter
             |
             v
    Provider event + session ledger
             |
             v
    Contact verification / guest principal
             |
             v
    Scoped booking access grant
             |
             v
    Canonical booking service
             |
             +----> existing driver dispatch and offers
             |
             +----> guest fare decision / cancellation
             |
             v
    Transactional notification outbox
             |
             v
    Provider delivery worker + retry + dead-letter

Provider payloads are untrusted input. The server resolves identity and authoritative state. No provider callback or client receives the Supabase service-role key.

## 4. Proposed additive data model

Final names must be checked against the restored schema before use. These are logical table specifications, not a claim that the tables exist.

### A. guest_principals
Purpose: a non-Auth identity for a passenger who uses USSD or assisted booking.

Proposed fields:
- id uuid primary key;
- phone_lookup_hash text unique not null — keyed HMAC of normalized phone, not a plain unsalted hash;
- phone_ciphertext bytea not null — encrypted contact value; encryption key held outside the database;
- verification_state text not null — constrained to pending/verified/blocked;
- verified_at timestamptz;
- created_at timestamptz not null default now();
- updated_at timestamptz not null default now();
- blocked_at timestamptz.

Do not expose this table to anon or authenticated browser roles. Do not use a phone number alone as authorization.

### B. guest_channel_sessions
Purpose: short-lived provider session state.

Proposed fields:
- id uuid primary key;
- principal_id uuid references guest_principals(id), nullable until verification;
- channel text not null — ussd/sms/voice_assisted;
- provider_id text not null;
- provider_session_ref text not null;
- state text not null;
- state_payload jsonb not null default '{}' — strict allow-listed values only; no OTP or bearer secret;
- started_at timestamptz not null;
- expires_at timestamptz not null;
- completed_at timestamptz;
- unique provider/session correlation.

### C. guest_provider_events
Purpose: authenticate, deduplicate and audit callbacks.

Proposed fields:
- id uuid primary key;
- provider_id text not null;
- provider_event_ref text not null;
- provider_session_ref text;
- received_at timestamptz not null default now();
- provider_timestamp timestamptz;
- signature_valid boolean not null;
- processing_state text not null;
- payload_digest text not null — digest of canonical redacted payload;
- response_code text;
- processed_at timestamptz;
- unique(provider_id, provider_event_ref).

Store only the minimum redacted payload needed for dispute and replay investigation. Never log OTPs, full credentials or provider secrets.

### D. guest_booking_access_grants
Purpose: authorize one guest to perform a narrow action on one booking.

Proposed fields:
- id uuid primary key;
- principal_id uuid not null references guest_principals(id);
- booking_id uuid not null references bookings(id);
- token_digest text unique not null — store a digest, never the bearer token;
- scopes text[] not null — allow-listed values such as status:read, offer:decide, booking:cancel, safety:report;
- issued_at timestamptz not null;
- expires_at timestamptz not null;
- revoked_at timestamptz;
- last_used_at timestamptz.

A grant is booking-specific, expires quickly, is revocable and cannot authorize another booking. Raw tokens are returned once over the verified channel and never stored.

### E. guest_booking_events
Purpose: immutable audit history for guest actions and system decisions.

Proposed fields:
- id uuid primary key;
- booking_id uuid not null references bookings(id);
- principal_id uuid references guest_principals(id);
- event_type text not null;
- actor_type text not null — guest/system/staff/provider;
- actor_ref text — non-secret, attributable reference;
- event_payload jsonb not null default '{}' — allow-listed, minimized fields;
- created_at timestamptz not null default now().

Application roles receive no UPDATE/DELETE rights. Administrative corrections are appended as new events, not silent rewrites.

### F. notification_outbox
Purpose: decouple booking transactions from SMS/USSD/other delivery.

Proposed fields:
- id uuid primary key;
- booking_id uuid references bookings(id);
- recipient_type text not null — auth_user or guest_principal;
- recipient_auth_user_id uuid — populated only for auth_user;
- recipient_guest_principal_id uuid — populated only for guest_principal;
- channel text not null;
- notification_type text not null;
- template_key text not null;
- template_data jsonb not null default '{}' — no secrets;
- idempotency_key text unique not null;
- delivery_state text not null default queued;
- attempt_count integer not null default 0;
- next_attempt_at timestamptz;
- delivered_at timestamptz;
- last_error_code text;
- created_at timestamptz not null default now().

A CHECK constraint must enforce exactly one recipient identity. Delivery workers claim rows atomically, retry transient failures with backoff and move exhausted messages to a monitored dead-letter state. Delivery failure must not roll back a valid booking or status transition.

## 5. Booking identity transition

The migration must preserve authenticated customers and existing app behavior.

Target invariant after migration:
- each booking has exactly one owner: authenticated customer OR verified guest principal;
- never both;
- never neither;
- existing authenticated bookings remain attached to their existing customer;
- driver identity and dispatch ownership remain unchanged.

Proposed additive booking field:
- guest_principal_id uuid references guest_principals(id).

Only after all dependent functions, triggers, policies, indexes and compatibility tests are prepared in the isolated database may a coordinated migration:
1. replace Auth-only booking validation with principal-aware validation;
2. change customer_id nullability in the same controlled migration;
3. add a CHECK constraint enforcing exactly one of customer_id and guest_principal_id;
4. replace customer INSERT/SELECT policies with explicit authenticated-owner and server-mediated guest paths;
5. replace status notification trigger with transactional outbox insertion;
6. adapt driver offer visibility and dispatch filtering to resolve the booking principal safely;
7. preserve the existing Auth-only functions and app contract, or provide tested compatibility wrappers;
8. add indexes for guest principal, booking ownership and outbox claim paths.

Do not grant guest principals direct table access. Guest writes and reads must pass through narrow server-side RPC/Edge Function operations.

## 6. Canonical backend operations

All operations below are proposed contracts. No endpoint is deployed.

| Operation | Authentication | Main safeguards |
|---|---|---|
| provider-ussd-callback | Provider signature + timestamp | Replay protection, provider event idempotency, rate limits |
| verify-guest-contact | Challenge state + provider session | Attempt limit, expiry, no caller-supplied verified flag |
| create-guest-booking | Verified guest session + explicit consent | Service-zone validation, required fields, idempotency |
| get-guest-booking-status | Booking-scoped grant | Minimum response, no cross-booking access |
| decide-guest-driver-offer | Grant with offer:decide scope | Current offer check, row locks, explicit accept/reject |
| cancel-guest-booking | Grant with booking:cancel scope | Lifecycle validation, audit event |
| report-guest-trip-safety-issue | Grant with safety:report scope or staffed verification | Durable report, escalation and audit |

### Server-derived values only

Clients/providers cannot set:
- customer ID, guest principal ID or driver ID;
- booking status, confirmed status or trip timestamps;
- agreed fare, payment status or refund status;
- verification result, staff role or admin status;
- provider signature result or trusted timestamp.

The server derives all trusted fields from verified context and database state.

## 7. Transaction rules

### Guest booking creation
Within one database transaction:
1. validate verified guest principal and active session;
2. validate provider event/session and idempotency key;
3. validate service type, service zone, city/state and required service details;
4. validate explicit consent version and timestamp;
5. insert booking with guest principal and no driver;
6. append guest booking event;
7. enqueue initial notification;
8. persist idempotent response mapping.

Any failure rolls back the booking, event and outbox row together.

### Driver offer acceptance
Within one transaction:
1. lock booking and exact offer rows;
2. validate grant, guest owner, offer pending state and expiry;
3. recheck driver approval, availability, vehicle and service zone;
4. record explicit passenger decision;
5. atomically accept one offer and reject competing offers;
6. set assigned driver and agreed fare only through the trusted transition;
7. append audit event and enqueue confirmation notification.

Silence, timeout, session end, SMS delivery receipt or a stale offer can never mean acceptance.

### Cancellation
Within one transaction:
1. validate scoped grant and guest owner;
2. validate current booking state and cancellation policy;
3. perform allowed state transition;
4. append actor-attributed event;
5. enqueue notifications.

Never accept a booking reference alone as proof of ownership.

## 8. Notification outbox transition

The existing synchronous booking status trigger must be replaced in the same coordinated migration as guest booking. It must no longer assume every customer has an Auth notification row.

For authenticated passengers, outbox delivery may continue to feed the existing in-app notifications table. For guest passengers, the outbox routes to the verified provider/channel adapter. Driver notifications continue through the existing authenticated recipient path.

Outbox delivery must be asynchronous, idempotent and observable. A provider outage must not undo a database booking transition.

## 9. RLS and privilege requirements

- Guest identity, sessions, access grants, provider events and outbox are not directly readable/writable by anon.
- Authenticated browser users cannot select guest contact ciphertext or provider callback payloads.
- Service role is restricted to server-side Edge Functions and never shipped to browsers.
- RPCs use fixed, narrow arguments and derive principal identity from verified server context; never trust caller-provided principal UUID.
- SECURITY DEFINER routines, if unavoidable, set a safe search_path, schema-qualify objects, validate all arguments and have execute privileges explicitly revoked from PUBLIC/anon/authenticated before granting only to the intended server role.
- Driver dispatch can see only the minimum booking details needed to quote; guest phone/contact is not disclosed before a valid assignment and explicit need.
- Access-grant token digests and phone lookup HMACs are never returned to clients.
- Do not weaken existing Auth ownership checks to make guest requests work.

## 10. Rollback strategy

Rollback must be rehearsed in a disposable restored copy.

- Feature flag disables new guest sessions and guest booking creation first.
- In-flight guest bookings are resolved or safely cancelled before removing guest paths.
- Outbox is drained or preserved for later processing; do not discard undelivered safety messages.
- Restore prior trigger/function/policy definitions from versioned migration artifacts.
- Restore prior booking constraint only after all guest bookings have been resolved or migrated.
- Preserve audit evidence, payment attempts and incident reports.
- Never delete guest principals or booking history as a shortcut.
- If rollback cannot preserve a safe booking lifecycle, stop and restore the isolated database snapshot.

## 11. Test matrix required before any live consideration

### Identity and provider
- valid signed callback accepted;
- invalid signature, expired timestamp and replay rejected;
- duplicate event returns the original result;
- phone normalization and HMAC lookup are deterministic;
- OTP brute force and resend abuse are rate-limited;
- blocked or unverified principal cannot book or access status;
- grant expiry, revocation and scope boundaries enforced.

### Booking and dispatch
- valid active service zone accepted;
- inactive or unsupported zone rejected without booking;
- missing consent or required details rejected;
- duplicate submit creates one booking;
- guest booking has exactly one owner principal;
- existing authenticated booking creation still passes unchanged;
- drivers see eligible requests but not private guest contact;
- offer acceptance is explicit, atomic and single-winner;
- stale/expired offer cannot be accepted;
- vehicle approval and assignment checks still apply;
- no assignment means no confirmed-ride message.

### Notification and safety
- outbox row commits with booking event;
- provider delivery failure does not roll back booking;
- transient delivery retries and terminal failure alerts operations;
- duplicate worker execution does not duplicate messages;
- guest can report a safety issue through scoped access;
- safety report persists if SMS/provider notification fails;
- incident escalation is auditable.

### Security and regression
- anon cannot read/write guest tables;
- authenticated user cannot access another guest booking;
- one guest grant cannot access another booking;
- no service key or OTP in browser bundle, URL or logs;
- all SECURITY DEFINER routines reviewed;
- current passenger, driver, dispatch, payment and cancellation tests pass;
- iPhone Safari and basic-phone provider sandbox tests pass.

## 12. Build sequence

1. Restore a complete backup into an isolated environment.
2. Capture exact schema, policy, trigger, function and privilege baseline from that restored copy.
3. Add the guest identity/session/provider-event/audit/outbox tables.
4. Add guest principal association and booking ownership constraint in the isolated copy.
5. Replace validation and notification triggers.
6. Implement server-side provider callback and guest operations.
7. Implement outbox worker and monitoring.
8. Add automated unit, SQL integration, RLS and provider callback tests.
9. Regression-test the existing authenticated app.
10. Test with a provider sandbox and real basic handsets across target Nigerian networks.
11. Review cost, privacy, operations and rollback.
12. Only after all gates pass, request explicit authorization for any production migration.

## 13. What is deliberately not included yet

- No production SQL was executed.
- No guest table was created.
- No booking column was changed.
- No RLS policy or trigger was changed.
- No Edge Function or provider integration was deployed.
- No USSD short code was purchased or activated.
- No SMS/voice provider was selected.
- No live guest booking is available yet.

**Next safe step:** establish a complete backup-and-restore rehearsal and identify an isolated Supabase environment. Only then convert this design into ordered, executable migration files against the exact restored schema.
