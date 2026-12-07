# TIMOVO — end-to-end driver onboarding and dispatch eligibility audit

**Date:** 7 December 2026  
**Scope:** Read-only inspection of live driver, vehicle, document, offer and service-area schema; RLS; triggers; selected SECURITY DEFINER functions; and the feature-branch onboarding/dispatch frontend.  
**Status:** Findings and remediation plan only. No production database, account, document, storage object, deployment or live code was changed.

## Executive decision

**NO-GO for public driver onboarding and dispatch.**

There are meaningful server-side safeguards: new driver applications are constrained to pending/offline; driver approval is admin-gated; direct driver status tampering is guarded by triggers; going online requires an approved driver, an eligible vehicle arrangement, at least one vehicle and an active service city; and offer creation is checked by a server-side trigger.

However, the end-to-end gate is incomplete. The current system does not enforce approved vehicle identity/evidence at availability, offer creation or offer acceptance. The offer is created without a selected vehicle, and acceptance does not bind a vehicle to the booking. Driver approval checks driver-level document categories rather than current documents belonging to the specific vehicle.

## Journey findings

### 1. Driver application

Frontend:
- Signed-in user can click “Apply to become a driver”.
- Browser inserts a row with their own user ID, pending status and unavailable state.

Live RLS INSERT policy requires `id = auth.uid()`, `verification_status = 'pending'` and `is_available = false`. This is a good server-side initial-state constraint. The `drivers.id` foreign key references the caller's profile.

**Assessment:** initial application state is properly constrained by RLS. The UI is not the only protection.

### 2. Driver approval and protected fields

Live `admin_set_driver_verification` SECURITY DEFINER RPC:
- requires a signed-in member of `admin_users`;
- accepts only approved/rejected;
- on approval, requires approved identity, driver's licence, vehicle registration and insurance document rows;
- requires at least one vehicle row;
- sets driver offline.

Two BEFORE UPDATE triggers protect driver fields:
- `protect_driver_sensitive_fields` prevents non-admin callers from changing ID, verification status and created timestamp, and protects availability unless the internal transaction setting is enabled;
- `protect_driver_status` blocks non-admin verification-status changes and blocks availability changes while the old driver status is not approved.

These controls reduce direct status tampering. The approval RPC nevertheless uses driver-level documents and a mere vehicle-row existence check; it is not vehicle-specific approval.

**Assessment:** useful driver-account protection, but driver approval is not proof that a particular vehicle is approved or legally eligible.

### 3. Service-area selection

Frontend calls `driver_set_service_area`. The server validates that the selected state/city exists in `service_cities` and forces the driver offline when the area changes.

Going online and submitting offers both check that the selected service area is active. This is a good server-side area boundary.

**Assessment:** the area gate is enforced in the server paths inspected. A broader review of exact city normalization and administrative activation remains part of service-area operations.

### 4. Vehicle arrangement and registration

Driver can choose own, partner, rented/leased or no vehicle. The server-side arrangement RPC validates the allowed values and sets the driver offline for `no_vehicle`.

Vehicle registration is a direct browser INSERT of type, make, model and plate. The live RLS policy checks only that `driver_id = auth.uid()`. There is no colour or per-vehicle review state. Driver UPDATE policy permits the owner to update their own vehicle row. No vehicle DELETE policy was found in the inspected RLS list.

**Assessment:** ownership of the row is protected, but the vehicle identity and approval lifecycle are not.

### 5. Document upload and review

Driver can upload identity, licence, vehicle registration and insurance files. Frontend checks PDF/JPG/PNG and 10 MB; the private bucket has no server-side size/MIME restrictions. The document record is associated with driver ID and type, not vehicle ID/version.

Admins can open a five-minute signed URL and directly update review fields. Driver approval then checks one approved row for each category, with no expiry or vehicle-specific association.

**Assessment:** the four-category checklist is not a vehicle verification process. Evidence needs exact vehicle binding and validity dates, plus storage-side enforcement and a narrow review RPC.

### 6. Going online

The browser checks driver approval, an eligible arrangement and a count of registered vehicle rows.

The authoritative `driver_set_availability(true)` RPC checks:
- signed-in caller has an approved driver row;
- arrangement is own/partner/rented-leased;
- at least one vehicle row exists;
- matching Nigerian service city is active.

It does **not** check vehicle approval status, exact selected vehicle, vehicle document validity, or approved ownership/lease evidence.

**Assessment:** online gating is server-enforced, but the vehicle condition is too weak. It currently means “a vehicle row exists,” not “a current, reviewed vehicle is ready for dispatch.”

### 7. Receiving and submitting offers

The frontend loads pending bookings in the driver's operating city and lets the driver enter a fare. It inserts `booking_id`, `driver_id`, and `offered_fare` directly into `driver_offers`.

The offer INSERT RLS policy checks that the row's driver ID equals the signed-in caller. A BEFORE INSERT trigger `validate_driver_offer` then:
- requires the caller to be the driver;
- checks fare minimum;
- locks the booking and driver;
- checks driver approval, availability, service-area match and active city;
- checks booking is pending and not the driver's own;
- forces offer status to pending.

This is a meaningful server-side gate. But the trigger does not check for an approved vehicle, document validity, selected vehicle ID or a vehicle version. The `driver_offers` table has no vehicle ID.

**Assessment:** offer eligibility is not merely client-side, but it still fails the exact vehicle approval requirement.

### 8. Passenger acceptance

The acceptance RPC locks booking, driver and offer and validates customer ownership, pending booking/offer, approved and available driver, and active matching service city. It binds the driver and agreed fare, rejects competing offers and takes the driver offline.

It does not lock or validate a vehicle, bind a vehicle ID, or store a vehicle identity snapshot. The passenger details RPC later retrieves the driver's latest vehicle row, not the vehicle that was used for the accepted offer.

**Assessment:** the core dispatch transaction protects the one-driver-wins race, but does not guarantee the vehicle the passenger is expecting.

## Key gaps and priorities

### P0 — block before launch
1. Vehicle-specific approval lifecycle and reviewer history.
2. Exact vehicle selection on offer and vehicle ID/version validation at acceptance.
3. Immutable booking vehicle identity snapshot including type, make, model, colour and plate.
4. Vehicle-specific registration/insurance/ownership evidence with expiry and revocation handling.
5. Server-side eligibility checks in availability, offer insertion and acceptance.
6. Passenger-approved substitution flow; no silent replacement.
7. Storage-side document limits, content validation and least-privilege grants.

### P1 — onboarding quality and operations
1. Clear driver application progress: submitted, documents incomplete, under review, approved, rejected, suspended.
2. Show each document's review status and correction reason; avoid generic approval language.
3. Make clear that approval is for the driver account and separately for each vehicle.
4. Provide appeal/re-submission with decision history.
5. Verify contact details and account restrictions before enabling sensitive actions.
6. Ensure admin decisions have a reason, reviewer identity and immutable audit event.
7. Add tests for own/partner/rented vehicle evidence separately.

## Required end-to-end tests

1. A normal customer cannot create a driver row for another user or start approved/online.
2. A driver cannot change their own verification status, protected ID or creation time.
3. A non-approved driver cannot go online even with a vehicle.
4. An approved driver with no vehicle cannot go online.
5. An approved driver with only pending/rejected/suspended/expired vehicles cannot go online.
6. A driver cannot offer on a booking while offline, unapproved, or outside the active service area.
7. A driver with an approved vehicle must select that exact vehicle for an offer.
8. An unapproved, expired, suspended or changed vehicle cannot be used by an existing stale offer.
9. Acceptance revalidates and locks the selected vehicle and its approval/version.
10. Passenger sees the exact booking snapshot, not the driver's latest vehicle.
11. Changing a plate or colour invalidates vehicle approval and does not rewrite historical booking identity.
12. Concurrent acceptance and vehicle suspension cannot result in an invalid accepted assignment.
13. Partner and rented/leased arrangements require evidence tied to the vehicle and valid dates.
14. All tests cover direct API/RPC calls, not only disabled buttons or browser form validation.

## Safe implementation sequence

1. Recover exact live migration provenance and complete a verified database plus Storage backup/restore.
2. Build the vehicle approval/evidence/booking binding model in an isolated staging project.
3. Add server-side enforcement first; do not rely on UI-only restrictions.
4. Update registration, document upload and admin review screens.
5. Update offer creation, atomic acceptance and passenger/driver identity cards.
6. Run RLS, authorization, concurrency, expiry, substitution and regression tests.
7. Conduct real iPhone Safari and Android Chrome tests.
8. Only after all other payment, emergency response, privacy, recovery and operational gates pass, consider a limited pilot.

## Release decision

**NO-GO.** The driver account approval and active-area checks are meaningful protections, but vehicle verification is not independently enforced through dispatch. The platform cannot yet prove that the vehicle shown to a passenger is the vehicle approved and assigned to their booking.

No production migration, database write, policy change, storage operation, account update, deployment or live trip was performed.
