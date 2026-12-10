# TIMOVO — vehicle approval and immutable booking identity design

**Date:** 7 December 2026  
**Status:** Design only; no migration or production change  
**Branch:** `feature/timovo-live-trip-map`

## Purpose

Ensure a passenger sees the exact approved vehicle that will arrive, and prevent an unreviewed, substituted, or changed vehicle from being used for an accepted trip. Preserve support for drivers using their own, partner-owned, or rented/leased vehicles.

## Verified current schema facts

The live schema currently has:
- `vehicles`: `id`, `driver_id`, `vehicle_type`, `make`, `model`, `plate_number`, `created_at`.
- `bookings`: customer, service type, pickup/destination, city/state, requested vehicle type, driver, status, agreed fare and trip timestamps; no vehicle ID or vehicle identity snapshot.
- `drivers`: verification status, availability, vehicle-arrangement fields, operating area.
- `driver_offers`: booking, driver, offered fare, status and creation time; no vehicle ID.

No customer/driver rows were read. These are schema-only observations.

## Design requirements

### 1. Vehicle-specific review lifecycle

Extend each vehicle with a server-enforced lifecycle:
- `pending`: submitted or materially changed; not eligible for dispatch.
- `approved`: reviewed and eligible, subject to current documents and active driver.
- `rejected`: review failed; reason recorded; not eligible.
- `suspended`: temporarily ineligible, with reason and review metadata.
- `retired`: no longer offered for trips.

Store reviewer ID, reviewed timestamp, rejection/suspension reason, created/updated timestamps, and a monotonically increasing review/version number. Only authorized admin RPCs can approve, reject, suspend or retire. Driver edits to make/model/type/colour/plate or ownership arrangement must automatically invalidate approval and set the driver offline until re-review. Define which fields count as material changes.

### 2. Vehicle evidence and ownership/permission

Require appropriate evidence before approval:
- vehicle registration document;
- current insurance appropriate to service;
- roadworthiness/inspection evidence where legally required;
- valid driver's licence for the driver;
- owner permission/partner agreement for partner vehicles;
- valid rental/lease agreement for rented vehicles.

Keep evidence in private storage with server-enforced size/MIME constraints, content validation, access logging, expiry dates and short-lived signed URLs. Do not expose document URLs publicly. Admin decisions must record reviewer, time and reason. Expired or revoked evidence must automatically make the vehicle ineligible and notify the driver.

### 3. Exact vehicle binding at offer and acceptance

At offer creation, the server must select or receive the driver's intended active approved vehicle and store its ID on the offer. Validate:
- vehicle belongs to the offering driver;
- vehicle status is approved and not suspended/retired;
- vehicle documents are current;
- vehicle type matches the booking's service requirements;
- driver is approved, available, in the correct active city;
- vehicle is not already committed to another active trip where exclusive use is required.

At passenger acceptance, lock the booking, driver, offer and selected vehicle in a consistent lock order. Revalidate all conditions inside the transaction. Bind `bookings.vehicle_id` to that exact vehicle and snapshot passenger-facing fields at acceptance. A rejected or stale offer cannot bind a vehicle.

### 4. Immutable passenger-facing snapshot

Store a snapshot on the booking (or a separate immutable booking-vehicle snapshot table) containing:
- vehicle type;
- make and model;
- colour;
- registration/plate number;
- optional distinguishing description;
- vehicle approval/version reference;
- snapshot timestamp.

The current `vehicles` table does not contain a colour column; add it as a required field for vehicle types where colour is relevant. Do not guess missing details. Passenger details RPC must return the booking snapshot, not the driver's latest vehicle row. Protect snapshots from driver/client UPDATE. Corrections require a controlled substitution flow.

### 5. Vehicle substitution

Never silently substitute after acceptance. If a vehicle becomes unavailable or changes:
1. Driver reports the change; trip is held/offline and passenger is notified.
2. A different approved vehicle must be selected and revalidated.
3. Passenger explicitly accepts or declines the replacement before pickup.
4. Store old and new vehicle snapshots, reason, actor, timestamp and passenger decision in append-only history.
5. If declined, cancel safely under the published cancellation policy; preserve safety evidence and reconcile any payment/refund.
6. During an active trip, a vehicle change is an incident/safety event, not a normal substitution.

### 6. Availability and dispatch invariants

Going online requires at least one currently approved, eligible vehicle matching the driver's service category and current documents. Offer creation and passenger acceptance re-check eligibility; availability alone is not enough. If all vehicles expire, are suspended, or are edited, driver must be offline. A driver can manage multiple vehicles but must nominate the exact vehicle per offer.

### 7. Fair admin and audit controls

- Separate driver account approval from each vehicle approval.
- Admins cannot approve their own vehicle or documents.
- Require reason for rejection, suspension, reinstatement and substitution.
- Append-only audit events record actor, entity, old/new state, reason and timestamp.
- Restrict staff roles by least privilege; require MFA for admins where supported.
- Provide an appeal path for drivers and preserve original submitted evidence.

## Suggested future schema components (design, not executable SQL)

- Vehicle lifecycle columns on `vehicles`: `approval_status`, `reviewed_by`, `reviewed_at`, `review_reason`, `approval_version`, `colour`, `document_expiry_at` or normalized document references.
- `driver_offers.vehicle_id` with FK to `vehicles`.
- `bookings.vehicle_id` with FK to `vehicles`, plus immutable accepted identity snapshot/version.
- `booking_vehicle_events` append-only history for accepted identity and substitutions.
- A private vehicle-document metadata table tied to vehicle and document version, with expiry/review state.
- Narrow admin RPCs for review and passenger-confirmed substitution; no direct client writes to approval or snapshot columns.

Do not copy this section into a live SQL editor. It is an architectural plan only. Authoritative migration history and a verified backup/restore path are prerequisites.

## Required tests before enabling

1. Unapproved, rejected, suspended, retired, or expired-document vehicle cannot go online or submit an eligible offer.
2. Driver cannot attach another driver's vehicle ID.
3. Passenger cannot accept an offer after vehicle approval is revoked or vehicle data changes.
4. Concurrent accept attempts cannot bind the same driver/vehicle to conflicting active bookings.
5. Passenger sees the exact snapshot bound to the accepted booking even if driver later edits their vehicle profile.
6. Any material vehicle edit forces re-review and prevents dispatch until approved.
7. Passenger can decline a replacement; decline follows clear cancellation/refund rules.
8. No substitution is possible without passenger consent; active-trip changes enter safety handling.
9. Non-admin cannot approve; admin cannot approve own vehicle; every decision has a reason and audit record.
10. RLS/API tests cover anonymous, unrelated customer, unrelated driver, driver owner and admin roles.

## Rollout sequence

1. Recover all authoritative migrations and take/restore-test database plus Storage backups.
2. Implement schema and RLS in a disposable/staging project.
3. Implement admin review RPCs, vehicle document controls and audit events.
4. Update offer creation and acceptance atomically.
5. Update driver dashboard to select one approved vehicle for each offer.
6. Update passenger UI to show the bound vehicle snapshot before pickup.
7. Test own/partner/rented vehicle paths, expiry, substitution, cancellation, reconnect and concurrency.
8. Only then consider a staged pilot after emergency response, payment and operational launch gates pass.

## Release decision

**NO-GO for public launch.** This design addresses a critical identity and physical-safety gap but is not implementation or verification. No live database objects, customer/driver data, production settings or deployment were changed.
