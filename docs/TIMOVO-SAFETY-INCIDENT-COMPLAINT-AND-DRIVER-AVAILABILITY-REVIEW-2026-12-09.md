# TIMOVO Safety, Incident, Complaint and Driver Availability Review — 2026-12-09

## Scope and method
Read-only review of the TIMOVO development-branch `index.html` and the connected Supabase project's public schema, relevant function definitions, RLS policies and triggers. No user rows were queried. No test reports were submitted. No SQL, app code, configuration, payments, storage objects or production resources were changed.

## Executive summary
TIMOVO has a useful first layer of trip safety reporting and emergency guidance, but it is not yet a staffed emergency-response or fully managed incident-operations system. The emergency control calls the Nigerian emergency number 112 from the user's phone. It explicitly states that TIMOVO does not contact emergency services or dispatch responders. The incident-report pipeline creates a confidential report, notifies the reporter and configured admin accounts, and provides an admin review status. No response-time commitment, on-call rota, escalation, evidence attachment, incident case log or service-level monitoring was found in the reviewed implementation.

## Findings

### SAFE-01 — Emergency action is a phone dialler shortcut, not TIMOVO dispatch
- Front end: `addEmergencyAssistance()` renders a `tel:112` link with a confirmation prompt.
- Its explanatory copy explicitly says TIMOVO does not contact emergency services or dispatch responders.
- This is transparent and safer than implying an in-app emergency centre exists.
- Product requirement before launch: preserve the distinction in all marketing and UI. Do not say "24/7 emergency response", "TIMOVO dispatch", or "our team is on the way" unless staffed operations, monitoring, escalation and response evidence exist.
- Future design: provide a clear "Call 112" action plus a separate TIMOVO support/report route. If a staffed safety desk is later introduced, show its real operating hours and expected response, and test it end-to-end.

### SAFE-02 — Trip safety report submission is participant-bound
- Front end offers categories: unsafe driving, harassment/threatening behaviour, identity mismatch, vehicle condition, payment dispute, property damage and other.
- Description is required at 10–2,000 characters.
- `submit_trip_safety_report` requires an authenticated user, validates category and description, locks/reads the booking, and allows only its customer or assigned driver to report the other trip participant.
- A report cannot be submitted where there is no assigned participant.
- RLS permits reporters to read their own reports and admins in `admin_users` to read reports. There is no general authenticated read policy.
- This is a sound starting access model. It still needs behavioral tests using two unrelated users, both trip roles, a nonparticipant, anonymous access and a non-admin.

### SAFE-03 — Report notifications are generated, but notification is not proof of human response
- An insert trigger creates a receipt notification for the reporter and a "new safety report" notification for every row in `admin_users`.
- The front-end message says the team has been notified; the database trigger confirms only that notification rows are inserted.
- No evidence in the reviewed code establishes that an admin is on duty, that notifications are actively monitored, or that anyone acknowledges the report within a defined period.
- Required before launch: assign named operational ownership, test notification delivery, define acknowledgement/escalation targets, maintain a monitored queue, and provide a safe fallback when no operator is available.

### SAFE-04 — Admin review workflow exists but is minimal
- Admin dashboard loads the latest 100 reports and displays category, status, booking, reporter, reported account and description.
- Admin-only RPC `admin_review_trip_safety_report` checks membership in `admin_users`, accepts `under_review`, `resolved` or `dismissed`, records a note, reviewer and timestamp, and notifies the reporter of status changes.
- The schema contains status, admin_note, reviewed_at and reviewed_by.
- No dedicated complaint case owner, severity/priority, evidence attachments, internal event history, appeal path, response deadline, or separate safety-vs-service complaint workflow was identified.
- Because review updates overwrite the current note/status fields, the reviewed design does not itself provide an immutable chronology of every action.
- Recommended next design: severity and risk triage, assigned case owner, append-only case events, evidence metadata with private storage and strict access, reporter follow-up, escalation timers, resolution reason, and appeal/reopen controls. Keep payment disputes linked to the financial/refund workflow.

### SAFE-05 — Driver cancellation does not explicitly change driver availability
- Both `customer_cancel_assigned_booking` and `driver_cancel_assigned_booking` change the booking to cancelled and reject remaining pending offers. Neither function updates `drivers.is_available`.
- The booking status trigger notifies both customer and assigned driver. It does not change driver availability.
- The driver dashboard provides a manual online/offline toggle through `driver_set_availability`. Going online checks approved status, registered vehicle, eligible vehicle arrangement and active Nigerian service city.
- Therefore, after cancelling an assigned trip, the driver may remain online if they were online before cancellation. This appears consistent with manual availability, but it should be a deliberate product rule, not an accidental assumption.
- Product decision needed: should a driver remain online after cancelling one trip, or be taken offline pending a reason/quality review? Recommended default: remain online after an ordinary cancellation, but apply a temporary hold/offline state only for credible safety incidents, repeated cancellation patterns or admin intervention. Never silently penalise every cancellation.
- Required safeguards: explain status to driver, prevent accepting new jobs during a safety hold, show a reason and appeal route, and audit who/what changed availability.

### SAFE-06 — Safety reports and ordinary complaints need clearer separation
- Current report categories mix safety, identity, vehicle, payment and property issues in one trip_safety_reports workflow.
- A payment dispute is not the same workflow as harassment or immediate danger. It should link to the payment/cancellation/refund case without replacing urgent safety escalation.
- Recommended routing: immediate danger → phone 112; safety/harassment/identity risk → priority safety case; payment/refund → financial support case; service quality/property damage → standard complaint case. Keep cross-links by booking and restrict access by role and case need.

## Release blockers and acceptance tests
Do not treat the safety system as launch-ready until the following are verified in an isolated test environment:
1. Passenger and assigned driver can submit a report only for their own booking; unrelated users and anonymous users cannot.
2. Reporter can read only their own report; non-admin users cannot list or inspect other reports.
3. Only authorised admins can review, dismiss or resolve; every review action is auditable.
4. Reporter receives a status notification; admin queue notification delivery is proven and has an owner/on-call process.
5. Critical/high-severity reports have a defined escalation path and acknowledgement target; no unsupported 24/7 promise.
6. Emergency instructions remain explicit that 112 is an external call and TIMOVO is not dispatching responders.
7. Driver cancellation, passenger cancellation, safety hold, manual online/offline and reactivation are tested as separate cases.
8. Driver status changes are visible to the driver, reflected in offer eligibility and logged with actor, reason and timestamp.
9. Payment-related complaints link to the payment/refund state machine and do not imply a refund has occurred before provider confirmation.

## Current status and constraints
- Read-only review only. No live test reports, booking changes, driver status changes or admin actions were performed.
- No app code or database changes were made.
- Full database/Auth/Storage backup and isolated restore remain incomplete. Any schema or production behavior changes remain blocked until those gates are satisfied.
- Keep work on `feature/timovo-live-trip-map`; do not deploy or merge to `main` as part of this review.
- Continue using the zero-cost path; do not create paid infrastructure or upgrade a plan.

## Evidence reviewed
- Development branch `index.html`: `addTripSafetyReport`, `addEmergencyAssistance`, driver dashboard availability toggle, admin safety-report dashboard.
- Supabase functions: `submit_trip_safety_report`, `admin_review_trip_safety_report`, `driver_set_availability`, `customer_cancel_assigned_booking`, `driver_cancel_assigned_booking`.
- Supabase policies on `trip_safety_reports`, `notifications`, `drivers` and `bookings`.
- Triggers on `trip_safety_reports`, `bookings` and `drivers`, including report and booking status notification functions.
