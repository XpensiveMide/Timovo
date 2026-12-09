# TIMOVO Safety, Emergency Assistance and Incident Response Review — 2026-12-09

## Scope and method

Read-only review of the current `index.html` on `feature/timovo-live-trip-map`, Supabase `trip_safety_reports` schema/constraints/RLS, report submission and administrator review RPCs, notification trigger, and configured Edge Functions.

No emergency call was placed. No report, notification, booking, account, database object, source code, secret, or deployment was changed. No live support response or emergency-provider integration was tested. This is a static configuration/code review, not a legal or operational certification.

## What currently exists

1. **Emergency assistance UI:** shown to passengers on active assigned trips and to drivers on active trips. It presents a `tel:112` link and asks for confirmation before opening the phone dialler.
2. **Honest emergency disclaimer:** the UI explicitly says the link opens the phone dialler and TIMOVO does not contact emergency services or dispatch responders.
3. **Trip safety reporting:** passenger or assigned driver can submit a category and a 10–2,000 character description through `submit_trip_safety_report`.
4. **Report categories:** unsafe driving, harassment, identity mismatch, vehicle condition, payment dispute, property damage, and other.
5. **Participant authorization:** the RPC checks that the caller is the booking's passenger or assigned driver, derives the other participant as the reported account, and rejects unrelated users.
6. **Private report visibility:** RLS exposes report rows to the reporter and authenticated accounts in `admin_users`; no general public read policy was found.
7. **Admin review:** the SECURITY DEFINER review RPC checks admin membership and supports open → under_review/resolved/dismissed, recording the latest reviewer and timestamp.
8. **Notifications:** a new report creates an in-app notification for the reporter and every row in `admin_users`. A status change notifies the reporter.
9. **No emergency Edge Function:** the project currently lists only Paystack checkout and webhook Edge Functions; no emergency dispatch, incident intake, SMS, or responder integration was found.

## Positive controls

- The emergency call disclaimer avoids claiming that TIMOVO itself calls police, ambulance, or rescue teams.
- Safety report submission is restricted to a participant in the specified booking; the reported account is taken from the booking rather than supplied by the client.
- Category and description are validated in the database RPC, and matching table constraints reinforce category and description length.
- Report SELECT policies are restricted to the reporter or admin allow-list.
- Admin review uses a server-side admin membership check rather than trusting a client-supplied role.
- The report UI uses text content for user-provided descriptions in the admin panel, reducing HTML injection risk in that display path.
- The system supports post-trip reporting as well as active-trip reporting; this is useful for incidents disclosed after the trip ends.

## Findings and risks

### P0 — The emergency action is a phone link, not an SOS dispatch service

The only emergency action is `tel:112`. The app does not create an emergency incident, send the user's live location to a responder, alert a staffed TIMOVO response desk, or confirm that anyone has received an SOS.

**Impact:** A passenger may need immediate assistance, but TIMOVO cannot currently demonstrate that an alert has reached a human responder. The current UI disclaimer is appropriately honest and must be preserved until real response capability exists.

**Required:** Keep the direct emergency-call instruction visible. Do not label the current feature “SOS dispatch,” “emergency monitoring,” or “24/7 response.” A future in-app SOS must have an actual monitored queue, staffed response coverage, acknowledgement, escalation, fallback contact instructions, and tested operating procedures before launch.

### P0 — Report notifications are transactional and not a guaranteed human response

The report insert trigger inserts notifications for the reporter and every admin account in the same database transaction. The admin review RPC also updates the report and inserts a reporter notification in the same transaction.

**Impact:** A notification insert failure can roll back the report creation or review update. Even when the notification row is committed, it is only an in-app record; it does not prove an administrator saw it, acknowledged it, or acted. There is no evidence of push/SMS/email delivery, alert retry, on-call rota, or response SLA.

**Required:** Introduce a durable incident/outbox queue and asynchronous delivery with retries, deduplication, delivery receipts, and operational monitoring. Separate “report received” from “human acknowledged” and “response action taken.” A notification must never be described as an emergency response.

### P0 — Deleting a booking or account can cascade-delete safety evidence

The safety report table has foreign keys to the booking, reporter account, and reported account with `ON DELETE CASCADE`. Deleting any of those parent records can erase the report.

**Impact:** Incident evidence may disappear when an account is deleted or a booking is removed. This is especially risky for safety investigations, disputes, insurance, and lawful requests.

**Required:** Define a legally reviewed retention schedule. Preserve incident records independently of ordinary account/booking deletion using carefully designed archival or anonymisation rules, restricted access, retention expiry, and audit logging. Do not simply remove the foreign keys without a data-retention design.

### P1 — Review history is overwritten rather than append-only

The report row stores only current `status`, `admin_note`, `reviewed_at`, and `reviewed_by`. Each review update replaces the previous values. There is no separate append-only history of status transitions, assignment, internal notes, escalation, or action.

**Impact:** It is difficult to reconstruct who did what and when, or establish a defensible incident timeline.

**Required:** Add an append-only incident event/audit table with actor, event type, timestamp, previous/new status, note, and correlation ID. Restrict writes to validated server-side functions and prevent ordinary users/admin UI from editing or deleting historical events.

### P1 — No incident severity, triage, ownership, or response SLA

Current categories classify the topic but do not indicate immediate danger, injury, medical urgency, safeguarding concern, or whether police/ambulance have been contacted. Reports have no assigned responder, severity, due time, acknowledged timestamp, or escalation status.

**Impact:** A potentially urgent report can look like an ordinary service complaint in the same admin list.

**Required:** Design a triage workflow with clear severity levels, immediate-danger guidance, assigned case owner, acknowledgement time, response deadline, escalation path, and closure reason. Keep the emergency phone instruction separate from routine report submission.

### P1 — No structured incident location or evidence workflow

The report row records booking, reporter, reported user, category, description, and review fields. It does not store a structured incident location snapshot, incident time distinct from report time, or controlled evidence references. Current location may no longer be available after a trip ends.

**Impact:** A later report may not contain enough context to reconstruct where and when the incident happened. Asking users to upload sensitive evidence without a secure retention/access design would introduce additional risk.

**Required:** If needed, collect only the minimum necessary incident time/location snapshot, clearly explain consent and purpose, store evidence in a private restricted bucket with file limits/type checks, access audit, expiry policy, and no public URLs. Never capture or retain continuous location as an incident workaround.

### P1 — Report form wording implies a “safety team” without proving staffed coverage

The UI says the team will review the report and tells the user that the team has been notified. The database trigger notifies accounts in `admin_users`, but this does not prove those accounts are monitored or that a staffed safety team exists.

**Impact:** Users may interpret this wording as a guaranteed timely human response.

**Required:** Until staffed operations are established, use precise wording such as “Your report was saved in TIMOVO. This is not an emergency service. For immediate danger, call 112.” Only say a human team has been notified after the system can prove delivery to an actively monitored queue or responder.

### P1 — Admin report list is a basic review screen, not an incident case-management system

The dashboard loads at most 100 reports ordered newest first. No pagination, assignment, priority queue, response timer, escalation, evidence workflow, immutable history, or acknowledgement workflow was found. The administrator can set a report to resolved or dismissed, but no mandatory resolution summary or closure reason is enforced in the reviewed RPC.

**Required:** Add queue pagination, oldest-unacknowledged and urgent-first sorting, responder assignment, audit events, mandatory resolution outcome, reopen/escalate flow, and alerting for overdue incidents.

### P1 — Reporter cannot see a durable case timeline in the passenger/driver UI

The submission UI shows a reference once and clears the description. The reporter can read their own row under RLS, but the reviewed front end does not show a report-history page with status, acknowledgement, or a safe follow-up channel.

**Required:** Provide a private report status page showing reference, received time, current status, last update, and safe follow-up instructions. Do not expose internal admin notes, the reported person's private information, or another participant's data.

### P2 — Admin notification fan-out includes every admin account

The trigger creates one notification per row in `admin_users`, with no routing by duty shift, case severity, or on-call status.

**Impact:** More admin accounts do not guarantee a responsible person is on duty; it may create alert fatigue and unclear ownership.

**Required:** Route incidents to a monitored duty queue with a named owner and backup escalation, while keeping audit visibility for authorised administrators.

## Recommended emergency-response product design

1. **Immediate-danger screen:** clear instruction to call Nigeria's emergency number 112; explain whether TIMOVO can or cannot contact responders.
2. **In-app SOS only after operations exist:** one deliberate action with accidental-activation handling, authenticated trip association, consented location snapshot, incident reference, and an explicit delivery/acknowledgement state.
3. **Human response:** monitored queue, trained staff, rota, response targets, escalation to backup, and documented handover.
4. **Safe communication:** preserve the option to contact emergency services directly; do not force a user to wait for TIMOVO. Do not expose personal contact details or exact live location beyond authorised responders and trip participants.
5. **Incident record:** append-only event history, restricted evidence, minimum data collection, retention schedule, access logs, and legal hold process.
6. **Fair review:** separate allegations from findings; preserve both parties' evidence; prohibit automatic guilt based only on a report; provide appeal and correction processes.
7. **Operational drills:** test no-answer, app offline, poor network, false alarm, accidental activation, multiple incidents, responder unavailable, account suspended, and user unable to speak scenarios.

## Pre-launch verification checklist

- Confirm 112 calling behaviour on real supported devices and networks; do not simulate a real emergency.
- Ensure the screen explicitly says whether TIMOVO staff are or are not monitoring.
- Verify unrelated users cannot read a report or its evidence.
- Verify a reporter can see only their own report status and cannot see internal notes.
- Verify non-admin users cannot change report status or reviewer fields.
- Verify report creation survives notification provider outages through a durable outbox design.
- Verify admin alert delivery, acknowledgement, retries, and escalation in a test environment.
- Verify booking/account deletion cannot silently erase retained incident evidence.
- Verify every review transition is append-only and attributable.
- Conduct staffed tabletop exercises before advertising any emergency response capability.

## Priority order

1. **P0:** Preserve honest emergency wording; never promise rescue or staffed response that does not exist.
2. **P0:** Design durable incident intake and monitored human-response operations.
3. **P0:** Prevent routine account/booking deletion from erasing retained safety evidence.
4. **P1:** Add incident triage, assignment, acknowledgement, escalation, and response SLAs.
5. **P1:** Add append-only audit history and a private reporter status timeline.
6. **P1:** Define privacy-safe evidence and incident-location retention.
7. **P2:** Improve admin queue management and responder routing.
8. **Before launch:** Test the complete process with trained staff and safe test scenarios.

## Change log

- Documentation only. No production code, database schema, reports, notifications, accounts, emergency calls, or deployment settings changed.
