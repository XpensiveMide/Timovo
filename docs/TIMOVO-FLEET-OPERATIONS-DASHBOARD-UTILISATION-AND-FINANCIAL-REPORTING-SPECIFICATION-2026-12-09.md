# TIMOVO Fleet Operations Dashboard, Utilisation and Financial Reporting Specification

**Date:** 2026-12-09  
**Branch:** `feature/timovo-live-trip-map`  
**Status:** Review-only product/data contract; no frontend, database or financial changes  
**Principle:** Show only authorized, reconciled and time-bounded facts. Never fabricate earnings, trip counts, utilisation or availability.

## 1. Purpose

Define the owner/fleet-manager workspace for monitoring:
- fleet status and vehicle readiness;
- driver access and operating status;
- compliance and document expiry;
- vehicle utilisation and completed work;
- financial performance once payment and settlement data are reconciled;
- exceptions requiring owner or TIMOVO action.

The dashboard is an operational view, not an authority source. Every action must be validated by server-side authorization and dispatch rules.

## 2. Navigation and mobile-first layout

Proposed compact navigation:
1. Overview
2. Vehicles
3. Drivers
4. Compliance
5. Activity
6. Earnings (only when ledger reconciliation is available)
7. Team & permissions
8. Settings

On small screens, use a compact top summary and clearly separated sections. Avoid a long scrolling page, dense desktop tables or charts with unreadable labels. Each section must have loading, empty, error, stale-data and access-revoked states.

The dashboard must not appear for a user until the server confirms active owner membership or a valid scoped manager delegation.

## 3. Overview cards and definitions

Every count must be computed from server-authorized records and include a clear as-of timestamp.

| Metric | Definition | Exclusions / safeguards |
|---|---|---|
| Total vehicles | Canonical assets in the user's authorized fleet scope | Exclude assets outside manager scope |
| Approved vehicles | Assets with current approved identity status | Suspended, expired and retired excluded |
| Dispatch-ready vehicles | Assets with at least one eligible, active authorized driver and current service eligibility | Recheck authoritative dispatch predicate; not a UI estimate |
| Pending review | Owner or vehicle submissions awaiting TIMOVO decision | Separate owner and vehicle queues |
| Compliance due soon | Approved evidence expiring within configured window | Show due date and affected service |
| Expired / blocked | Assets or services blocked by expired/rejected/suspended prerequisites | Explain safe, non-sensitive reason category |
| Active driver access | Current driver-to-vehicle grants | Not the same as drivers online or available |
| Active trips | Trips currently assigned to fleet assets in the viewer's scope | Show minimum trip detail; no passenger private data |
| Completed trips | Completed trips in selected date range | Use trip completion timestamp and deduplicate |
| Utilisation | Eligible operating time used / eligible operating time available | Only show when reliable availability intervals exist |

Do not combine pending, rejected, suspended and expired into a single “inactive” figure without drill-down.

## 4. Vehicle workspace

Each vehicle card should show:
- make, model, type, exterior colour and approved image (if any);
- masked plate number by default, with full value only to authorized users when operationally necessary;
- asset status and identity revision;
- approved service categories;
- current driver authorizations (minimum necessary identity);
- compliance status and next expiry;
- active trip indicator, if relevant;
- last verified update timestamp.

Actions depend on role and state:
- submit a new vehicle;
- edit draft/rejected revision;
- upload replacement evidence;
- view review outcome;
- request driver access;
- revoke access;
- retire a vehicle.

Do not offer direct edits to approved identity fields. Material changes create a new revision and re-review.

## 5. Driver workspace

Show only drivers who have an active or pending relationship with the fleet assets in the user's scope.

Possible fields:
- driver display name and approved profile image;
- access status per vehicle;
- requested service and operating scope;
- driver verification state as a limited status indicator;
- licence/compliance expiry state where the owner is legally entitled to see it;
- last active/online indicator only if available and appropriate;
- current assigned trip state, without passenger contact or live location by default.

Do not expose driver identity documents, private phone number, home address, unrelated trip history, passenger messages or safety-report details. A fleet manager cannot approve TIMOVO driver verification.

## 6. Compliance centre

Organize compliance by urgency:
- overdue / dispatch-blocking;
- due soon;
- pending review;
- current;
- rejected / changes requested.

For each item show:
- vehicle and affected service;
- document category;
- expiry date or review state;
- responsible owner/manager;
- safe next action;
- last updated timestamp.

A reminder is not an extension. A pending renewal does not restore eligibility. Expiry blocks affected services in the authoritative dispatch checks even if the dashboard has not refreshed.

## 7. Activity and audit timeline

Provide a scoped, chronological event list:
- vehicle submitted or revised;
- document uploaded/replaced;
- reviewer decision;
- manager invited/accepted/revoked;
- driver access requested/accepted/declined/revoked;
- vehicle eligibility changed;
- vehicle assigned or released from a trip;
- payout/settlement event only when reconciled.

Each event records actor, action, timestamp, subject, result and reason category. Do not allow client editing/deletion. Redact passenger private information and internal reviewer notes.

## 8. Utilisation and performance definitions

Do not publish utilisation until TIMOVO has reliable, auditable vehicle availability intervals and trip assignment intervals.

Possible measures:
- completed trips per vehicle;
- operating hours per vehicle;
- eligible hours available;
- utilisation percentage;
- cancellation rate by responsible party and reason category;
- driver acceptance/response metrics;
- service mix by ride, express, logistics, executive and business.

Definitions:
- **Utilisation** = occupied operating time divided by eligible available operating time, for a stated period.
- **Completed work** counts only trips with authoritative completed status.
- **Revenue** is not the same as fare, payment initiation or amount displayed at checkout.
- **Net owner earnings** require a reconciled ledger showing platform commission, provider fees, adjustments, refunds, disputes and settlement status.

Never infer idle time from absence of trips. Do not penalize drivers or owners using incomplete or biased availability data. Show sample size, date range and methodology alongside metrics.

## 9. Financial reporting gates

The current project audit found Paystack checkout and webhook handling, but no complete owner/fleet settlement ledger was verified. Therefore do not show a withdrawable balance or promise payout timing based solely on trip fares or successful charges.

Before enabling Earnings:
1. define who is merchant of record and who owes whom;
2. define fare, platform commission, tax, provider fee and adjustment rules;
3. record immutable double-entry or equivalently reconcilable ledger movements;
4. link each movement to booking, payment attempt, provider transaction and settlement batch;
5. represent pending, succeeded, failed, reversed, refunded, disputed and settled states distinctly;
6. reconcile provider settlement reports against ledger and bank payout records;
7. support partial refunds, chargebacks, failed transfers, negative balances and manual corrections with audit;
8. separate gross passenger payment from driver/fleet payable and platform revenue;
9. define currency, rounding and timezone treatment;
10. obtain legal/accounting review before live financial promises.

Until all gates pass, show “Earnings reporting not yet available” rather than mock values or a guessed balance.

## 10. Filters and date ranges

All analytics must support:
- explicit date range and timezone;
- vehicle/service filter;
- status filter;
- manager scope;
- clear definition of when a trip is counted;
- server-side pagination and aggregation.

Default date range should be explicit. Never imply that a partial current day is a complete reporting period. Avoid exposing fleet-wide statistics to a manager whose permission is asset-limited.

## 11. Data freshness and integrity

Every data panel should include:
- `as_of` timestamp from the server;
- selected date range;
- source status (current, delayed, unavailable);
- count/amount currency and unit;
- clear empty vs zero distinction.

If a source is delayed or unavailable, suppress misleading totals and display a warning. Realtime events may refresh the view but are not a substitute for authoritative server queries. Avoid double-counting retries, duplicate webhooks or repeated trip status events.

## 12. Roles and visibility

- Owner: all permitted data for their own fleet account.
- Fleet manager: only delegated assets and capabilities.
- Driver: only their own vehicle access and relevant trip/vehicle information; no owner financial dashboard by default.
- Reviewer: assigned review queue, not owner financial data.
- Admin: separate TIMOVO admin tools; not inherited from fleet membership.
- Passenger: only assigned approved vehicle identity and trip details needed for safety.

All queries and aggregate functions must enforce authorization on the server. Hiding a chart or menu item is not access control.

## 13. Required tests

1. Customer without membership cannot load dashboard or aggregate endpoints.
2. Owner A cannot query Owner B's totals by changing account IDs.
3. Manager aggregates include only delegated assets.
4. Revoked manager loses dashboard and realtime access immediately.
5. Counts reconcile with source rows for the same scope and as-of time.
6. Expired vehicle/service is not counted dispatch-ready.
7. Active driver access is not mislabeled as online/available.
8. Completed trip counts exclude pending, cancelled and in-progress trips.
9. Duplicate webhook/retry events do not double-count payment or earnings.
10. Pending payment is not shown as settled revenue.
11. Refund, dispute and reversal states reduce payable amounts correctly.
12. No earnings/withdrawal balance appears before ledger reconciliation.
13. Passenger phone, live location, private messages and raw documents are not exposed.
14. Timezone boundaries and date-range filters are correct.
15. Empty data, zero values, stale data and errors are distinguishable.
16. Account switch/sign-out clears cached owner data and subscriptions.
17. Existing customer, driver, admin, booking and payment flows remain unchanged.

## 14. Implementation sequence

1. Complete full database/Auth/Storage backup and successful restore test.
2. Use an explicitly approved disposable restored environment.
3. Finalize owner membership and permission-scope schema.
4. Implement canonical fleet assets, driver access and evidence/expiry controls.
5. Implement server-authorized read endpoints and aggregate definitions.
6. Add dashboard read-only views and cross-account tests.
7. Establish reliable availability and assignment event intervals before utilisation.
8. Build and reconcile financial ledger before earnings.
9. Add UI panels one at a time, with accurate empty/stale/error states.
10. Test authorization, reconciliation, privacy, concurrency and existing workflows.
11. Preview only after isolated tests pass; production remains separately gated.

## 15. Current status and explicit non-actions

**NO-GO for exposing a fleet dashboard, utilisation figures, earnings balances or payout promises.**

The previously inspected Dropbox recovery folders were empty. A complete database/Auth/Storage backup and successful restore have not been demonstrated. No approved isolated restored project exists. The user has no computer available for a local migration workflow.

This document is a product and data contract only. No frontend, SQL, database, RLS, RPC, payment, ledger, notification, storage or deployment changes were made. Existing customer, driver and booking records remain untouched.
