# TIMOVO emergency assistance and incident response audit

**Date:** 8 December 2026  
**Branch:** `feature/timovo-live-trip-map`  
**Method:** Read-only review of feature-branch frontend, live Supabase schema, RLS policies, report RPCs and trigger definitions. No emergency call was placed, no report was submitted, no user was contacted, and no production data or code was changed.

## Executive assessment

**Emergency calling is a phone-dialler shortcut, not an integrated emergency response service.** The UI is transparent that TIMOVO does not contact emergency services or dispatch responders. The `tel:112` link asks for confirmation and then hands off to the device dialler. TIMOVO cannot verify that the call connected or that help was sent.

**Trip safety reporting is implemented as an in-app report workflow.** A report is stored in `trip_safety_reports`; a database trigger creates in-app notification rows for the reporter and registered administrators. This is not evidence of SMS, email, push notification, a staffed response desk, or a human acknowledgement. The interface's phrase “TIMOVO's team has been notified” should be made more precise so it cannot be mistaken for a live emergency response.

## 1. Emergency assistance button

- The shared `addEmergencyAssistance` component is added to both passenger active-trip cards and driver active-trip cards.
- The component displays: call Nigeria's emergency number 112; the link opens the phone dialler; TIMOVO does not contact emergency services or dispatch responders.
- The call link uses `tel:112` and a confirmation prompt.
- The inspected function does not create an emergency record, send an alert to TIMOVO, share trip details, share a location, notify the other trip participant, or request a callback.
- There is no visible confirmation that the phone dialler actually placed or connected the call.
- The control is rendered for active trip cards. It is not a dispatch or response system.

**Positive:** The disclaimer is clear and avoids claiming that TIMOVO has contacted responders.

**Gap:** The app has no in-product emergency escalation path or staffed monitoring evidence. Users must call 112 themselves. Do not market this button as “SOS dispatch”, “TIMOVO emergency response”, or “help is on the way”.

## 2. Trip safety report workflow

### Submission
- Both passenger and assigned driver see “Report a safety or service issue” for an assigned trip; the driver card also includes the emergency dialler control.
- Categories are unsafe driving, harassment or threatening behaviour, identity mismatch, vehicle condition, payment dispute, property damage, and other.
- The user supplies 10–2,000 characters and confirms before submission.
- The frontend calls `submit_trip_safety_report`.
- The SECURITY DEFINER RPC verifies the caller is the booking's customer or assigned driver, derives the other participant as the reported user, validates the category and description, and inserts a report with status `open`.
- The RPC does not require the booking to be active; a participant can report a trip-related incident after completion or cancellation, which is useful for delayed reporting.

### Notification
- An AFTER INSERT trigger creates one in-app notification for the reporter and one for each row in `admin_users`.
- The notification text says a report was received and requires review.
- The frontend then says “TIMOVO's team has been notified.”
- No SMS, email, push notification, external incident-management integration, on-call paging, or human acknowledgement was found in the inspected implementation.
- A notification row is a database record, not proof that an administrator saw or acted on it.

### Administration
- Admin dashboard access is checked against `admin_users`.
- Admin dashboard loads the latest 100 safety reports.
- An administrator can mark a report under review, resolved or dismissed, with an optional note.
- The `admin_review_trip_safety_report` RPC checks admin membership and writes status, note, reviewer and review timestamp, then creates an in-app status notification for the reporter.
- The table stores the current review state; no append-only report status history or assignment/acknowledgement SLA was found.
- No automated suspension is triggered by a report, which avoids punishing someone solely on an unreviewed allegation.

## 3. Live database snapshot

At the time of inspection:
- Registered administrator rows: **1**
- Safety reports: **0**
- Notifications: **0**
- Bookings: **1**

These counts are a point-in-time snapshot, not evidence of support-team availability or successful notification delivery. The single administrator row means the database trigger has an in-app recipient configured, but does not establish that a person is on duty or monitoring reports.

## 4. Important gaps and recommended safeguards

### P0 — Make emergency limitations unmistakable
Keep the 112 dialler shortcut, but clearly state that the user must place the call and TIMOVO cannot dispatch help. Never display “help is coming” or “emergency team notified” unless an actual response integration confirms it.

### P0 — Define an actual human response operation before launch
Before public rides, name the accountable safety owner(s), provide coverage hours, escalation backup, response-time targets, incident triage steps and a tested handover process. One admin account and an in-app notification are not a staffed safety operation.

### P1 — Add a separate in-app urgent incident pathway
If TIMOVO later offers in-app emergency reporting, keep it distinct from ordinary service complaints. It should record incident time, booking, reporter, urgency, status, assigned responder and acknowledgements. Do not imply emergency services are contacted unless an authorised integration really does so.

### P1 — Add notification delivery and acknowledgement evidence
Use a durable incident queue and auditable delivery/acknowledgement events. Track created, queued, delivered, acknowledged, assigned, escalated and closed separately. Retry safely and alert a backup contact if an urgent incident is not acknowledged within the agreed interval.

### P1 — Improve report wording
Replace “TIMOVO's team has been notified” with wording such as “Your report has been saved. An in-app notification was created for TIMOVO administrators. This is not an emergency service; call 112 if you are in immediate danger.” Only use stronger wording after delivery is confirmed.

### P1 — Preserve incident history and evidence
Add append-only status/assignment/decision history, secure evidence handling, legal-hold support, retention rules and access audit. Keep report visibility restricted to the reporter and authorised administrators. Avoid exposing report descriptions or identities through ordinary trip notifications.

### P1 — Explicit violence and urgent threat category
The current harassment category label includes threatening behaviour, and “other” is available, but there is no distinct violence/physical assault or immediate threat category. Add clear categories and an urgent instruction to call 112; do not make the app form a prerequisite to seeking immediate help.

### P1 — Fair, two-sided protection
Preserve the ability for either passenger or driver to report the other. Provide a clear complaint process, neutral review, evidence standards, appeal route and protection against retaliation. Do not automatically suspend an account solely because a report was submitted.

### P2 — Accessibility and failure states
Make the emergency dialler control easy to reach, usable with assistive technology and distinct from ordinary report submission. If the phone cannot handle `tel:` links, show the number plainly and do not claim the call was made.

## 5. Required pre-pilot tests

- Confirm both passenger and driver see the correct emergency dialler control during an active trip.
- Confirm the app never reports that TIMOVO called 112 or dispatched help.
- Confirm passenger A cannot submit a report against an unrelated account or booking.
- Confirm driver and passenger can each submit a report for their own booking, including after completion.
- Confirm report notifications are created for the reporter and all configured administrators.
- Confirm notification delivery is not described as human acknowledgement.
- Confirm admin-only review RPC rejects non-admin callers.
- Confirm reporter receives a status update after review.
- Confirm every status change is preserved in an audit history before launch.
- Confirm urgent reports are acknowledged and escalated within a documented operational SLA in a staffed pilot.
- Confirm reports and evidence remain private and are retained according to a documented policy.

## 6. Release decision

**NO-GO for public dispatch remains unchanged.** The current 112 link is a dialler shortcut, and the incident report workflow is database-backed but not a live emergency response service. TIMOVO needs a staffed, tested incident operation, truthful status wording, acknowledgement/escalation, and auditable case history before it can safely claim to provide emergency assistance.

No production changes, schema changes, report submissions, calls or deployments were performed.
