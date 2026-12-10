# TIMOVO — Vehicle Registration, Verification and Fleet Eligibility Specification

**Date:** 2026-12-09  
**Repository:** `XpensiveMide/Timovo`  
**Branch:** `feature/timovo-live-trip-map`  
**Status:** Product and technical specification only. No code, schema, Storage or production changes.

## 1. Verified current implementation

Read-only inspection of feature-branch `index.html` (blob `436fff15d2cafb3752eaa1acc322595e224e3614`) confirmed:

- Driver dashboard has a vehicle arrangement choice: own, partner, rented/leased, or no vehicle.
- Vehicle registration currently collects only vehicle type, make, model and plate number.
- The frontend inserts those four fields plus the current driver's ID directly into `vehicles`.
- The success message says vehicle details were saved and reports the driver's verification status; it does not establish that the vehicle itself was reviewed.
- The registered-vehicle list currently displays type, make, model and plate number only.
- Existing driver document upload UI collects identity, driver's licence, vehicle registration and insurance documents. These are identity/compliance documents, not passenger-facing vehicle photographs.
- Passenger assigned-driver card currently displays make, model, type and plate, without colour, approved exterior photo or vehicle-specific approval controls.

Therefore the current registration flow is not yet a complete vehicle verification workflow. Do not describe a submitted vehicle as verified.

## 2. Driver registration experience

For each vehicle, collect:

### Required identity fields
- Vehicle category/type (car, motorcycle, van, truck, or an explicitly supported category).
- Make and model.
- Model year (where applicable).
- Exterior colour.
- Registration/plate number, normalized for matching while preserving the driver's original display format.
- Seating capacity / passenger capacity where applicable.
- Service categories the vehicle is being offered for.

### Ownership and authorization
- Arrangement: own, partner-owned, rented or leased.
- If not driver-owned: owner's authorization/consent and relationship/arrangement evidence.
- Do not treat selecting “partner vehicle” or “rented/leased” as proof of permission.

### Exterior photographs
Request clear, recent exterior photographs:
- front three-quarter view;
- rear view with plate legible;
- side view showing general vehicle condition.

Do not request or expose occupants, children, home addresses, identity cards or unnecessary personal information in these photos. Warn drivers not to photograph people or private documents.

## 3. Separate vehicle verification from driver verification

A driver may be identity-approved while a vehicle remains pending, rejected, expired or suspended. A vehicle may be approved for one service category but not another.

Recommended vehicle states:
- `draft` — incomplete driver submission;
- `pending_review` — submitted and awaiting review;
- `approved` — approved for specified service categories;
- `rejected` — not approved; show a clear reason and resubmission path;
- `suspended` — temporarily blocked pending investigation or expired compliance;
- `expired` — a required document/inspection has expired;
- `retired` — no longer offered by the driver.

Only `approved` vehicles with current required documents and an eligible driver may be assigned. Never infer vehicle approval from the driver's `verification_status`.

## 4. Admin review

Admin review should show:
- submitted vehicle identity fields;
- exterior images;
- registration and insurance document status (documents remain private);
- ownership/authorization evidence where relevant;
- duplicate plate warning and previous review history;
- requested service categories;
- reviewer identity, decision timestamp and reason.

Admin actions: approve, reject with reason, request clearer evidence, suspend, reinstate after review, or mark retired. Every action must create an audit event. A driver must not approve their own vehicle or edit the review outcome.

## 5. Storage and privacy design

- Create a dedicated vehicle-exterior-photo storage design; do not reuse `driver-documents` for passenger-facing imagery.
- Keep registration papers, insurance certificates, ownership evidence and identity documents private.
- Exterior photos may be served to the assigned passenger only through a controlled, short-lived signed URL, or through a separately approved public exterior-only image policy after privacy review.
- Never expose private identity/compliance documents via a public bucket or passenger RPC.
- Enforce file type, file size, image dimension and ownership constraints server-side; client-side checks are supplementary.
- Use opaque object paths scoped to the authenticated driver and vehicle; never trust a client-supplied path to authorize access.
- Define deletion/retention rules for rejected, retired and replaced vehicle images and preserve audit evidence as required.

## 6. Assignment and passenger approval linkage

Vehicle registration approval is not passenger consent. Before assignment:
1. Driver and vehicle must both be eligible.
2. The selected vehicle ID must be bound to the specific booking.
3. Passenger sees the booking-bound vehicle identity and approved exterior photo.
4. Passenger explicitly approves or rejects that exact assignment.
5. A vehicle, driver or identity change invalidates the previous approval and starts a new approval cycle.
6. Database trip-start enforcement checks the current approved assignment, not a frontend flag.

This specification must be implemented together with the existing booking-bound vehicle and passenger-approval contract.

## 7. Eligibility checks before going online or accepting work

A driver may only receive/accept a service request when:
- driver account is approved and not suspended;
- at least one vehicle is approved for the requested service;
- vehicle registration/insurance requirements are current;
- vehicle is not retired, suspended or already assigned incompatibly;
- vehicle type and capacity match the service;
- driver has a valid ownership/usage arrangement;
- operating city/service area is active.

If a required document expires, block new assignments and communicate the reason. Do not silently cancel an already active trip; use a documented safety/operations procedure.

## 8. Acceptance and security tests

1. Driver cannot mark their own vehicle approved.
2. Passenger cannot read vehicle registration or insurance documents.
3. Passenger only receives the exterior photo for their own assigned booking.
4. Unapproved vehicle cannot be assigned even if driver is approved.
5. Approved driver with no eligible vehicle cannot go online for vehicle-required services.
6. Partner/rental vehicle requires reviewed authorization evidence.
7. Duplicate plate submission is flagged for human review; do not auto-reject legitimate shared fleet vehicles without a controlled fleet-owner workflow.
8. Vehicle colour/photo/plate changes create a new review requirement.
9. Vehicle suspension blocks new assignment and requires controlled handling of active trips.
10. Expired insurance/registration blocks new assignments under the configured policy.
11. Wrong driver cannot upload, replace or read another driver's vehicle evidence.
12. Client-supplied storage paths cannot bypass ownership checks.
13. A failed image upload cannot leave the vehicle marked fully submitted.
14. Admin decision and reason are auditable and cannot be edited by the driver.
15. Passenger approval is separate from admin vehicle approval.
16. Legacy direct assignment and trip-start RPC calls cannot bypass vehicle eligibility or passenger consent.

## 9. Implementation order and safety gates

1. Complete and prove database, Auth and Storage backups, including object bytes and a successful restore.
2. Reconcile current schema and all hosted migration sources in the isolated environment.
3. Finalize vehicle columns/status model, audit history, document expiry rules and RLS.
4. Create dedicated exterior-photo storage controls and test signed access.
5. Add secure admin review RPCs and audit events.
6. Update driver registration and vehicle list UI.
7. Update online/dispatch eligibility checks to require an approved service-compatible vehicle.
8. Integrate booking-bound vehicle selection and passenger approval.
9. Run cross-user, role, stale/concurrent, upload, expiry, assignment, payment and trip-lifecycle regressions.
10. Review rollback and security advisors; only then prepare a separately approved production release.

## 10. Explicit non-goals

This document does not create database columns, Storage buckets or policies; upload photos; change driver status; approve real vehicles; alter dispatch; deploy frontend code; or modify production.

**Release rule:** A submitted vehicle is not an approved vehicle. A verified driver is not automatically driving a verified vehicle. A verified vehicle is not automatically approved by the passenger for a particular booking.
