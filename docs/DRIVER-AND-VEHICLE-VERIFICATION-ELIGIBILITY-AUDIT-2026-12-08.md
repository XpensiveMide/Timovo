# TIMOVO Driver Verification, Vehicle Registration and Eligibility Audit
Date: 2026-12-08
Repository: XpensiveMide/Timovo
Branch: feature/timovo-live-trip-map
Status: Read-only frontend and database review. No driver records, documents, schema, storage configuration or deployments changed.

## Executive summary

TIMOVO has a strong starting control for driver onboarding: new driver applications begin pending and offline; only administrators can change the driver's approval status; and the server-side approval RPC refuses approval until all four required document types (identity, driver's licence, vehicle registration and insurance) have an approved document record, and at least one vehicle has been registered. Approved status is also required by the availability RPC and offer-validation trigger.

However, the registered vehicle itself is not approved as an individual asset. The vehicle table contains only type, make, model, plate number and owner driver ID; it has no colour, VIN/chassis number, document links, approval state, reviewer, review time or expiry. The availability RPC checks for any vehicle row, not an approved and currently valid vehicle. The vehicle registration document is stored as a driver-level document, not linked to the specific vehicle being used for a trip. Therefore the current process verifies a driver's submitted paperwork but does not yet guarantee that the exact vehicle offered to a passenger is the exact vehicle whose registration and insurance were checked.

## Evidence reviewed

- Feature-branch `index.html`: driver application, vehicle form, document upload, driver dashboard, admin document review and driver approval controls.
- Supabase metadata: drivers, vehicles and driver_verification_documents columns, constraints, privileges, RLS policies, storage bucket and policies, approval and availability RPCs, document notification trigger.
- No actual driver records, document contents, names, plate numbers, files or personal data were queried.

## Confirmed safeguards

1. Driver application creation sets `verification_status='pending'` and `is_available=false`.
2. A database trigger protects driver approval fields; ordinary authenticated users cannot directly change their verification status.
3. The admin approval RPC verifies the caller is in `admin_users`.
4. Before approving a driver, the RPC requires an approved document record for each of four types: identity, drivers_license, vehicle_registration and insurance.
5. The same RPC refuses approval unless at least one vehicle row exists for the driver.
6. Approval/rejection forces the driver offline.
7. The availability RPC requires approved driver status, an eligible vehicle arrangement, at least one registered vehicle and an active service city.
8. The offer-validation trigger independently requires approved and available driver status and matching operating area.
9. Driver documents are stored in a private `driver-documents` bucket. Storage policies allow the owner to upload/read within their own user-ID folder and allow admins to read. The admin UI uses five-minute signed links to view files.
10. Document metadata constrains document types to the four required categories, review status to pending/approved/rejected, and object paths to the owning driver's folder.
11. Drivers can submit only their own document records in pending state with review metadata empty. Admin-only RLS governs review updates.
12. Document review changes create an in-app notification row for the driver.

## Gaps and risks

### 1. No individual vehicle approval — P0
The `vehicles` table has no review status, reviewer, review timestamp, rejection reason or expiry. Admin UI reviews driver documents and approves the driver, but no separate vehicle review workflow exists. The availability RPC checks only that any vehicle row exists.

**Risk:** a driver may register a second vehicle after driver approval and potentially use it without a separate review of that vehicle's identity, roadworthiness, registration or insurance.

**Recommendation:** implement vehicle-level pending/approved/rejected/suspended states, reviewer and timestamps, reason and expiry, plus a server-side rule that only an approved, valid vehicle can be attached to an offer/booking.

### 2. Required vehicle paperwork is not bound to a specific vehicle — P0
The four required documents are linked to the driver, not to a vehicle ID. The registration and insurance documents cannot be reliably matched to a specific registered vehicle. No vehicle ID is stored on the document record.

**Recommendation:** link vehicle registration, roadworthiness and insurance records to the exact vehicle row; validate plate/chassis identifiers against the submitted records; keep identity and driver's licence at driver level.

### 3. Vehicle identity is incomplete — P0
The vehicle table has no colour, VIN/chassis number or other distinguishing identity fields. The driver form asks only vehicle type, make, model and plate. Passenger identity details previously audited use the driver's latest vehicle, not an immutable vehicle assigned to the booking.

**Recommendation:** require colour and a suitable unique vehicle identifier; bind the exact approved vehicle to the offer/booking and snapshot its identity for the trip. A later vehicle change must never silently alter the passenger's already accepted trip details.

### 4. Vehicle updates and changes are not governed by approval lifecycle — P1
The vehicle table has an owner-only update RLS policy, but the authenticated database role currently lacks table UPDATE privilege. No vehicle update/delete trigger or admin vehicle-review path was identified. New vehicle INSERT is allowed for the owner. The absence of a supported update path is not a substitute for a controlled review process.

**Recommendation:** route vehicle edits through a controlled server-side function, mark material changes pending review, take the driver offline where appropriate, and prevent edits/deletion while a vehicle is attached to an active booking.

### 5. Document expiry and validity are not tracked — P0
Document metadata contains submitted_at and reviewed_at but no valid_from, expires_at, issuing jurisdiction or expiry reminder fields. An approved document remains approved indefinitely unless an administrator manually changes it. No automated expiry/offline mechanism was identified.

**Recommendation:** capture expiry where applicable, alert drivers before expiry, block new trips with expired mandatory documents and create a review/audit trail for renewal.

### 6. Admin review interface is not a full evidence checklist — P1
The admin UI lists submitted documents individually and permits approve/reject actions. The driver approval RPC is the actual server-side gate for all four approved categories, which is good. But the admin queue does not present a consolidated per-driver checklist with missing, duplicate, expired or superseded document states, nor a vehicle-by-vehicle evidence view.

**Recommendation:** provide one driver review case showing all required documents, validity dates, vehicle links and outstanding items before the admin can decide.

### 7. Document bucket lacks server-side size and MIME restrictions — P1
The private bucket has no configured file-size limit or allowed MIME types. The browser checks PDF/JPEG/PNG and 10 MB, but browser validation is not a security boundary. An attacker can call Storage directly.

**Recommendation:** set bucket limits and MIME allow-list server-side, validate actual file signatures where possible, and scan uploaded files before admin preview. Preserve the private bucket and owner-folder rules.

### 8. Document review update permissions are broad — P1
The authenticated role has UPDATE table privilege, with RLS restricting updates to admins. The admin policy's WITH CHECK verifies admin membership and review fields, but the policy is row-level, not column-level. No immutable review-history table or trigger was identified to preserve every decision.

**Recommendation:** restrict admin updates to review columns using column-level grants or a controlled RPC; append every review decision to an immutable audit table with reviewer, old/new state, reason and timestamp. Prevent silent reassignment or rewriting of document identity/path metadata.

### 9. No complete partner/rental vehicle authorization workflow — P1
The driver record has vehicle arrangement fields, including partner/rental references, but the visible driver form asks only whether the driver owns, borrows or rents/leases the vehicle. It does not collect the partner's authorization or rental agreement details in the visible workflow.

**Recommendation:** require owner consent/authorization and a valid rental/lease agreement for non-owned vehicles, verify the named owner/provider, and link that authorization to the exact vehicle.

### 10. Vehicle status is not checked in offer eligibility — P0
The offer-validation and availability functions check that a vehicle exists, but not that the vehicle is approved, roadworthy, insured, not suspended or bound to the booking. The acceptance flow does not bind a specific vehicle ID.

**Recommendation:** make the server require an approved, in-date vehicle at availability, offer and acceptance. The acceptance transaction must lock and snapshot the selected vehicle so a driver cannot substitute a different vehicle after the passenger accepts.

## Recommended implementation order

P0:
1. Add per-vehicle approval and validity lifecycle.
2. Bind vehicle documents to the exact vehicle.
3. Require approved/in-date vehicle in availability, offer and acceptance RPCs.
4. Add colour and unique vehicle identity, then snapshot the exact vehicle on the booking.
5. Add document expiry and automatic eligibility suspension for expired mandatory evidence.

P1:
1. Build consolidated admin driver/vehicle evidence checklist.
2. Enforce Storage file size and MIME restrictions server-side.
3. Restrict document review writes to review-only fields and preserve immutable review history.
4. Verify partner/rental owner permission and agreement.
5. Add renewal reminders and vehicle change history.

## Acceptance tests

1. A new driver starts pending and offline.
2. A driver cannot approve themselves or change their own verification status.
3. Admin approval fails if any one of the four required document types lacks an approved record.
4. Admin approval fails if no vehicle is registered.
5. A driver cannot go online with no approved, currently valid vehicle.
6. A newly added vehicle remains pending until separately reviewed.
7. A vehicle with rejected, suspended or expired insurance/registration cannot be used for new offers or trips.
8. Driver-level identity/licence documents and vehicle-specific registration/insurance are correctly linked to their respective records.
9. Passenger sees the exact vehicle (type, make, model, colour and plate) bound to the accepted booking.
10. A driver cannot substitute or edit the booking vehicle after passenger acceptance.
11. A partner/rental vehicle requires verifiable owner authorization or agreement.
12. Storage rejects disallowed file types and files over the configured size even when the client-side checks are bypassed.
13. Only admins can review documents; review decisions are immutable and attributable.
14. Expiry or suspension takes the driver offline and blocks new offers without corrupting an active trip's historical record.

## Release gate

NO-GO for public passenger dispatch until vehicle-level approval, vehicle-specific document binding, validity/expiry enforcement and exact booking-to-vehicle binding are implemented and tested. Current driver approval requires four approved driver-level document categories and at least one registered vehicle, but that is not yet equivalent to approval of the exact vehicle used on a trip. This report is documentation only; no production resources were modified.
