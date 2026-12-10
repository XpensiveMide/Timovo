# TIMOVO — Deployed Edge Function and Payment Lifecycle Compatibility Review

**Date:** 2026-12-09  
**Repository:** `XpensiveMide/Timovo`  
**Supabase project:** `xgtqeoeuxlvqwyqyolki`  
**Scope:** Read-only retrieval of all currently deployed Edge Function metadata and source.  
**Status:** Review only — no function deployment, secret change, payment, or database write.

## 1. Deployed function inventory

The Supabase project currently lists exactly two active Edge Functions:

| Function | Version | JWT verification | Purpose |
|---|---:|---|---|
| `trip-payment-checkout` | 3 | Enabled | Authenticated customer starts Paystack checkout |
| `paystack-webhook` | 2 | Disabled | Receives provider webhook, verifies signature and transaction |

No deployed USSD, SMS, IVR, guest-booking, AI-booking, dispatch, or vehicle-approval Edge Function was listed. This confirms that the any-network/USSD design remains a proposal, not an implemented booking channel.

## 2. `trip-payment-checkout` source review

Verified behaviour:
- accepts POST and handles CORS preflight;
- reads Paystack and Supabase credentials from server environment variables;
- requires a bearer token and verifies it with Supabase Auth `getUser(token)`;
- requires the authenticated user's email;
- validates a booking ID and idempotency key;
- uses a server-side service client to read the booking;
- checks booking ownership against the authenticated user;
- only permits checkout for an accepted booking with an assigned driver, agreed fare and NGN currency;
- creates a pending `trip_payment_attempts` row;
- calls Paystack transaction initialization;
- records the checkout URL when initialization succeeds.

The service-role key is used only inside the deployed function source and is not present in the browser code reviewed here. Do not move this key into `index.html` or expose it in client configuration.

Compatibility points for future vehicle approval:
- checkout currently requires accepted booking and driver, but there is no booking-bound vehicle field to inspect;
- once a vehicle assignment/confirmation lifecycle is implemented, the payment policy must explicitly decide whether checkout is allowed before passenger vehicle approval;
- preserve the booking-owner check and server-side fare/currency source; never trust a client-supplied amount.

Potential reliability improvement:
- the checkout flow creates a pending attempt before calling Paystack. It handles provider initialization failure by marking the attempt failed, but the result of the later checkout-URL update is not checked before returning the authorization URL. Test and handle database-update failure so the app does not return a checkout link that cannot be resumed reliably.
- the idempotency key is length-checked and stored under a unique constraint. Exercise duplicate-key and concurrent checkout scenarios in tests; do not assume every retry path is already idempotent.

## 3. `paystack-webhook` source review

Verified behaviour:
- JWT verification is disabled at the Edge Function gateway, appropriate for an external provider webhook only because the function performs its own signature verification;
- accepts POST only;
- reads raw request bytes before parsing JSON;
- supports the timestamped `Paystack-Signature` format when a webhook secret is configured, validates a five-minute timestamp window and compares HMAC-SHA512 signatures in constant time;
- supports a legacy `x-paystack-signature` HMAC-SHA512 validation path using the Paystack secret key;
- processes only `charge.success` events with a reference;
- looks up the payment attempt by provider and reference;
- returns idempotently when the attempt is already succeeded;
- rejects attempts not in pending state;
- calls Paystack's transaction verification endpoint;
- checks transaction status, reference, currency and exact expected amount;
- updates only the matching pending attempt to succeeded.

The webhook must remain unauthenticated at the JWT gateway only while this provider-signature and transaction-verification contract remains intact. Do not weaken or remove either verification layer.

## 4. Payment and trip lifecycle separation

The current payment lifecycle is a separate state machine on `trip_payment_attempts`. A successful Paystack charge updates the payment attempt; it does not by itself complete a trip or verify a vehicle.

Any future vehicle approval work must preserve the separation:
- booking acceptance and agreed fare;
- vehicle assignment and passenger confirmation;
- payment attempt and provider verification;
- driver arrival and trip start;
- trip completion, cancellation and any refund.

Do not make a Paystack webhook directly set a booking to `in_progress` or `completed`.

## 5. Items to test before changing payment/vehicle workflows

| Scenario | Required outcome |
|---|---|
| User pays for another user's booking | Checkout denied |
| Booking is pending or cancelled | Checkout denied |
| Booking has no assigned driver/fare | Checkout denied |
| Client attempts to alter amount/currency | Server uses accepted booking fare and NGN |
| Provider initialization fails | Attempt is marked failed; no false success |
| Duplicate checkout request | One resumable pending attempt; no duplicate charge |
| Duplicate webhook after success | Idempotent acknowledgement |
| Invalid or stale signature | Rejected |
| Valid signature but provider verification mismatch | Rejected; attempt not marked succeeded |
| Concurrent duplicate webhook | Only one pending→succeeded transition |
| Database update fails after provider verification | Retry/reconciliation path is documented and tested |
| Vehicle assignment changes after payment attempt | Payment and booking state remain consistent; policy is explicit |

## 6. Next backend work

Before adding USSD or guest booking:
1. finish the secure vehicle assignment and passenger confirmation migration in an isolated environment;
2. finish a unified booking lifecycle contract covering web, app, USSD and assisted phone channels;
3. create a server-side channel adapter that authenticates/authorizes guest requests without weakening existing `auth.uid()` rules;
4. design SMS delivery, rate limits, opt-in/consent, idempotency and support escalation;
5. use provider credentials only in server-side functions and verify all callbacks.

## 7. Explicit non-actions

- No Edge Function source was deployed or modified.
- No secrets were read or changed.
- No Paystack transaction or webhook was sent.
- No database rows, tables, functions, triggers, RLS policies or grants were changed.
- No production or preview deployment occurred.
