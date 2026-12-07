# TIMOVO — live vehicle registration, approval and assignment audit

**Date:** 7 December 2026  
**Scope:** Read-only inspection of live Supabase schema, constraints, RLS policies and selected RPC definitions; static inspection of `index.html` on `feature/timovo-live-trip-map`.  
**Status:** Findings and implementation plan only. No schema, data, user account, storage object, production setting or deployment was changed.

## Executive decision

**NO-GO for vehicle-based dispatch and public launch until vehicle-specific approval and immutable booking identity are implemented.**

The live system currently treats “a driver has at least one registered vehicle” as sufficient for online eligibility. It does not establish that the vehicle has been reviewed, is currently roadworthy/insured, is the vehicle the driver intends to use for a particular offer, or is the vehicle bound to the accepted booking.

## Verified live database facts

### 1. Current `vehicles` schema is minimal

Live columns:
- `id` UUID primary key;
- `driver_id` UUID, foreign key to `drivers(id)`;
- `vehicle_type` text, required;
- `make` text, nullable;
- `model` text, nullable;
- `plate_number` text, nullable;
- `created_at` timestamp.

There is no colour, approval status, reviewer, review timestamp, rejection/suspension reason, approval version, vehicle-document relation, expiry state, retired state or last-updated timestamp in the inspected table.

Constraints include:
- vehicle type limited to car, motorcycle, van or truck;
- unique plate number (nullable);
- driver foreign key with cascade delete.

A unique nullable plate constraint is not a complete identity/anti-fraud control: nulls remain possible, and no normalization/format or jurisdiction-aware validation was verified.

### 2. Vehicle RLS permits owner insert and update, with no approval boundary

Live RLS policies on `vehicles`:
- authenticated drivers can INSERT rows where `driver_id = auth.uid()`;
- authenticated drivers can UPDATE their own rows;
- authenticated drivers can SELECT their own rows.

No vehicle-specific admin approval policy or review lifecycle was found in the inspected policies. Driver-owned UPDATE is not constrained by a server-side approval reset because the table has no approval state to reset.

### 3. Going online checks for existence, not vehicle approval

The live `driver_set_availability(true)` SECURITY DEFINER function verifies:
- signed-in user;
- driver account approved;
- eligible vehicle arrangement (own, partner, rented/leased);
- at least one row exists in `vehicles`;
- driver's configured state/city is an active Nigerian service city.

It does **not** require a vehicle approval state, current vehicle registration/insurance evidence, a selected vehicle, or an approved vehicle-document set. Thus a registered vehicle row is currently enough to satisfy the vehicle-existence part of the online check.

### 4. Offer acceptance does not bind or validate a vehicle

The live `customer_accept_driver_offer` function locks the booking, driver and offer and validates customer ownership, pending booking/offer, approved and available driver, service area and city. It updates the booking with driver, accepted status and agreed fare; rejects competing offers; and marks the driver unavailable.

It does not select or validate a vehicle, nor write a vehicle ID or vehicle identity snapshot to the booking. The locks are useful for dispatch concurrency but do not protect a vehicle assignment that is not represented in the transaction.

### 5. Passenger identity RPC returns the driver's latest vehicle, not the booked vehicle

The live `customer_get_assigned_driver_details` RPC:
- checks the signed-in customer owns the booking;
- only returns details for an assigned active trip;
- requires the assigned driver to be approved;
- selects the driver's latest vehicle by `created_at DESC LIMIT 1`;
- returns make, model, type, plate, driver name/phone and verified flag.

It does not use a vehicle ID on the booking, verify vehicle approval, return colour, or use an immutable accepted-booking snapshot.

**Physical safety risk:** adding a vehicle after a booking is accepted can change which vehicle the passenger sees, even though the driver/booking assignment did not change.

## Verified frontend facts

### 6. Driver vehicle registration asks for only four fields

The current registration form asks for vehicle type, make, model and plate number. Colour is absent. The handler inserts directly into `vehicles` from the browser and reports “Vehicle details saved successfully.” It does not say the vehicle is pending approval because there is no per-vehicle approval lifecycle.

### 7. Driver vehicle list displays no approval or evidence status

`loadDriverVehicles()` selects only type, make, model and plate. It shows a text row for each vehicle and returns the count. It cannot show pending/approved/rejected/suspended/retired state or explain which vehicle can be used for a trip.

### 8. Driver online UI and server RPC both rely on any registered vehicle

The frontend counts registered vehicles and enables the online control if the driver account is approved, arrangement is eligible and count is greater than zero. The server RPC repeats the same broad existence check. The server is authoritative, but the eligibility rule itself is insufficient.

### 9. Passenger screen can show incomplete identity as normal

The passenger card displays make/model/type and plate, falling back to “Not provided” for a missing plate. It does not display colour. The RPC can choose the latest vehicle rather than the trip's actual vehicle.

## Additional evidence and ownership gaps

- Existing `driver_verification_documents` supports only four document types: identity, driver's licence, vehicle registration and insurance.
- The document record contains driver ID, type, object path, review status, review note, submission/review timestamps and reviewer; it has no `vehicle_id` or vehicle-version reference.
- Therefore a vehicle registration or insurance document is associated with a driver/document category, not provably with one specific vehicle.
- Partner/rented vehicle arrangement fields exist on the driver record, but no per-vehicle owner permission or rental agreement evidence binding to an individual vehicle was verified.
- Previous storage audit found the private driver-documents bucket lacked server-configured file-size and MIME restrictions; frontend file checks are not a substitute for storage-side controls.

## Required implementation design

### A. Vehicle-specific lifecycle

Each vehicle must have server-controlled status:
- pending;
- approved;
- rejected;
- suspended;
- retired.

Track reviewer, review timestamp, reason, version, created/updated timestamps and any expiry/revalidation dates. Only narrowly authorized admin RPCs may change review state. Drivers must never be able to self-approve.

### B. Complete vehicle identity

Collect and validate:
- vehicle type;
- make;
- model;
- colour;
- plate/registration number;
- optional distinguishing description;
- country/state of registration where needed;
- vehicle arrangement/ownership evidence.

Do not allow an incomplete identity to be dispatched. Normalize plate values and validate uniqueness with an appropriate jurisdiction-aware policy.

### C. Vehicle-specific evidence

Tie registration, insurance, roadworthiness/inspection (where required), partner-owner permission and rental/lease evidence to the exact vehicle and vehicle version. Store files privately with server-side MIME/size enforcement, content validation, expiry metadata, access logs and short-lived signed URLs.

### D. Material edits invalidate approval

Any change to type, make, model, colour, plate, ownership/arrangement or material evidence must:
- increment vehicle version;
- set vehicle pending review;
- prevent new offers and availability;
- take the driver offline if no other currently approved eligible vehicle remains;
- preserve the previously approved snapshot for historical bookings.

### E. Exact offer and booking binding

Driver selects an approved eligible vehicle when submitting an offer. Server validates vehicle ownership, status, documents, service compatibility, and driver/city eligibility. Store `vehicle_id` on the offer.

At acceptance, in one transaction:
- lock booking, driver, offer and vehicle in a documented lock order;
- revalidate current approval and document validity;
- reject stale or changed vehicle versions;
- bind the selected vehicle to the booking;
- write an immutable identity snapshot (type, make, model, colour, plate, approval version and timestamp);
- reject conflicting vehicle use where vehicle exclusivity is required.

Passenger identity RPC must return the booking snapshot, never “latest vehicle”.

### F. Passenger-confirmed substitution only

After acceptance, no silent vehicle changes. A substitution must require:
- a currently approved replacement vehicle;
- a server-side hold preventing pickup/start until resolution;
- passenger-visible new identity details;
- explicit accept/decline;
- append-only record of old/new snapshots, reason, actor, time and passenger decision;
- safe cancellation/refund handling if declined.

During an active trip, vehicle change is a safety incident, not ordinary substitution.

### G. Fair review and appeal

Require reviewer reason for rejection/suspension; notify driver with actionable next steps; permit appeal and re-submission. Prevent self-review and preserve evidence and prior decisions. Separate driver-account approval from each vehicle's approval.

## Required test matrix

1. Driver with no vehicle cannot go online.
2. Driver with pending/rejected/suspended/retired vehicle cannot go online or submit eligible offers.
3. Driver with one approved and one pending vehicle can select only the approved one.
4. Expired registration/insurance makes that vehicle ineligible.
5. Driver cannot attach another driver's vehicle to an offer.
6. Passenger acceptance revalidates vehicle status/version under transaction locks.
7. Vehicle changed after offer creation invalidates the stale offer or requires a fresh offer.
8. Booking identity remains unchanged if driver later edits or adds a vehicle.
9. Passenger sees colour, make, model, type and plate before pickup.
10. Missing plate/colour or mismatched vehicle blocks boarding workflow and offers safe support guidance.
11. Passenger can decline a replacement and see the cancellation/payment outcome.
12. RLS/API tests cover anonymous, unrelated customer, unrelated driver, vehicle owner and authorized reviewer.
13. Concurrent booking/vehicle assignment tests prove no double assignment.
14. Own, partner-owned and rented/leased vehicle evidence paths are tested independently.

## Safe rollout order

1. Recover authoritative migration history and obtain a verified DB plus Storage backup/restore before schema work.
2. Build schema, RLS, review RPCs and vehicle-document metadata in an isolated staging project.
3. Add server-side eligibility enforcement before enabling any new UI.
4. Update driver vehicle registration, document review and offer selection.
5. Update atomic passenger acceptance and immutable booking snapshot.
6. Update passenger and driver screens with exact vehicle identity and substitution consent.
7. Run automated RLS, concurrency, expiry, substitution and regression tests.
8. Conduct real iPhone Safari and Android Chrome pilot tests before public release.

## Release decision

**NO-GO.** The current schema and RPCs do not prove that a vehicle has been approved or that the passenger's displayed vehicle is the one assigned to the booking. This is a core dispatch identity and physical-safety requirement, not a cosmetic enhancement.

No production migration, database write, account update, document upload, deployment or live trip was performed.
