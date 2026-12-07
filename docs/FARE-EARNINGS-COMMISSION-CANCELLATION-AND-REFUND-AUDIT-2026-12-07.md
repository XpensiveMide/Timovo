# TIMOVO fare, driver earnings, commission, cancellation, and refund safety audit

**Date:** 2026-12-07  
**Scope:** Read-only review of live public schema and server-side cancellation/fare/payment-related function definitions. This supplements the earlier payment-integrity audit; it does not replace a full payment-provider reconciliation test.  
**Change status:** Documentation only. No customer, driver, booking, offer, or payment rows were inspected or modified. No financial function or production setting was changed.

## Executive assessment

**TIMOVO has a useful driver-proposed fare and passenger-acceptance foundation, but it does not yet have a verified end-to-end earnings, commission, refund, or cancellation-settlement system. Do not collect real money or promise automatic driver payouts until the financial ledger and cancellation rules are implemented and tested.**

The booking stores an agreed fare and currency. The selected driver offer becomes the agreed fare when accepted. The inspected booking schema has cancellation actor, reason, timestamp, and trip lifecycle timestamps. The inspected schema does not expose a driver earnings ledger, platform commission ledger, payout ledger, cancellation-fee record, or refund-case table.

## Verified fare and payment foundations

- `driver_offers.offered_fare` is the driver's proposed amount.
- `customer_accept_driver_offer` assigns the selected offer's fare to `bookings.agreed_fare`.
- Bookings default currency to NGN.
- The payment-attempt table stores booking, payer, provider/reference, idempotency key, amount, currency, status, amount refunded, failure code, and payment/refund timestamps.
- The earlier payment-integrity audit found a unique idempotency key and unique non-null provider/reference constraints, but no canonical atomic booking-paid finalization, durable webhook inbox, or fully reconciled refund lifecycle.

This supports a negotiated trip price, but it is not proof that a driver's net earnings or TIMOVO's revenue are calculated, reserved, or paid correctly.

## Cancellation behavior verified

Three SECURITY DEFINER cancellation functions were inspected:

### Customer cancels before assignment
`customer_cancel_pending_booking`:
- Requires the signed-in customer to own the booking.
- Requires a reason between 5 and 300 characters.
- Only permits a pending booking with no assigned driver.
- Marks the booking cancelled and rejects its pending offers.

### Customer cancels an assigned trip
`customer_cancel_assigned_booking`:
- Requires the signed-in customer to own the booking.
- Requires an assigned trip in accepted or arrived status.
- Requires a reason between 5 and 300 characters.
- Marks the booking cancelled and rejects any pending offers.

### Driver cancels an assigned trip
`driver_cancel_assigned_booking`:
- Requires the signed-in driver to be the assigned driver.
- Only permits accepted or arrived status.
- Requires a reason between 5 and 300 characters.
- Marks the booking cancelled and rejects pending offers.

### Important gaps
- The inspected cancellation functions do not create a cancellation-fee calculation or refund request.
- They do not write a driver compensation or lost-time payment record.
- They do not update a financial ledger or record who owes whom.
- They do not visibly restore the driver's availability after cancellation. Since acceptance marks the driver unavailable, this may leave the driver offline until another action changes availability.
- These functions do not allow cancellation after trip start; an in-progress safety exit and post-start cancellation/refund path must be handled separately.
- No explicit cancellation reason taxonomy, fee waiver decision, dispute state, or appeal record was visible in the inspected booking fields.

## P0 — No verified immutable financial ledger

No driver earnings, platform commission, payout, or adjustment ledger was found among the inspected public table names/columns.

**Risk:** a payment attempt alone is not an accounting system. Without a ledger, the platform cannot reliably explain gross fare, fees, net driver earnings, refunds, reversals, adjustments, or payout status.

**Required control:** create an append-only double-entry or equivalently auditable ledger. Every financial event must have a unique source event and idempotency key. Never overwrite a paid amount to represent a refund; record separate refund and reversal entries. Reconcile ledger totals against provider settlement reports and bank/payout confirmations.

## P0 — Fare amount, commission and net earnings must be explicit before collection

The accepted driver offer becomes the booking's agreed fare. No verified commission policy or calculation was found in the inspected schema/functions.

**Risk:** drivers may expect the full agreed fare while TIMOVO or a payment provider deducts an undisclosed amount. A fee introduced later could create disputes and distrust.

**Required control:** show the passenger the final total and show the driver a clear breakdown before acceptance/payment:
- Agreed trip fare
- Any separately disclosed passenger service fee
- Any driver commission, if applicable
- Payment-provider fee treatment
- Driver net amount
- Currency and rounding rules

Do not silently change the driver's offer or deduct an undisclosed commission. The business owner must approve the commission policy before implementation; this audit does not invent a rate.

## P0 — Cancellation and refund decisions are not financially connected

The inspected cancellation RPCs update booking/offer state but do not visibly create a refund or financial adjustment.

**Risk:** a booking can be marked cancelled while a payment is successful, pending, or later confirmed by a delayed webhook. The passenger may be owed money, while the driver may be owed compensation depending on the trip stage and fault determination.

**Required control:** make cancellation and payment finalization coordinate through one booking-level financial state machine. Record payment captured, cancellation requested, fee decision, refund requested, provider refund reference, refund confirmed/failed, and reconciliation status. A cancellation must never imply a refund has completed unless the provider confirms it.

## P1 — Driver availability after cancellation

Acceptance sets the selected driver unavailable. The inspected customer/driver cancellation functions do not restore availability.

**Risk:** drivers may remain offline after a cancelled trip, reducing supply and causing confusion.

**Required control:** use a server-side availability reconciliation rule that checks for other active assignments, verification status, service-city activity, vehicle approval, and the driver's own online preference. Do not blindly set a driver online when one booking is cancelled.

## P1 — No compensation/dispute workflow verified

No driver compensation, waiting-time charge, no-show charge, cancellation dispute, payout dispute, or financial adjustment record was found in the inspected tables/functions.

**Required control:** establish fair rules for passenger cancellation, driver cancellation, passenger no-show, driver no-show, late arrival, route/destination changes, safety exits, and provider/payment failure. Require evidence, reason codes, review ownership, deadlines, and appeals. Do not automatically punish either party based only on a cancellation count.

## P1 — Fare-change and trip-stage rules need a single immutable record

The agreed fare is stored on the booking, but no separate immutable fare quote/acceptance history was identified in this review.

**Required control:** retain the original driver offer, passenger acceptance, agreed amount, currency, timestamps, and any mutually approved change as immutable events. Any route/destination or service change that changes price must be shown to both parties and accepted before charging more.

## Required financial and cancellation test plan

1. Passenger cancels pending booking with multiple pending offers.
2. Passenger cancels after driver acceptance but before arrival.
3. Driver cancels after acceptance but before arrival.
4. Driver availability is reconciled after each cancellation without overriding another active assignment.
5. A payment succeeds immediately before cancellation.
6. A payment webhook arrives after cancellation.
7. A payment provider times out but later confirms a charge.
8. A refund request is repeated after a lost response.
9. Provider refund fails or is only partially completed.
10. Two cancellation/payment operations race on the same booking.
11. A driver and passenger dispute who cancelled and why.
12. Fare changes after offer acceptance are rejected unless both parties accept a new quote.
13. A trip completes but the payment webhook is delayed or duplicated.
14. Commission and net earnings match the ledger and provider settlement exactly.
15. Rounding and currency handling are tested for all supported service types.

Use isolated staging accounts and provider test mode. Assert database ledger entries and provider state, not only what the app displays.

## Safe implementation order

1. Complete and test database plus Storage backups and recovery.
2. Recover exact migration provenance before changing the schema.
3. Approve a transparent fare, commission, provider-fee, cancellation, and driver-compensation policy.
4. Design immutable fare acceptance and an append-only financial ledger.
5. Implement atomic payment finalization, durable webhook inbox, idempotent refunds, and reconciliation.
6. Connect cancellation/safety-exit state transitions to payment and compensation decisions.
7. Implement driver availability reconciliation after completion and cancellation.
8. Add a customer/driver dispute and appeal workflow with audit trail.
9. Test duplicate, delayed, partial, reversed, and out-of-order payment events in staging.
10. Obtain explicit approval before production migrations, live payment activation, or deployment.

## Explicit non-changes

- No financial or customer/driver rows were queried.
- No payment provider was contacted and no charge/refund/payout was initiated.
- No fare, commission, cancellation, or availability policy was changed.
- No SQL function, table, index, policy, trigger, or deployment was modified.

## Release gate

**No live payment collection, commission deduction, driver payout promise, cancellation fee, or automatic refund should be enabled until the immutable ledger, atomic payment finalization, provider-confirmed refunds, transparent fee policy, and cancellation reconciliation are implemented and independently tested.**