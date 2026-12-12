# TIMOVO proposed commission and driver earnings model

## Product decision

The proposed starting commercial model is a balanced, driver-friendly marketplace with a **10% TIMOVO platform commission** on the completed trip fare.

- Drivers continue to set their own fare offers.
- Passengers compare offers and choose a driver; the lowest fare is not automatically recommended.
- The fare shown in a driver offer is the passenger's total trip fare. The proposed platform commission is charged on the driver side, not added as a separate passenger surcharge.
- The driver earnings estimate is 90% of the offered fare before the driver's fuel, maintenance, insurance, tax and other operating expenses.
- The commission should be earned only on a completed, non-refunded trip, not merely when an offer is sent or accepted.

## Example

For a completed trip fare of NGN 5,000:

| Item | Amount |
| --- | ---: |
| Passenger trip fare | NGN 5,000 |
| Proposed TIMOVO commission (10%) | NGN 500 |
| Driver share before operating expenses (90%) | NGN 4,500 |

The front-end driver quote form now calculates this estimate as the driver types a fare. Existing driver offers also show the estimate. Passenger offer cards explain that the displayed fare is the full trip fare and that no separate passenger platform surcharge is added by this proposed model.

## Important implementation boundary

This is currently a **transparent product estimate**, not a live money deduction or settlement feature.

The existing Paystack checkout charges the passenger the full agreed fare. The current payment flow does not yet calculate and post a 10% platform fee, transfer the driver's 90% share, or reconcile driver payouts. The UI explicitly says automatic deductions and driver payouts are not enabled yet. Do not describe the commission as active collection or the driver share as paid.

Before enabling real commission collection or driver payouts, implement and test:
1. An immutable, server-calculated fee snapshot tied to the accepted fare and booking.
2. Commission recognition only after the trip is completed and payment is verified.
3. Idempotent settlement and ledger entries, with no client-side authority over amounts.
4. Refund, partial refund, cancellation, chargeback and dispute reversals.
5. Driver payout onboarding, beneficiary verification, payout fees, settlement timing and reconciliation.
6. Clear driver-facing fee disclosure and reviewed legal/financial terms.
7. Authenticated staging tests before any production migration or payment activation.

Never derive the fee from a client-supplied percentage or trust a browser-computed payout as the amount to transfer. The server must own the authoritative calculation.

## Rollout principle

Start with the 10% proposal for the first controlled operating area, gather real driver and passenger feedback, and review the economics after actual completed trips. Keep driver earnings transparent and avoid increasing the rate until operating costs, support, safety, insurance, payment fees and driver retention are understood.
