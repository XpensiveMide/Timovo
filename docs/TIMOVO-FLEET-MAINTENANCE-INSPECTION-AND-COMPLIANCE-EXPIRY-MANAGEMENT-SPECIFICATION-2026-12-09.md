# TIMOVO Fleet Maintenance, Inspection Scheduling and Vehicle Compliance Expiry Management Specification

**Date:** 2026-12-09  
**Branch:** feature/timovo-live-trip-map  
**Status:** Product and operations specification only — not an active maintenance or inspection service

## 1. Purpose

Create a reliable lifecycle for each fleet vehicle so TIMOVO can distinguish:
- identity approval;
- legal registration and roadworthiness evidence;
- insurance and other required compliance;
- scheduled maintenance;
- reported defects and repairs;
- inspection outcomes;
- temporary dispatch holds;
- reinstatement after authorized review.

A vehicle must not be dispatch-ready merely because a document was uploaded or a maintenance task was marked complete. Dispatch eligibility is determined by authoritative server-side checks against current, valid evidence and safety status.

## 2. Vehicle lifecycle

Proposed lifecycle:
1. Draft asset
2. Submitted for identity/compliance review
3. Under review
4. Approved for specified services and territory
5. Active and eligible, subject to current driver access and availability
6. Maintenance due / inspection due
7. Temporarily held for defect, expiry or review
8. Repair or evidence submitted
9. Reinspection / reviewer decision
10. Reapproved for defined services, or suspended/rejected/retired

Do not use a single generic “verified” flag to represent identity, roadworthiness, insurance, inspection and service eligibility. Each has its own evidence, owner, expiry and decision history.

## 3. Vehicle compliance register

Each canonical vehicle asset should have a scoped compliance register. Depending on vehicle class, location and applicable law, evidence categories may include:
- vehicle registration/licence;
- roadworthiness or technical inspection certificate;
- motor insurance certificate and policy details;
- commercial-use/transport permit where required;
- vehicle ownership or lawful-use evidence;
- special service permits for passenger, courier or cargo operations;
- other local statutory approvals.

Requirements must be configured by operating territory, vehicle class and service. Do not assume one national checklist covers every state, local authority or commercial use.

Each evidence record should capture:
- evidence ID and vehicle asset ID;
- evidence type and issuing authority/provider;
- document/reference number, stored privately;
- issue date and expiry date where applicable;
- territory and service scope;
- original file location in a private evidence store;
- revision number and file checksum;
- submitted by and submission timestamp;
- reviewer, decision, reason category and timestamp;
- superseded/replaced evidence relationship;
- status: draft, submitted, pending, approved, rejected, expired, revoked or superseded.

Never store raw document URLs in public vehicle profiles. Never expose a driver's or owner's raw identity documents to passengers.

## 4. Expiry rules and dispatch enforcement

Define configurable reminders, for example:
- 30 days before expiry;
- 14 days before expiry;
- 7 days before expiry;
- on expiry date;
- after expiry until resolved.

These are proposed reminder intervals, not legal grace periods. The exact intervals should be selected by TIMOVO operations.

Rules:
1. An expiry reminder does not extend validity.
2. Pending renewal does not automatically replace an expired approval.
3. An expired mandatory document blocks the affected vehicle/service from new dispatch.
4. A revoked or invalidated document immediately triggers re-evaluation.
5. A vehicle may remain eligible for one service but blocked for another only if the service-specific compliance matrix explicitly permits it.
6. Server-side offer, acceptance and trip-start paths must all recheck eligibility.
7. Frontend badges are informational and never authoritative.

The user-facing status should explain the category of missing/expired evidence without revealing private document contents.

## 5. Maintenance plan and service intervals

A vehicle maintenance plan may be based on:
- calendar interval;
- odometer reading;
- engine hours or operating hours where appropriate;
- manufacturer schedule;
- inspection finding;
- defect severity;
- service-specific operating conditions.

Do not invent universal mileage or time intervals. The fleet owner/manufacturer/qualified mechanic supplies the interval; TIMOVO records its source and effective date.

Maintenance task fields:
- task ID and vehicle asset;
- task category and description;
- due date and/or odometer threshold;
- source of interval (manufacturer, mechanic, inspection, owner policy);
- responsible person/provider;
- status: planned, due, booked, in progress, awaiting parts, completed, cancelled, overdue, disputed;
- work order and invoice references;
- parts/labour summary;
- odometer reading and evidence;
- completion date and submitted by;
- reviewer/approval if required;
- next due threshold.

The app must distinguish a scheduled task from a completed repair. A receipt upload alone is not proof that a safety-critical defect has been fixed.

## 6. Defect-to-repair workflow

1. Driver, owner or authorized manager reports a defect.
2. Case links to the canonical vehicle and, if applicable, active trip.
3. Severity is triaged. Critical safety defects place a dispatch hold immediately.
4. Fleet owner assigns a qualified repair provider or inspection.
5. Work order records diagnosis, parts and action.
6. Repair evidence is submitted.
7. A qualified reviewer determines whether independent inspection is required.
8. Safety hold is cleared only by an authorized reviewer after required evidence.
9. Dispatch eligibility is recalculated server-side.
10. Full event history remains auditable.

Owners and drivers may submit evidence, but neither may approve their own safety-critical clearance where independent review is required.

## 7. Inspection scheduling

Inspection types may include:
- statutory inspection;
- scheduled preventive maintenance;
- post-repair safety inspection;
- incident/accident inspection;
- pre-activation inspection;
- periodic fleet condition check.

The schedule must specify:
- inspection type and reason;
- vehicle and service scope;
- due date/window;
- approved inspector or facility;
- appointment state;
- checklist version;
- findings and defect severity;
- evidence/photos;
- pass, conditional pass, fail or incomplete result;
- reviewer and timestamp;
- next inspection due date.

A conditional pass must state its restrictions and expiry. A failed safety inspection blocks affected services. TIMOVO must not label an inspection facility “approved” without verifying its identity, qualifications, coverage and current status.

## 8. Odometer and maintenance integrity

Odometer values can be mistyped or manipulated. Capture:
- numeric reading and unit;
- submission time and actor;
- vehicle asset;
- optional odometer photo;
- source type (driver, owner, workshop, inspection);
- previous reading and plausibility check;
- correction history.

Flag impossible decreases or unusual jumps for review; do not silently rewrite previous readings. Do not use odometer estimates as authoritative proof without corroboration. Access to odometer history is scoped to owner/authorized manager and necessary TIMOVO reviewers.

## 9. Notifications and escalation

Send reminders only to parties who need them:
- owner: compliance and maintenance obligations;
- scoped manager: assigned assets/tasks;
- driver: vehicle access restriction or operational instruction;
- reviewer: pending inspection/evidence queue.

Each notification should link to the exact vehicle/task and include a safe summary. Avoid disclosing raw document numbers or sensitive incident details in SMS/push previews.

Notification delivery failure must not cancel a compliance record or undo a dispatch hold. The dashboard must show unresolved tasks even when a reminder was not delivered.

## 10. Fleet dashboard panels

### Compliance
- expired and dispatch-blocking;
- due soon;
- pending review;
- rejected or replacement requested;
- current by vehicle and service.

### Maintenance
- overdue;
- due this week/month;
- booked;
- in progress;
- awaiting parts;
- completed awaiting review.

### Inspections
- appointment due;
- scheduled;
- incomplete;
- failed;
- passed/conditional;
- next due.

### Vehicle status
- active and eligible;
- eligible for limited services;
- temporarily held;
- under review;
- suspended;
- retired.

Every count must be scoped to the viewer's authorized fleet and carry an as-of timestamp. Do not equate “maintenance task complete” with “vehicle eligible”.

## 11. Roles and approval boundaries

- Driver: report defects, view own vehicle access and operational restrictions, submit permitted evidence.
- Owner: manage vehicle records, arrange maintenance, submit evidence, see compliance obligations.
- Fleet manager: only assets and tasks within delegated scope.
- TIMOVO compliance reviewer: review documents and statutory evidence.
- TIMOVO safety reviewer: triage defects and approve safety-critical clearance.
- Inspector/workshop: submit inspection/work evidence only through a controlled provider role; cannot change TIMOVO approval directly.
- Admin: audited override only with a reason and separation of duties.

A fleet owner cannot self-approve a TIMOVO safety suspension or override expiry. A manager cannot access another fleet's records.

## 12. Data model and API requirements

Future implementation needs separate, versioned records for:
- vehicle compliance requirements by territory/service/class;
- vehicle evidence revisions and review decisions;
- maintenance plans and tasks;
- repair work orders and completion evidence;
- inspection appointments and outcomes;
- odometer observations;
- dispatch holds and clearance events;
- notification delivery attempts.

All writes should be server-controlled with actor, timestamp, reason, idempotency and audit linkage. Avoid a single mutable vehicle status field as the only history.

Every dispatch decision should evaluate current evidence, expiry, service eligibility, vehicle hold state, driver verification, active driver-to-vehicle authorization and conflicting trip assignment.

## 13. Privacy, retention and audit

- Store statutory/compliance evidence in a dedicated private storage area.
- Use short-lived signed access for authorized reviewers and owners.
- Passengers see only approved public vehicle identity details, never compliance documents.
- Log reads, exports, reviewer decisions and status changes for sensitive evidence.
- Keep superseded revisions and decision history according to a published retention/legal-hold policy.
- Do not let ordinary clients delete audit history.
- Minimize exact location and personal data in maintenance reports.
- Separate public exterior vehicle photos from private registration/insurance/inspection evidence.

## 14. Acceptance tests

1. Expired mandatory insurance blocks new dispatch for affected services.
2. Pending renewal does not silently extend an expired document.
3. A vehicle approved for one service is not assumed approved for all services.
4. Critical defect immediately blocks new offers at server level.
5. Notification failure does not remove the hold or compliance record.
6. Owner cannot clear a TIMOVO safety hold.
7. Repair receipt alone does not clear a critical defect.
8. Independent inspection is required where configured.
9. Conditional pass restrictions are enforced at dispatch.
10. Odometer decrease is flagged without deleting earlier evidence.
11. Manager cannot access assets outside delegated scope.
12. Passenger cannot access private compliance documents.
13. Superseded evidence remains auditable.
14. Expiry and service-specific requirements use correct territory/timezone.
15. A maintenance task marked complete does not itself mark vehicle dispatch-ready.
16. Existing customer, driver, booking, vehicle and payment paths remain compatible.

## 15. Rollout gates and current non-actions

Before implementation:
1. Complete database/Auth/Storage backup and successful restore.
2. Establish an approved isolated environment.
3. Verify applicable vehicle requirements with qualified local advisers for each launch territory and service.
4. Approve evidence types, reminder intervals, reviewer roles and retention.
5. Finalize vehicle/fleet schema and compatibility mapping.
6. Implement server-side dispatch enforcement before exposing UI controls.
7. Test expiry, concurrent dispatch, revocation, repair and reinstatement.
8. Pilot with a small verified fleet before wider activation.

**NO-GO for claiming that TIMOVO currently monitors vehicle compliance, books inspections, verifies repairs or automatically blocks expired vehicles.**

This document is a specification only. No statutory checklist, inspection interval, workshop, insurer or service provider has been invented. No SQL, RLS, storage, RPC, frontend, notification, payment or deployment change was made. Existing user accounts, bookings, vehicle records and verification data remain untouched.
