# TIMOVO — emergency response, safety reporting and safe-exit design

**Date:** 7 December 2026  
**Status:** Design and read-only audit; no production changes  
**Branch:** `feature/timovo-live-trip-map`

## Executive finding

TIMOVO already has useful foundations: passenger and driver trip safety reporting, a visible emergency-assistance panel, trip cancellation RPCs, admin report review and reporter status notifications. However, these are not yet a staffed emergency-response system. The current emergency button only opens the phone dialler for 112; TIMOVO does not contact emergency services or dispatch responders. A safety report is stored, but the submission RPC does not itself notify a responder or create an urgent dispatch. Public launch must remain blocked until a real operational response process exists and is tested.

## Read-only facts verified

### Current passenger/driver UI

- Both passenger and driver trip cards render an emergency-assistance panel and a trip-safety-report form.
- The panel states that immediate danger or medical emergencies require calling 112, and explicitly warns that TIMOVO does not contact emergency services or dispatch responders. Its link is `tel:112`.
- The standard report form offers unsafe driving, harassment/threatening behaviour, identity mismatch, unsafe vehicle condition, payment dispute, property damage and other.
- The form requires 10–2,000 characters and calls `submit_trip_safety_report`.
- The UI currently says “TIMOVO's team has been notified” after submission. The inspected RPC only inserts a report row and returns its ID/status; it does not create an alert, dispatch responders, or notify an on-call safety operator. This wording is therefore not proven by the backend and must be corrected until real alerting exists.
- Cancellation currently uses a generic reason prompt. Passenger and driver cancellation RPCs allow cancellation only while accepted/arrived, before trip start.

### Database/function facts

- `trip_safety_reports` currently stores booking, reporter, reported account, category, description, status, admin note, created/reviewed timestamps and reviewer.
- `submit_trip_safety_report` checks signed-in identity, booking participation, category and description length, then inserts a report. It has no severity/urgent flag, emergency contact request, responder assignment, acknowledgement SLA or escalation workflow.
- `admin_review_trip_safety_report` checks admin membership and allows `under_review`, `resolved`, or `dismissed`; it does not enforce a strict transition graph or require a resolution/dismissal reason.
- Admin review sends a notification to the reporter, but that is a status update after admin action, not an emergency alert.
- Cancellation RPCs lock the booking and check participant ownership/status, then cancel and reject pending offers. They do not implement a distinct safety-exit state, evidence-preservation workflow, emergency escalation, or payment/refund reconciliation.

No customer/driver records were read. This was source/schema inspection, not a penetration test or a test of Nigeria's emergency-call network.

## Required safety design

### 1. Separate ordinary reports from urgent danger

Provide two clearly distinct actions:
- **Report an issue:** non-urgent service/safety concern, available during and after eligible trips.
- **I'm in danger / urgent help:** immediate danger, assault/threat, suspected abduction, crash, serious injury, medical emergency, weapon threat, or unsafe forced stop.

Urgent flow must first show clear immediate guidance: call the local emergency service directly when safe; do not wait for an in-app response. For Nigeria, the app may offer the 112 dialler shortcut, but must not imply that the call has connected or that TIMOVO has dispatched help. Validate emergency numbers and availability for each launch jurisdiction before activation.

### 2. Honest operational capability

Before presenting any “TIMOVO safety team notified” or “help is on the way” message, implement and test:
- a real monitored alert channel to an assigned safety operator;
- delivery acknowledgement and retry/dead-letter handling;
- on-call coverage hours and an explicit out-of-hours message;
- escalation to a backup operator when not acknowledged;
- incident reference and timestamp;
- operator console with safe access controls;
- documented response playbook and training;
- periodic drills and incident metrics.

If TIMOVO cannot staff the service at a given hour or city, state that clearly in the UI. Never promise live monitoring, dispatch or rescue that does not exist.

### 3. Urgent incident data model

Design an incident record linked to booking and reporter, with:
- severity and incident category;
- event time and report time;
- trip state at report time;
- last known location and its capture timestamp, accuracy and consent/legal basis;
- optional safe callback/contact preference;
- acknowledgement/assignment/escalation timestamps;
- responder identity and resolution notes;
- status history stored append-only.

Keep sensitive details and precise location restricted to personnel who need them. Do not expose incident descriptions or location to the reported person. Never let the reported person delete, alter or suppress a report.

### 4. Safe exit and trip-state handling

Create a dedicated safety-exit path separate from routine cancellation:
1. Passenger or driver selects urgent help / safety exit.
2. UI immediately shows direct emergency-call guidance and the honest limits of TIMOVO assistance.
3. Server records the event and freezes normal dispatch/reassignment.
4. Preserve trip messages, relevant location samples, vehicle snapshot, offer/booking state, report evidence and timestamps under a restricted legal/safety hold.
5. Notify the other participant only when doing so is safe and does not increase risk; never reveal confidential report content.
6. Route to a human operator if staffed coverage is active.
7. Human review determines whether the trip is ended, suspended, or otherwise handled; never auto-reassign a passenger during an unresolved safety incident.
8. Handle driver availability conservatively: do not silently make a driver available for another trip while an incident is unresolved.
9. Reconcile fare/payment/refund only after preserving incident evidence and applying a published fair policy.
10. Provide post-incident support, evidence request and appeal channels.

A routine cancellation must remain distinct and must not automatically be interpreted as a safety incident. Conversely, a safety exit must not be forced through an ordinary cancellation form.

### 5. Fair treatment and two-sided protection

- Passenger and driver must both be able to report threats, harassment, assault, unsafe driving, dangerous vehicle conditions, discrimination, coercion, identity mismatch, collision, property damage and payment-related misconduct.
- Offer neutral language and do not presume guilt before review.
- Apply temporary protective restrictions only when justified by risk, with documented reasons, human review, time limits and an appeal path.
- Do not punish a driver for a good-faith safety exit or legitimate emergency cancellation.
- Protect drivers from passenger abuse, threats, violence, discriminatory conduct and coercion; protect passengers from unsafe driving, harassment and intimidation.
- Never use automated ratings alone to decide serious safety sanctions.

### 6. Evidence and privacy

- Replace cascade deletion of safety records with retention-aware soft deletion/legal hold.
- Record all privileged access to incident records.
- Restrict precise location to the minimum necessary audience and time.
- Define retention periods by jurisdiction and incident type; do not retain location forever by default.
- Make evidence export/review traceable.
- Prevent admins from silently editing or deleting original reports; corrections are appended as new events.
- Provide a clear privacy notice explaining when emergency location is shared and with whom.

### 7. Admin workflow and accountability

Use a strict state machine, for example:
`open → acknowledged → under_review → action_required → resolved`
with a separate `dismissed` path requiring a reason and reviewer. Disallow skipping required steps without an audited override. Require resolution notes for resolved reports and reasons for dismissal. Store every transition as an append-only event, including actor and timestamp. Prevent self-review where practical and require admin MFA/least-privilege roles.

### 8. UX and accessibility

- Keep emergency action visible in active trip screens and usable on small mobile displays.
- Do not hide urgent help behind a long form or require a written explanation before showing emergency-call guidance.
- Use plain language, large touch targets, keyboard/screen-reader labels and clear confirmation.
- Provide a discreet exit where feasible, while warning that device/browser behaviour and notification previews may reveal app activity.
- Do not depend on continuous background GPS, internet connectivity, or the app remaining open for emergency response.
- Clearly distinguish “call initiated” from “call connected”, “report submitted” from “operator acknowledged”, and “operator acknowledged” from “help dispatched”.

## Minimum acceptance tests

1. Passenger and driver can submit ordinary reports only for trips they participated in.
2. Reported person cannot read or modify the other party's confidential report.
3. Urgent action displays direct emergency instructions without requiring text entry.
4. UI never claims a responder was notified unless the alert channel confirms delivery.
5. Simulated alert failure retries and escalates; UI communicates failure honestly.
6. An urgent report freezes dispatch/reassignment until a documented safe resolution.
7. Safety exit preserves relevant evidence and does not silently delete messages/location.
8. Ordinary cancellation remains distinct and follows fair cancellation/payment rules.
9. Admin transitions obey the state machine and require reasons; every change is auditable.
10. Driver and passenger can each appeal restrictions and report retaliation.
11. No precise location is shared beyond approved participants/responders and the defined retention period.
12. Test iOS Safari and Android Chrome under weak/no connectivity, app backgrounding, denied location permission and interrupted calls.

## Free-first implementation sequence

1. Define and publish the truthful safety policy and emergency limitations.
2. Establish a real human safety contact/coverage arrangement before promising monitoring; if unavailable, keep the app explicit that it does not dispatch help.
3. Design migrations and RPCs only after authoritative migration history and verified backups are available.
4. Implement incident/event tables, RLS, safe-exit state machine and append-only audit.
5. Add alert delivery only when a monitored operator endpoint and acknowledgement path exist.
6. Build admin workflow and operator playbook.
7. Run staged drills and device/network tests.
8. Activate only in cities where local emergency information and operational support are verified.

## Release decision

**NO-GO for public launch.** Existing report and 112 shortcut are useful foundations, but they are not an emergency response service. The UI claim that the team has been notified must not remain unless backend alerting is implemented and verified. No SQL, production settings, customer data, deployment or live service was changed during this audit.
