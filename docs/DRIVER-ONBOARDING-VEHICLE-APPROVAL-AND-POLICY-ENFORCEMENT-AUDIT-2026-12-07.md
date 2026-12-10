# Driver onboarding, vehicle approval, and policy-enforcement audit

**Date:** 2026-12-07  
**Scope:** Read-only review of the connected TIMOVO Supabase project and the existing driver-control functions.  
**Change status:** Documentation only. No SQL, table, policy, function, frontend, or production deployment changes were made.

## Executive finding

TIMOVO has useful baseline driver controls: a driver account begins pending and unavailable; administrators approve driver verification; four required document types must be approved before driver approval; and going online requires an active service area, an approved driver account, an accepted vehicle-arrangement value, and at least one registered vehicle.

However, the live database does not yet enforce the complete driver work-commitment and exact-vehicle safety policy. In particular, it does not have a vehicle approval state, and it does not require the exact vehicle assigned to a trip to have been reviewed and approved. This is a launch-blocking safety gap for a service that promises passengers verified vehicle identity.

## Verified current controls

1. The `drivers` table includes verification status, availability, vehicle arrangement, partner/rental arrangement details, and operating state/city.
2. The driver registration insert policy requires the authenticated user's own ID, `verification_status='pending'`, and `is_available=false`.
3. Driver approval function `admin_set_driver_verification` requires approved identity, driver's licence, vehicle registration, and insurance documents, and at least one vehicle record.
4. `driver_set_availability(true)` requires an approved driver, an active service city, an accepted vehicle arrangement, and at least one row in `vehicles`.
5. The driver document table has pending/approved/rejected review states, reviewer identity and timestamps. Driver-owned inserts are constrained to pending with no review metadata.
6. Vehicle RLS policies allow a driver to insert, select, and update their own vehicle rows. The reviewed schema has no vehicle approval status, reviewer, review timestamp, rejection reason, or approved-for-service flag.
7. `validate_driver_offer` checks driver approval, availability, operating area, and active service city, but does not check vehicle approval or bind an offer to a specific vehicle.
8. `customer_accept_driver_offer` checks the driver and offer and assigns the driver to the booking, but does not bind a vehicle.
9. `customer_get_assigned_driver_details` returns the most recently created vehicle for the assigned driver. It does not retrieve a vehicle ID saved on the booking. Therefore the returned details are not a guaranteed immutable snapshot of the vehicle actually dispatched.

## Critical gaps

### P0 — No approval lifecycle for vehicles

The vehicle table currently has no approval fields. A driver can create or update their own vehicle row under the current RLS policies. Driver approval only checks that at least one vehicle exists; it does not establish that the vehicle itself was inspected or approved.

**Required design:** vehicle status should start as pending; changes to identity/safety-critical fields should return the vehicle to pending and make it ineligible for new dispatch. Admin review must be attributable and auditable. Approval must be for a specific vehicle record, not merely for the driver's account.

### P0 — No exact vehicle binding to offer and booking

The booking and driver-offer flow does not persist a selected vehicle ID. Passenger details are fetched from the driver's latest vehicle row, which can change after acceptance.

**Required design:** bind a driver offer to one approved vehicle; on passenger acceptance, atomically persist that exact vehicle ID and an immutable passenger-facing identity snapshot. Display vehicle type, make/model, colour, registration plate, and approved photo where available before pickup. Do not expose sensitive registration documents. Any substitution must be a separate explicit passenger-consent flow, with the replacement vehicle independently approved and recorded.

### P0 — Driver standards are not yet enforced as versioned acceptance

The reviewed driver table has no policy version or acceptance record. The availability function does not require a current acceptance of driver standards or a fresh fitness-for-duty declaration.

**Required design:** maintain immutable policy versions and append-only acceptance records. Require acceptance before first online activation and again when a material policy version changes. Require a current declaration before going online and at an appropriate reactivation point. A declaration is not a medical diagnosis or proof of sobriety; it is a clear personal commitment not to drive while impaired, unfit, excessively fatigued, or unsafe.

### P1 — Vehicle update and document controls need stronger validation

The current vehicle ownership policies establish row ownership, but the audit did not establish server-side validation for all identity fields, photo evidence, duplicate plate numbers, or document-to-vehicle linkage. Client-side validation alone is insufficient.

**Required design:** validate field formats and lengths server-side; validate image MIME and size at upload; keep registration/insurance/licence evidence in private storage; link each document to a specific vehicle/application; preserve review history when resubmitted; and prevent changes to approved vehicle identity without re-review.

### P1 — Performance and discipline need fair process

No performance score or automatic driver penalty should be introduced before real trip demand, cancellations, connectivity failures, passenger misconduct, and legitimate safety exits are distinguished. A driver must be able to report a passenger threat and appeal an adverse action. A low number of trips must not automatically mean laziness, especially where there is insufficient demand.

**Required design:** measure observable, contextualized service conduct; exclude platform outages, no-demand periods, passenger-caused incidents, and justified safety exits from unfair penalties. Use warnings and proportionate restrictions, human review for serious decisions, notice of reasons, and an appeal path.

## Safe implementation sequence

1. Obtain a complete trusted backup of the database and Storage objects and prove restoration to a disposable environment. This has not yet been completed.
2. Recover and reconcile the exact migration history/source SQL before designing any production migration. Do not infer migration SQL from migration names.
3. Build a staging schema and test matrix for vehicle approval, document re-review, driver policy acceptance, fitness declaration, offer creation, acceptance, substitution, and passenger display.
4. Add a server-authoritative vehicle eligibility check to every dispatch/offer/acceptance path. Client-side checks are supplementary only.
5. Bind the selected approved vehicle to the booking in the same transaction as offer acceptance; ensure the passenger screen reads the saved snapshot, not the driver's latest vehicle row.
6. Test role boundaries, RLS, concurrent offer acceptance, stale approvals, vehicle edits during active trips, and all passenger substitution decisions.
7. Deploy only after restore proof, independent review, and explicit owner approval.

## Explicit non-changes

- No SQL was applied.
- No production data was modified.
- No driver or vehicle was approved or rejected.
- No app deployment or launch occurred.

## Decision

**NO-GO for unrestricted public driver onboarding or dispatch until vehicle-level approval, exact booking-to-vehicle binding, and enforceable driver policy acceptance are implemented and tested.**