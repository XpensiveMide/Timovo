# TIMOVO Fare Integrity and Price Lifecycle Review

Date: 2026-12-09  
Scope: Read-only review of the TIMOVO development branch `feature/timovo-live-trip-map` and live Supabase schema/function definitions. No booking, offer, payment, account, or configuration records were changed. No payment provider calls or test charges were made.

## Executive summary

TIMOVO's intended fare model is present: a passenger submits a request without naming a price, a driver sends a quote, and the passenger accepts a specific quote. The database acceptance function copies the selected offer's amount into `bookings.agreed_fare`; the Paystack checkout flow reviewed separately derives its charge from that agreed fare and checks NGN.

The core model is promising, but it is not yet a complete fare-integrity system. The current controls do not establish a product-level fare ceiling, quote expiry, a complete immutable fare history, or a service-specific price basis. The booking currency is set to NGN by the current browser but is not constrained by a bookings currency check or normalized by the insert trigger. These issues should be resolved and tested before paid public operations.

## What is working

1. **Passenger cannot set the live fare through the current form.** The booking form submits `customer_offer: null`; the database insert trigger also resets `new.customer_offer := null`.
2. **Driver quote ownership and eligibility are server-checked.** The offer trigger requires the signed-in user to be the quoted driver, checks approved/available status, same operating state and city, active service area, and pending/unassigned booking.
3. **A passenger must own the booking to accept.** `customer_accept_driver_offer` checks `auth.uid()` against the booking customer, locks the booking, driver and offer, and verifies that the offer is still pending.
4. **The accepted amount comes from the selected database offer.** The function sets `bookings.agreed_fare = v_offer.offered_fare`; it does not trust a client-submitted acceptance amount.
5. **The booking and offer have basic database constraints.** `agreed_fare` must be at least ₦100 when present; driver-offer trigger requires at least ₦100; amount columns use `numeric(12,2)`.
6. **One offer row per driver per booking is enforced.** Unique index `driver_offers_booking_driver_unique` prevents duplicate rows for the same driver and booking.
7. **Payment checkout has an independent server-side amount check.** The separately reviewed Paystack flow reads the agreed fare from the database, requires NGN, and validates the provider transaction amount/currency before treating payment as successful.

## Findings and risks

### P1 — Booking currency is not constrained at the database boundary

The current browser writes `currency: "NGN"` and the table default is NGN, but the `bookings` table has no currency CHECK constraint in the reviewed constraints, and `validate_booking_location()` does not overwrite or validate currency. A direct authenticated insert that satisfies RLS could therefore store a non-NGN currency even though the current UI does not offer that choice. The checkout function rejects non-NGN, so this can create a booking that cannot use the current payment flow.

**Recommendation:** normalize booking currency to NGN in a server-side trigger or booking-creation RPC and add a database CHECK constraint for NGN. If multi-currency is introduced later, use an explicit supported-currency allow-list and currency-aware payment logic rather than accepting arbitrary text.

### P1 — No product-level upper fare limit or route-based reasonableness check

The offer trigger rejects values below ₦100, but no business maximum or route/service plausibility check was found. `numeric(12,2)` imposes a technical storage ceiling, not a sensible fare policy. A valid driver could quote an extreme amount, and the customer interface would present it for acceptance.

**Recommendation:** introduce a transparent per-service and/or distance-based maximum with an admin-configurable launch policy, show the passenger the full quote before acceptance, and provide a report/dispute route for suspicious quotes. Do not silently cap or rewrite a driver's quote.

### P2 — Fare values allow fractional kobo-style amounts

Fare columns are `numeric(12,2)`, while the current browser number input uses a ₦50 step only as a user-interface hint. Server-side validation does not enforce whole-naira increments. Decimal values may therefore be stored and accepted even though the current UI implies rounded fare increments.

**Recommendation:** decide and document whether TIMOVO supports fractional naira amounts. If not, enforce whole-naira amounts in the database/service layer, not only with the browser input. Keep Paystack's kobo conversion explicit and tested.

### P1 — No quote expiry or explicit quote validity period

Driver offers have `created_at` and statuses pending/accepted/rejected, but no expiry timestamp or expiry process was identified. Acceptance checks pending status, not quote age. A stale quote can remain available for acceptance if the booking remains pending.

**Recommendation:** add a server-enforced expiry policy, store `expires_at`, and make acceptance reject expired quotes even if a scheduled cleanup has not run. Expiry must be based on server time.

### P2 — Rejected offers cannot be replaced by the same driver

The unique index on `(booking_id, driver_id)` is unconditional. A rejected offer row remains, so the same driver cannot submit a revised quote for that booking. This limitation was also observed in the dispatch reliability review.

**Recommendation:** decide whether one quote per driver is the intended permanent rule. If drivers may revise, retain immutable quote history and use a separate current-offer pointer or a versioned offer model; do not delete the old rejected quote to make room.

### P1 — No complete immutable fare-change history

The accepted amount is copied into `bookings.agreed_fare`, and offers have statuses, but the reviewed schema does not provide an immutable event ledger covering quote sent, revised, accepted, expired, rejected, fare changed after acceptance, cancellation, payment, refund, and reason/actor. The offer table alone does not explain all later financial adjustments.

**Recommendation:** add append-only fare/payment events with actor, timestamp, amount, currency, booking, offer/payment reference, and reason. Restrict ordinary clients from editing or deleting event rows. Any post-acceptance fare change must require explicit passenger re-approval and a new auditable event.

### P1 — One generic booking form is used for materially different services

The current booking form collects pickup, destination, state/city, one vehicle/delivery selector and phone number for Ride, Express, Logistics, Executive and Business. It does not collect the parcel dimensions/weight/value, delivery contact, cargo type, truck capacity, loading requirements, waiting time, toll/extra-stop rules, or executive/business-specific service terms needed to make quotes comparable.

**Recommendation:** retain the unified TIMOVO experience but present service-specific fields. Before a driver quotes, both parties should see the job scope and any included/excluded costs. Do not imply an AI-generated price or ETA until it is backed by validated route, availability and pricing data.

### P2 — Fare acceptance is clear in code but the customer-facing cost breakdown is thin

The passenger can see the driver quote and accepted fare. The current fare display does not provide a structured breakdown for base fare, distance/time components, waiting, tolls, service fees, discounts, or total payable. The current NGN-only model also has no documented rounding/tax/fee presentation rules.

**Recommendation:** display one clear total and itemized components before confirmation, identify who receives each fee, and freeze the accepted total for checkout. Any later adjustment must be separately explained and approved.

## Recommended release gates

- Enforce NGN at the database boundary until additional currencies are deliberately supported.
- Decide and enforce fare precision and a reasonable per-service upper bound.
- Add server-side quote expiry and acceptance checks.
- Decide whether a driver can revise a rejected quote; preserve history either way.
- Add immutable fare and payment event history.
- Collect service-specific job details before driver quoting.
- Show passenger a full quote and total-payable breakdown before acceptance.
- Add automated tests for below-minimum, above-policy-maximum, decimal precision, non-NGN booking, stale quote, duplicate quote, concurrent acceptance, fare mutation after acceptance, and payment amount mismatch.
- Run these tests in a backed-up preview environment with test payment credentials only. Do not test against real customer funds.

## Evidence reviewed

- Development-branch `index.html`: booking form sets `customer_offer: null` and `currency: "NGN"`; driver offer input has `min=100` and `step=50`; offer insert sends `offered_fare`.
- `validate_booking_location()`: clears customer_offer but does not normalize currency.
- `validate_new_booking()`: verifies customer ownership, active city and sets pending/unassigned booking; no currency validation.
- `validate_driver_offer()`: validates authenticated driver, approved/available status, operating area, pending booking and minimum ₦100.
- `customer_accept_driver_offer(p_offer_id)`: locks booking/driver/offer, checks customer ownership and pending offer, then sets agreed_fare from the selected offer.
- Database constraints and indexes: fare columns `numeric(12,2)`; booking agreed_fare minimum ₦100; offer minimum enforced in trigger; one driver-offer row per booking/driver; payment attempt amount minimum ₦100 and currency NGN.
- Previously completed Paystack checkout/webhook review: server-side agreed-fare lookup and provider amount/currency verification, with separate duplicate-checkout, concurrency, late-webhook and refund risks documented there.

## Limitations

This was a static code/schema/function review. No live customer/driver rows were inspected, no malicious quote was submitted, no SQL write was performed, and no Paystack transaction was initiated. Recommendations require a separate design and backup gate before implementation.
