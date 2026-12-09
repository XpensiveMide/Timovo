# TIMOVO GUEST PASSENGER IDENTITY AND SECURE BOOKING ACCESS DESIGN
**Date:** 9 December 2026  
**Status:** Design decision proposal only — not implemented  
**Branch:** `feature/timovo-live-trip-map`

## 1. Purpose

Define how a person can request and manage a TIMOVO trip through USSD, SMS or assisted phone booking without first creating an app login, while preserving the existing authenticated customer experience.

This design does not authorize weakening current booking ownership checks or making booking records publicly accessible.

## 2. Verified current schema constraints

Read-only inspection of the current Supabase project found:

- `profiles.id` is a UUID primary key and foreign key to `auth.users.id`.
- `profiles.phone` is nullable and unique.
- `bookings.customer_id` is required and references `profiles.id`.
- `bookings.cancelled_by` references `auth.users.id`.
- The `validate_new_booking()` trigger requires `auth.uid()` to be non-null and equal to `new.customer_id`.
- The authenticated booking INSERT policy requires `customer_id = auth.uid()`, pending status and no assigned driver.
- Booking SELECT policy is scoped to authenticated customers, assigned drivers and eligible local drivers.
- `customer_accept_driver_offer()` requires an authenticated user and verifies ownership using `auth.uid()`.
- `profiles.phone` uniqueness does not by itself prove that a caller controls that number.

These are important existing security boundaries. This design preserves them for app users.

## 3. Recommended model: distinct guest principal, same canonical booking

Do not silently create fake app users, and do not make `bookings.customer_id` nullable as a quick fix.

Introduce a separate guest booking principal for people who have not authenticated into a TIMOVO account. The canonical booking remains the single source of truth for dispatch, fares, driver assignment and trip lifecycle, but ownership is represented explicitly.

Conceptual relationship:
- Authenticated app booking: `bookings.customer_id` references the real profile; guest principal is absent.
- Guest channel booking: a guest principal reference is present; `customer_id` remains absent only after a deliberate schema migration and all affected functions/policies have been redesigned.
- Exactly one principal type must own a booking. A database constraint must enforce this XOR rule.
- An account-linked guest may later be linked to an authenticated profile only after strong verification and an auditable ownership-transfer procedure.

This is a cross-cutting migration. It must not be applied until every existing query, insert path, notification, cancellation, support case, payment, safety report, trip message and RLS policy has been reviewed for the current mandatory `customer_id` assumption.

## 4. Guest identity records

Proposed private tables (names illustrative and subject to final schema review):

### `booking_guest_principals`
- random UUID primary key;
- encrypted or otherwise protected phone/contact value, with a keyed lookup hash for matching;
- normalized country code and phone number stored separately only if necessary;
- verification method and verification outcome reference;
- verified timestamp and verification expiry;
- consent/notice version and timestamp;
- created, updated, expiry and closure timestamps;
- account-link state and linked profile ID, nullable;
- risk/abuse status and restricted-access reason.

Do not store a plaintext OTP. Avoid using a plain SHA hash of phone numbers because phone-number spaces are enumerable; use a server-held keyed HMAC for lookup and protect the encryption key separately.

### `booking_guest_access_grants`
- random opaque grant identifier;
- guest principal ID and booking ID;
- narrowly scoped permissions, e.g. view status, accept/reject fare, request cancellation;
- grant expiry, revocation and use metadata;
- created timestamp and last-used timestamp.

A grant must be high entropy, stored hashed at rest, scoped to one booking and one action set, short-lived where appropriate, revocable, and rate-limited. Do not put reusable bearer secrets in URLs or ordinary SMS text if a safer challenge flow is available.

### `booking_channel_sessions` and `booking_channel_events`
Use the separate USSD blueprint: short-lived session state and append-only, redacted provider event history. Do not treat provider session IDs as passenger authentication credentials.

## 5. Phone verification

A phone number is a contact route, not a permanent human identity. Numbers can be shared, recycled, ported or accessed by another household member.

Before creating or linking a guest principal:
1. Use a supported provider-controlled verification challenge, such as a one-time code delivered through an approved SMS/voice/USSD process.
2. Bind the verification challenge to a specific phone, purpose, session and expiry.
3. Rate-limit sends and attempts by phone, IP/provider source, device/session and risk signals.
4. Make codes short-lived, single-use and stored only as a secure verifier/hash.
5. Invalidate the challenge after success, expiry or too many failed attempts.
6. Do not reveal whether a phone number already belongs to an account.
7. Provide a safe route for shared-phone users and customers who cannot receive SMS.
8. Require a fresh verification before linking a guest history to a full app account or changing the contact number.

Do not assume that Supabase phone Auth, SMS delivery, an aggregator, sender ID or a USSD shortcode is currently configured. Confirm provider capabilities, pricing, Nigerian network reach and legal terms first.

## 6. Booking authorization

A guest access grant must not make a booking publicly readable.

Suggested permission boundaries:
- **Status:** return only a minimal status summary for the one booking.
- **Fare decision:** allow accept/reject only for the current valid offer and only after a fresh challenge or approved authenticated session.
- **Cancellation:** allow only under the published cancellation rules and before the relevant lifecycle cutoff; require a reason where policy requires it.
- **Driver/vehicle details:** disclose only after assignment and only the minimum information needed for safe pickup.
- **Support:** create a case tied to the booking without granting broad access to trip history.

Never authorize actions using only a booking reference, caller ID, a guessed phone number or an expired USSD session. Do not disclose a driver's personal phone number by default.

## 7. Driver offers and fare consent

The existing app flow has an authenticated `customer_accept_driver_offer(p_offer_id)` RPC. Preserve it for app users.

Add a separate server-side guest fare-decision path only after the guest identity and grant model is implemented. It must:
- resolve the guest principal and booking from the scoped grant;
- lock the booking and offer rows to avoid races;
- verify the booking is still pending and the offer is still valid;
- verify driver approval, availability, service zone and vehicle eligibility;
- record the exact offer and passenger decision;
- prevent duplicate/replayed decisions;
- ensure only one offer can be accepted;
- reject any request after expiry or booking state change;
- never accept a fare automatically because a USSD session timed out.

If the USSD screen cannot safely present the full fare and obtain explicit consent, use a secure voice callback or another verified return channel. The request stays unaccepted until the passenger makes an explicit decision.

## 8. RLS and server boundary

- Guest principal, access grant, channel session and provider event tables must not be directly readable/writable by `anon` or ordinary authenticated clients.
- Only narrowly scoped server-side functions may operate on guest records.
- Provider callbacks must be authenticated, replay-protected, rate-limited and idempotent before any booking command is accepted.
- Service-role credentials remain only in protected server-side secrets; never expose them to clients or telecom providers.
- SECURITY DEFINER functions must set a safe search path, schema-qualify objects, validate every input, check the exact grant scope, and have execute privileges revoked from roles that do not need them.
- Do not build one generic guest RPC that accepts arbitrary booking IDs and arbitrary actions.
- Staff access must be purpose-limited and audited.
- Do not log OTPs, access grants, complete phone numbers or raw provider payloads.

## 9. Booking data migration requirements

Before any DDL:
1. Inventory all foreign keys, views, triggers, functions, policies and frontend queries that depend on `bookings.customer_id`.
2. Inventory all use of `cancelled_by` and decide how guest cancellation is audited without inventing an Auth user.
3. Review payment, refund, safety report, trip review, message, notification, driver-offer and support relationships.
4. Design the principal XOR constraint and indexes.
5. Design compatibility for the current app and a rollback path.
6. Create a versioned additive migration on an isolated development project after a verified backup and restore rehearsal.
7. Test both app and guest paths under anon, authenticated and service-role contexts.
8. Do not apply schema changes directly to the only live project before a tested restore path exists.

## 10. Account linking and phone-number recycling

A guest may choose to create a TIMOVO account later. Linking requires fresh proof of control of the guest contact and the target account, conflict resolution if the phone is already registered, clear consent, and an audit record. Never merge histories merely because two records contain the same phone string.

If a phone number is recycled, the new holder must not inherit prior bookings, trip history, receipts or support cases. Expire old access grants and require re-verification. Contact change must revoke outstanding grants and notify the prior verified contact where safe and lawful.

## 11. Recovery and customer support

A customer who loses the USSD session must be able to recover the request using a safe reference plus a separate verification challenge. A lost reference must not expose trip details. A failed SMS must not cancel an otherwise valid booking. A provider timeout after backend acceptance must be recovered by idempotent retry and status lookup.

Support staff must have a documented identity-check process and must not disclose trip details to a person solely because they know the booking reference or phone number.

## 12. Test matrix

Required automated and manual tests:
- app-authenticated booking remains unchanged;
- guest can create one request after verified contact challenge;
- unverified guest cannot create a booking;
- guest cannot read another guest's booking;
- guest cannot read by guessing a booking UUID;
- booking reference alone cannot authorize actions;
- grant is booking-scoped and permission-scoped;
- expired/revoked grant fails;
- replayed provider callback creates no duplicate;
- replayed fare decision cannot accept twice;
- concurrent offers cannot produce two accepted drivers;
- guest fare rejection leaves booking unaccepted;
- guest cancellation obeys lifecycle rules;
- phone number recycled/shared does not transfer history;
- guest-to-account link requires both sides verified;
- account phone collision does not silently merge identities;
- logs and error messages do not leak secrets or full contact details;
- RLS denies direct anon access to guest tables;
- app customers and drivers cannot access guest identity tables;
- service-role endpoints enforce narrow operations and audit every action.

## 13. Decision and next gate

**Recommendation:** proceed with a separate guest principal and scoped access grants, preserving the existing authenticated app path. Do not implement this as a nullable customer ID alone and do not create shadow Auth users without a deliberate phone-verification and recovery design.

Next gate: produce a complete dependency map for `bookings.customer_id`, `cancelled_by`, driver-offer acceptance, notifications, payments, safety reports, trip messages, reviews and RLS. Then prepare an additive migration proposal for review. No schema changes should be applied until the backup/restore gate and isolated development environment are available.

## 14. Current status and non-claims

This document is a design proposal only. It does not modify Supabase, create guest accounts, verify phone numbers, connect a provider, alter existing customer bookings, enable USSD or activate ride service. No no-data booking service is currently being claimed as available.
