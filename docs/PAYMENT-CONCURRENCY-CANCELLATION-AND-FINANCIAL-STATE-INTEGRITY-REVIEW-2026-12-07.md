# TIMOVO — payment concurrency, cancellation races and financial-state integrity review

**Date:** 7 December 2026  
**Scope:** Read-only review of active Supabase Paystack Edge Function source, live payment-attempt schema/constraints/RLS/grants, booking payment-related columns, cancellation RPCs and payment-attempt inventory.  
**Status:** Audit only. No payment, refund, payout, test charge, database write, secret access, function deployment or production configuration change was performed.

## Executive decision

**NO-GO for live passenger payments or public ride launch.**

The existing checkout has useful protections: it authenticates the customer, derives the amount from the accepted booking, uses NGN, stores a unique provider reference and checks the provider transaction independently in the webhook. The payment-attempt table is readable by its payer and not directly writable by ordinary authenticated users.

But the live implementation still has material gaps in concurrency, cancellation races, canonical payment state, accounting, refunds and reconciliation. The live payment-attempt table currently contains **zero rows**. Therefore there is no recorded production payment history in this table to demonstrate that successful charges, duplicate webhooks, refunds or failure recovery have been exercised. This is not proof that no external Paystack transactions exist; provider-side reconciliation was not performed.

## 1. Active payment functions

Live Edge Functions inspected:
- `trip-payment-checkout`: ACTIVE, version 3, JWT verification enabled.
- `paystack-webhook`: ACTIVE, version 2, JWT verification disabled for provider delivery.

The function source was read directly from the live Supabase project. The repository paths previously expected for these functions were not found in the inspected GitHub branch, so the live deployed function source is the source of truth for this review. Reproducible source control and deployment provenance remain a separate release requirement.

## 2. Checkout protections that are already present

The checkout function:
- validates the caller's bearer token with Supabase Auth;
- checks that the booking belongs to that caller;
- permits payment only for an accepted booking with an assigned driver, an agreed fare and NGN currency;
- calculates the charge from the database `agreed_fare`, not an amount submitted by the browser;
- rejects unsafe kobo integer values and fares below the configured minimum;
- creates a random TIMOVO provider reference and a pending payment-attempt row;
- sends the request idempotency key to Paystack;
- reuses a pending attempt when it already has a stored checkout URL;
- returns a provider error if initialization fails.

These are important controls and should be retained.

## 3. Checkout concurrency and idempotency gaps

The function reads the latest pending attempt and then, in a separate request, inserts a new attempt. There is no transaction/row lock spanning the booking state check and active payment-intent creation.

The schema has a globally unique idempotency key and a unique provider/reference index. It does **not** enforce one active pending attempt per booking/payer. The browser creates a fresh random idempotency key for each checkout invocation. Two quick taps or parallel requests can therefore use different keys and race past the pending-attempt lookup.

The unique idempotency key protects only reuse of the same key. It does not make the overall booking payment intent atomic.

**Required:** create a server-side transactional payment-intent operation that locks the booking, checks its state and amount, and returns the one current intent or creates it exactly once. Use a stable intent key per booking/payment attempt and enforce active-attempt uniqueness in the database. Add explicit handling for expired provider sessions and unknown initialization outcomes.

## 4. Checkout URL persistence

After Paystack initialization succeeds, the function updates `checkout_url` but does not inspect the update error or confirm that the row was actually updated before returning the authorization URL.

A customer can therefore be redirected to Paystack while TIMOVO has failed to persist the URL needed to resume/reconcile that attempt. A retry can then encounter a pending row with no URL and be blocked temporarily.

**Required:** check the update result and affected row. If persistence fails after provider initialization, reconcile the provider reference before retrying or creating a second attempt. Do not leave an untracked authorization session.

## 5. Webhook verification and duplicate delivery

The webhook:
- reads the raw body;
- validates HMAC-SHA512;
- checks a timestamped signature format when present and within a five-minute window;
- supports a legacy signature fallback;
- ignores non-`charge.success` events;
- finds the matching Paystack reference;
- independently calls Paystack's transaction verification endpoint;
- checks provider status, exact reference, currency and amount;
- conditionally updates a pending attempt to succeeded.

Important gaps:
- The update result checks for a database error but does not request/inspect the affected row count. A concurrent delivery may win while another delivery updates zero rows and still returns HTTP 200.
- There is no separate durable webhook-event inbox or processed-event record to support replay investigation and deterministic handling.
- No atomic database transaction ties the successful attempt to a booking payment state and accounting postings.
- The legacy signature path does not have the same timestamp freshness check as the timestamped path. Confirm the actual configured Paystack delivery contract and retain only verified compatibility behavior; do not remove it blindly.

**Required:** move finalization to one idempotent database transaction/RPC. Lock the attempt, validate its current state and immutable amount/reference/currency, write the provider event receipt, create accounting postings and update the booking payment state atomically. Duplicate delivery should return success only after verifying the canonical final state.

## 6. Canonical booking payment state is missing

The live `bookings` payment-related column inspection found fare, driver and cancellation fields, but no canonical paid/payment-status field. The browser reads payment attempts and derives a display state from the latest attempt. A succeeded attempt is not the same as a transactionally authoritative booking-payment state.

**Required:** define a booking-payment state machine, for example unpaid → payment_pending → paid, with explicit failed, cancelled, partially_refunded, refunded and reconciliation_required states as appropriate. The canonical state must be updated in the same transaction as payment finalization. Prevent a second successful collection for the same booking unless a documented split-payment model explicitly permits it.

## 7. Cancellation versus payment race

The inspected customer cancellation RPCs can cancel pending bookings or accepted/arrived assigned bookings, and the driver cancellation RPC can cancel accepted/arrived trips. These functions lock the booking and record cancellation actor, time and reason. They do not coordinate with `trip_payment_attempts`, call Paystack, mark an active payment intent cancelled, or create a refund/reconciliation case.

Checkout separately reads the booking before creating a payment attempt and contacting Paystack. There is no lock held across the external provider request. Thus cancellation and payment initialization/confirmation can overlap.

Possible outcomes include:
- a payment session is initialized just as a booking is cancelled;
- a customer pays after the booking has been cancelled;
- a cancellation occurs after payment succeeds;
- a late or duplicate webhook reports success after a cancellation;
- a cancelled trip is treated as cancelled operationally while money remains collected.

**Required:** define the financial and trip state transitions together. A payment success for a cancelled booking must create a reconciliation case and a controlled refund/hold decision. Do not silently dispatch, mark the trip paid, or tell the customer the money has been refunded without provider confirmation.

## 8. Payment table and constraints

The live `trip_payment_attempts` table contains:
- booking_id, payer_id, provider, provider_reference;
- idempotency_key, amount, currency and status;
- amount_refunded, failure_code;
- created_at, updated_at, paid_at, refunded_at and checkout_url.

Constraints enforce:
- amount at least NGN 100;
- currency NGN;
- amount_refunded between zero and amount;
- known status values;
- unique idempotency key;
- unique provider/reference where populated.

The table has a booking/created-time index. It has no verified unique active-intent-per-booking constraint, no refund-event table, no ledger, no payout/settlement table and no immutable webhook inbox.

Authenticated users have SELECT only, with a row policy restricting them to their own payer_id. Writes are held by service_role/postgres. No payment-table triggers were found in the trigger inventory.

## 9. No complete financial accounting

No verified append-only double-entry ledger, driver payable balance, platform commission record, payout batch, payout provider reference, settlement reconciliation or financial adjustment workflow was found in the inspected public schema.

A payment attempt records an attempted collection; it does not establish how much TIMOVO owes the driver, how much commission TIMOVO retains, whether funds have settled, or whether a refund/chargeback has reversed the correct amounts.

**Required:** define and publish the fee/commission rules before collecting fares. Build immutable double-entry postings for gross collection, platform commission, driver payable, refunds, chargebacks and approved adjustments. Track payout requests, provider references, settlement outcomes and reconciliation differences separately. Never derive driver earnings solely from mutable booking fields.

## 10. Refunds and disputes

The active Edge Functions inspected do not implement a verified refund request/confirmation workflow. The `amount_refunded` and `refunded_at` columns are storage fields only; they do not prove money was returned.

**Required:** server-side idempotent refund intents tied to the original successful Paystack reference; enforce remaining refundable balance; verify the provider's refund result; support pending, failed, partial and full refunds; handle duplicate provider events and chargebacks; record immutable ledger reversals; and show the customer a truthful status. A refund is complete only after provider confirmation is recorded.

## 11. Data inventory and testing evidence

The live `trip_payment_attempts` table returned zero rows during this audit. No customer payment history was exposed in this report.

This means there is no production attempt record available to use as evidence of end-to-end payment operation. No test charge, refund, provider transaction lookup or live customer record modification was performed. Paystack dashboard-side transactions and settlement reports still need a separate, authorized reconciliation before any live-money launch.

## 12. P0 release tests

1. Two simultaneous checkout requests for one booking create exactly one active intent.
2. Repeated taps and retries return the same valid checkout session/reference.
3. Provider initialization succeeds but database URL persistence fails: recovery does not create an untracked or duplicate charge.
4. A booking cancelled during checkout cannot be silently charged or dispatched.
5. A successful payment webhook delivered repeatedly creates exactly one paid state and one ledger posting set.
6. Webhook delivery concurrent with cancellation results in one deterministic reconciliation outcome.
7. A mismatched amount, currency, reference, payer or provider status is rejected and logged.
8. A late success for a failed/expired/cancelled intent creates a reconciliation case.
9. Full and partial refunds are idempotent and only marked complete after provider confirmation.
10. Chargebacks, provider reversals and payout failures reconcile to immutable ledger entries.
11. Driver payable and platform commission reconcile exactly to the collected amount.
12. A customer can see only their own payment history; a driver can see only authorized earnings data.
13. Daily reconciliation compares TIMOVO attempts/ledger against Paystack transactions and settlements.
14. All tests run in a non-production environment with provider test credentials before live charges are enabled.

## 13. Safe implementation order

1. Recover and version-control the exact deployed Edge Function source.
2. Establish a verified backup and isolated staging environment.
3. Design the canonical booking/payment state machine and immutable ledger.
4. Implement atomic payment-intent creation and finalization with database locking and idempotency.
5. Coordinate cancellation and payment outcomes.
6. Add refund, chargeback, payout and settlement workflows.
7. Add provider-event inbox, reconciliation jobs, exception queues and operator runbooks.
8. Test duplicate requests, duplicate webhooks, concurrency, outages and late events using test credentials.
9. Reconcile provider-side records and complete an independent finance/security review.
10. Only then consider enabling live payments.

## Release decision

**NO-GO for live payments.** The existing implementation is a useful checkout foundation, not a complete money-handling system. Protecting customer funds and driver earnings requires atomic state transitions, immutable accounting, refunds, payouts and reconciliation.

No production writes, charges, refunds, payout actions, secrets retrieval, function deployments or configuration changes were performed.
