# TIMOVO driver onboarding, verification and operational-readiness audit

**Date:** 8 December 2026  
**Branch:** `feature/timovo-live-trip-map`  
**Inspected:** feature-branch `index.html`, live Supabase schema, RLS policies, driver approval/availability/service-area RPCs, relevant triggers, Storage bucket settings and aggregate live counts.  
**Method:** Read-only. No driver was contacted, no document was opened, no account or data was changed, and no production code or database changes were made.

## Executive assessment

**Partial onboarding safeguards exist, but the driver programme is not ready for public dispatch.**

Positive controls include pending-by-default driver applications, admin-only approval, four required document categories, a registered-vehicle prerequisite, active service-area checks and an approved-driver requirement before going online. A database trigger prevents ordinary drivers from changing their own verification status or protected availability fields.

Important gaps remain: vehicle approval is not separate from driver approval; documents are not linked to a specific vehicle; document expiry is not modelled; partner/rental authorization is not fully collected in the inspected UI; the private document bucket has no configured size or MIME limits; and the app does not define measurable attendance, reliability or conduct standards. There is also no documented suspension/appeal process tied to repeated service failures.

## 1. Driver application and approval

### Existing controls
- A new driver row is created with `verification_status='pending'` and `is_available=false`.
- A driver cannot change their own verification status through the ordinary driver update path. Database triggers protect verification status and protected fields.
- The admin approval RPC checks administrator membership.
- Approval requires approved documents for identity, driver's licence, vehicle registration and insurance, plus at least one registered vehicle.
- Admin approval/rejection forces the driver offline.
- Drivers can choose own, partner, rented/leased or no-vehicle arrangements. The no-vehicle arrangement keeps the driver offline.
- Driver availability RPC requires an approved driver, an eligible vehicle arrangement, at least one registered vehicle and a matching active Nigerian service city.

### Gaps
- Approval is a driver-level status. It does not prove that every vehicle the driver registers has been independently inspected and approved.
- Required vehicle registration and insurance documents are attached to the driver, not to a specific vehicle record.
- There are no visible document expiry dates, renewal reminders or automatic offline/suspension on expiry.
- The approval RPC only checks whether an approved document of each type exists; the inspected schema does not establish a current-validity date.
- No immutable application decision history or detailed reason/appeal lifecycle was found in the inspected flow.

## 2. Vehicle and partner/rental verification

- The `vehicles` table stores vehicle type, make, model and unique plate number.
- It has no individual approval status, reviewer, approval timestamp, rejection reason, expiry, colour, VIN/chassis number, inspection record or linked proof-document identifier.
- Drivers can insert and update their own vehicle rows. A vehicle row therefore means “registered”, not “independently verified”.
- The driver UI's vehicle form collects type, make, model and plate number. It does not collect colour or VIN/chassis.
- The database has fields for partner vehicle owner name/phone/permission and rental provider/agreement reference, but the inspected frontend does not collect these details in its driver dashboard.
- The approval function does not require proof of the owner's consent for a partner vehicle or a valid rental/lease agreement.

**Recommendation:** Create a distinct vehicle verification lifecycle. Each trip offer should use only an approved vehicle, and the exact approved vehicle identity should be bound to the offer and immutable booking snapshot. For partner/rental vehicles, verify authorization and validity dates. Do not treat a driver's general document approval as approval of every vehicle they add.

## 3. Document handling and privacy

- The `driver-documents` Storage bucket is private.
- The live bucket currently has no configured file-size limit and no allowed MIME-type list.
- The frontend accepts PDF, JPEG and PNG and checks a 10 MB maximum before upload. Client-side checks can be bypassed; server-side bucket restrictions are required.
- Upload path is scoped under the authenticated driver's ID, and metadata records the document type and object path.
- Drivers can see their own document status; administrators can review documents.
- Admin review uses a short-lived signed URL (five minutes) to view a document.
- The document table records review status, note, reviewer and review timestamp, but the inspected review flow does not preserve an append-only history of every decision.
- Document metadata is separate from the Storage object. Account closure/retention must handle both.

**Recommendation:** Enforce file-size and MIME restrictions in Storage, validate file signatures server-side, scan uploads where feasible, restrict reviewer access, log every access/decision, and define retention/deletion and legal-hold rules. Track issue/expiry dates and block dispatch when mandatory credentials expire.

## 4. Operating area and launch coverage

- Driver service-area changes use a server-side RPC and set the driver offline.
- The RPC only accepts a state/city pair present in `service_cities`.
- Going online checks that the selected service city is active.
- The six intended launch cities are currently active in the live service-cities table: Akure, Ado-Ekiti, Osogbo, Ibadan, Lagos and Benin City.
- The table currently contains 37 Nigerian city entries, of which 27 are active. This is broader than the six-city initial operating scope and should be reconciled with the approved pilot plan before dispatch is opened.
- The driver UI explains that requests are limited to the operating area and that new areas require operations activation.

**Recommendation:** Keep the six-city launch scope explicit. Confirm operational support, driver supply, emergency coverage and customer support independently for each city before enabling it. A database active flag is not proof that a city is operationally staffed.

## 5. Driver work standards and conduct

The inspected driver dashboard contains no explicit driver code of conduct, minimum service commitment, punctuality expectation, customer respect requirement, cancellation/no-show rules, vehicle cleanliness standard, safe-driving commitment or process for repeated inactivity. The code also has no measurable driver attendance or service-quality enforcement model.

A simple online/offline switch does not establish that a driver is working reliably. Equally, a driver should not be penalised simply for choosing to go offline or declining work.

**Recommended fair standards:**
1. Drivers choose their working hours and must keep availability truthful.
2. When online, drivers should respond to offers promptly and keep trip status accurate.
3. Drivers must not accept trips they cannot reasonably complete.
4. Repeated late cancellations, accepted-trip no-shows, unsafe conduct or abusive behaviour should be reviewed using recorded evidence.
5. Drivers must keep their approved vehicle, licence, insurance and registration current.
6. Drivers must treat passengers respectfully; passengers must also treat drivers respectfully. Threats, harassment and violence are prohibited in either direction.
7. Enforcement should use clear warnings, proportionate temporary restrictions, human review and an appeal path. Do not use an opaque “lazy driver” label or automatically suspend someone on an unverified complaint.

## 6. Live database snapshot

At inspection:
- Driver records: **1**
- Driver status: **1 approved, offline, vehicle arrangement “no_vehicle”**
- Registered vehicles: **1**
- Driver verification document metadata rows: **0**

This is an aggregate snapshot. The approved/offline row with no vehicle arrangement and zero document metadata is not evidence that the current approval process would approve a new applicant today. The live approval RPC inspected now requires the four approved document categories and a vehicle; the snapshot may reflect an older/manual state or historical process. No identity or document contents were accessed.

## 7. Required tests before pilot

- A new applicant is always pending and offline.
- A non-admin cannot approve/reject a driver or edit protected approval fields.
- Approval fails if any required document is missing, rejected or expired.
- Approval fails if no approved vehicle exists.
- A vehicle added after driver approval remains unavailable for dispatch until separately approved.
- Partner/rental vehicle consent and agreement validity are checked.
- A driver cannot go online in an inactive city, with expired documents, no approved vehicle or no valid arrangement.
- Changing operating area or vehicle arrangement safely takes the driver offline where required.
- Driver cannot accept offers when suspended, offline, on an active trip or outside the approved service area.
- Document upload rejects oversized, malformed or disallowed files server-side.
- Document review history, expiry alerts, appeals and access logs work.
- Driver and passenger conduct rules are visible and accepted before first trip.
- Reliability enforcement uses fair, measurable events and provides notice and appeal.
- City-by-city operational readiness is signed off before enabling each service area.

## 8. Release decision

**NO-GO for public dispatch remains unchanged.** Driver approval and online gating provide a useful foundation, but vehicle-level verification, credential expiry, partner/rental authorization, secure upload restrictions, conduct standards, fair enforcement and real pilot operations still need to be completed and tested.

No production changes, schema changes, document access, user contact or deployments were performed.
