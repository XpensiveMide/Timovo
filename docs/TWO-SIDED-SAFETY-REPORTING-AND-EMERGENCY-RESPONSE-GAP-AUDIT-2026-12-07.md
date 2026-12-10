# TIMOVO Two-Sided Safety Reporting and Emergency Response Gap Audit
Date: 2026-12-07
Branch: feature/timovo-live-trip-map

**Status: read-only audit and recommendations. No production changes.**

## 1. What is already present

The live database contains `trip_safety_reports` with:
- booking ID;
- reporter and reported user IDs;
- category and description;
- status, administrator note, reviewer and review timestamps.

The existing `submit_trip_safety_report(p_booking_id, p_category, p_description)` RPC:
- requires an authenticated user;
- accepts only a passenger or the assigned driver on that booking;
- determines the other trip participant server-side;
- validates the category and description length;
- creates an open report.

The accepted categories are exactly:
- `unsafe_driving`
- `harassment`
- `identity_mismatch`
- `vehicle_condition`
- `payment_dispute`
- `property_damage`
- `other`

The database notifies the reporter and registered administrators when a report is created. Administrators can move reports to `under_review`, `resolved`, or `dismissed` with a note. Reporters can read their own reports; admins can read all reports under the current policy.

## 2. Gaps against the requested safety standard

### A. Categories do not describe all serious conduct clearly
There are no explicit categories for threats, physical assault, intimidation, discrimination, sexual harassment, coercion, suspected impairment, or emergency medical/safety events. Some may be placed under `harassment` or `other`, but this makes triage and reporting less precise.

### B. No verified urgent-response workflow
The current RPC creates an ordinary open report. It does not expose a distinct urgent severity, emergency flag, immediate safety escalation, or response-time commitment. A database notification is not proof that a human safety operator is available or has seen the alert.

### C. No explicit trip-safe-exit workflow verified
The existing cancellation RPCs only cover pending or assigned trips before the trip starts. They do not provide a verified in-progress safety exit that preserves location/evidence, stops further matching, records who initiated the exit, and safely resolves fare/payment consequences.

### D. Review states are too coarse for a full case lifecycle
The current states are `open`, `under_review`, `resolved`, and `dismissed`. There is no separately modelled urgent triage, evidence preservation, party response, appeal, restriction review, or reinstatement outcome.

### E. No anti-retaliation or restriction appeal workflow verified
The schema and RPCs inspected do not establish a dedicated appeal record, a clear no-retaliation process, or a formal passenger/driver restriction lifecycle.

### F. No proof of operational coverage
Admin notifications are generated in the database. This does not prove push delivery, email/SMS delivery, a staffed support desk, or 24/7 emergency response. TIMOVO must not promise round-the-clock human assistance until it has staffed and tested it.

## 3. Required safety design

1. Provide one shared report experience for passengers and drivers, with role-aware wording but equal protection.
2. Add explicit incident categories and severity levels. Keep free-text description bounded and sanitize all rendered output.
3. Separate urgent safety escalation from ordinary feedback. The urgent path should display local emergency-service guidance and a clear instruction not to wait for TIMOVO if someone is in immediate danger.
4. Create an auditable in-progress safety-exit operation. It must be server-authoritative, idempotent, and distinct from ordinary cancellation. Define trip status, driver availability, location retention, fare/payment handling, and notifications before implementation.
5. Keep allegations distinct from findings. A report alone must not automatically create a permanent ban.
6. Provide temporary protective restrictions for credible imminent risk, with reviewer, reason, duration, and appeal path.
7. Preserve evidence and prevent deletion by ordinary account actions while a safety case or legal hold is active.
8. Keep private incident details visible only to the reporter, reported party where appropriate, and authorized safety reviewers according to a documented disclosure policy.
9. Add audit events for report creation, severity changes, reviewer access, status changes, restrictions, appeals, and closure.
10. Establish real human support coverage and response procedures before advertising urgent in-app assistance.

## 4. Acceptance tests before any release

- Passenger can report a driver on their booking.
- Assigned driver can report the passenger on their booking.
- A non-participant cannot submit a report for someone else's booking.
- The other party cannot edit or delete the report.
- A report cannot be used to impersonate an administrator.
- Urgent report creates a distinct, traceable escalation event.
- The UI clearly says when it is contacting emergency services versus merely sending a report to TIMOVO.
- In-progress safety exit cannot be triggered by an unrelated account.
- Duplicate network retries do not create multiple incidents or multiple trip exits.
- A single unverified allegation does not automatically impose a permanent restriction.
- Temporary restrictions, appeals, review decisions, and reinstatement are audited.
- Safety evidence remains available according to the approved retention policy.
- iPhone Safari and Android Chrome flows are tested with poor connectivity.

## 5. Launch rule

The existing reporting RPC is a useful foundation, but it is **not yet a complete emergency-response or driver-protection system**. Do not describe the requested safety guarantees as active until the urgent workflow, safe trip exit, human response process, restrictions/appeals, and device tests are implemented and verified.

No SQL was applied. No production data was changed.
