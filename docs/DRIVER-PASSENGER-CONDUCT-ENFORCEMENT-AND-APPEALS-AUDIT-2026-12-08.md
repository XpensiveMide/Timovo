# TIMOVO Driver/Passenger Conduct, Safety Reports and Appeals Audit
Date: 2026-12-08
Repository: XpensiveMide/Timovo
Branch: feature/timovo-live-trip-map
Status: Read-only frontend and schema/function review. No changes to application code, database, accounts or deployments.

## Executive finding

TIMOVO has a useful trip safety-report foundation: either assigned trip participant can report the other, reports are visible to the reporter and administrators, a database trigger creates in-app notifications for the reporter and administrator accounts, and an administrator can mark a report under review, resolved or dismissed.

However, the current system is a report-and-review queue, not a complete conduct enforcement and appeals system. No account restriction/suspension model, evidence workflow, appeal workflow, independent review trail or verified human-response service was found. The product must not promise that a report has been investigated or that a person has been disciplined merely because the report was submitted.

## Evidence reviewed

### Frontend
Read-only review of feature-branch `index.html`, including:
- `addTripSafetyReport`
- `loadAdminSafetyReports`
- `loadAdminDashboard`
- passenger and driver trip panels
- report status action buttons

### Database metadata and function definitions
Read-only inspection of public schema metadata and definitions for:
- `trip_safety_reports`
- `admin_users`
- `submit_trip_safety_report`
- `notify_new_trip_safety_report`
- `admin_review_trip_safety_report`
- report-table RLS policies and INSERT trigger

No report contents, user identifiers, personal accounts or complaint records were queried.

## Confirmed protections

1. Only the passenger or assigned driver on a booking can submit a report for that trip.
2. Reporter must be authenticated; category is allow-listed; description is bounded to 10–2,000 characters.
3. A report stores booking ID, reporter ID, reported-user ID, category, description, status and timestamps.
4. The report table has SELECT policies for the reporter and authorised administrators. The reviewed policy set did not expose reports to other ordinary authenticated users.
5. An AFTER INSERT trigger creates an in-app notification for the reporter and for each row in `admin_users`.
6. The administrator review RPC checks membership in `admin_users`, restricts status to `under_review`, `resolved` or `dismissed`, limits the admin note to 2,000 characters, and records reviewer and review time.
7. The admin UI displays the report ID, booking ID, reporter/reported account IDs, category, description and current status.

## Important correction about notifications

The database does more than merely insert a report: its trigger inserts in-app notification rows for all configured administrators and a receipt notification for the reporter. This is useful and should be preserved.

But these notification rows do not prove that a human administrator viewed, acknowledged or acted on the report. The inspected design does not establish push/SMS/email delivery, an on-call rota, a response SLA or an acknowledgement timestamp. Therefore the UI should say “Report recorded; an in-app alert was created for administrators” rather than implying that a safety professional has personally received or is responding to the report. The existing phrase “team has been notified” is too broad unless TIMOVO defines “notified” strictly as creation of an in-app admin notification and makes that limitation clear.

## Conduct and fairness gaps

### 1. No account restriction or suspension model
The inspected `profiles` columns contain identity/profile fields and role, but no account status, suspension, restriction reason, expiry, appeal state or enforcement actor. No dedicated restriction/appeal table was found in the targeted schema search. Driver verification status is not a substitute for a general conduct restriction system.

### 2. Reports do not automatically restrict a person
The report submission function inserts a report but does not suspend or restrict either participant. This is the right default for fairness. Preserve it: a single allegation should not automatically cause a permanent ban. Immediate temporary protective measures should require a defined high-risk rule, trained review and audit trail.

### 3. No appeal process
No appeal table, RPC or frontend appeal flow was identified. A person affected by a restriction needs notice of the policy/reason, effective time, duration, evidence summary where lawful, a way to submit a response, and an independent reviewer for serious or disputed decisions.

### 4. Review notes are optional and status changes are not a full case history
The report table stores the latest status, latest note, reviewer and review time. The reviewed function overwrites those fields. No append-only history of every status transition, decision rationale, evidence access or appeal outcome was identified. A later status change can therefore obscure the earlier review sequence.

### 5. No structured evidence handling
The report form collects a category and free-text description only. No secure evidence upload, evidence hash, retention schedule, access log or chain-of-custody workflow was identified. Do not encourage users to upload sensitive material through public profile storage or ordinary chat. Evidence should use a private, access-controlled bucket and explicit retention/deletion rules.

### 6. No visible counterparty response or investigation workflow
The administrator UI can set a status and optional internal note, but the inspected screen does not collect a structured response from the reported participant, distinguish allegation from established finding, or record corroboration. For non-urgent cases, provide a fair opportunity to respond without exposing the reporter's private details unnecessarily.

### 7. No driver/passenger conduct policy acknowledgement
No in-product policy acknowledgement or clear conduct standards were identified in the inspected UI. TIMOVO should publish mutual standards: no threats, violence, harassment, discrimination, intimidation, abusive language, unsafe driving, deliberate trip interference or retaliation. Require both drivers and passengers to acknowledge the rules before first use and after material policy changes.

### 8. No visible safety response staffing or service hours
An in-app admin notification is not a staffed safety operation. Before public dispatch, TIMOVO needs named responsible operators, coverage hours, urgent escalation, backup contacts, response targets and a procedure for emergency services. If no one is actively monitoring, the interface must say so.

## Fair and balanced enforcement model

Use the same principles for drivers and passengers:

1. **Report received:** record the allegation; do not presume guilt.
2. **Risk triage:** assess imminent danger separately from ordinary service disputes.
3. **Protective action:** where credible immediate risk exists, apply a narrowly scoped temporary restriction with a reason, reviewer and expiry; never describe it as a final finding.
4. **Notice and response:** notify the affected account safely, share the allegation summary consistent with privacy/safety needs, and allow a response.
5. **Evidence review:** assess both sides, trip events, verified vehicle/booking details and permitted evidence.
6. **Decision:** close as substantiated, unsubstantiated, inconclusive or policy breach confirmed; record rationale and proportionate outcome.
7. **Appeal:** allow a time-bounded appeal reviewed by someone other than the original decision-maker for serious restrictions.
8. **Reinstatement:** automatically expire temporary restrictions unless renewed with documented review; restore eligibility only after all safety/verification conditions are met.
9. **Anti-retaliation:** prohibit threats, retaliation, coercion or attempts to identify a confidential reporter.
10. **Audit:** preserve append-only case events, access logs and decision history with a defined retention policy.

## Proposed conduct standards

### Drivers must
- Treat every passenger respectfully and professionally.
- Drive safely, obey traffic laws and use only the approved vehicle assigned to the booking.
- Never threaten, intimidate, harass, discriminate against, assault or retaliate against a passenger.
- Never use passenger information outside the trip purpose.
- Keep the vehicle roadworthy and report safety defects.
- Communicate delays and trip changes honestly.
- Not accept trips when unfit, unavailable or unable to complete them.

### Passengers must
- Treat drivers respectfully and professionally.
- Never threaten, intimidate, harass, discriminate against, assault or retaliate against a driver.
- Never damage or attempt to seize the driver's vehicle or property.
- Follow lawful safety instructions and avoid distracting the driver.
- Provide accurate pickup and destination details and pay the agreed fare through the stated process.
- Not pressure a driver to break traffic laws or carry out unsafe conduct.

### Both parties
- May decline or end an unsafe interaction through a defined safe process.
- May report misconduct without retaliation.
- Must not fabricate reports, manipulate evidence or use reporting to threaten the other party.
- Must not share another participant's personal information publicly.

## Recommended schema and product work

P0 before public dispatch:
- Add an account enforcement model with status, scope, reason code, start/end time, actor, review status and appeal eligibility.
- Add append-only case-event and admin-action logs; do not rely on a single mutable status/note.
- Add a case response/appeal flow with separate reviewer for serious cases.
- Add safety-report alert state (created, queued, delivered, acknowledged) and truthful UI labels. In-app notification creation must be distinct from human acknowledgement.
- Define and test urgent triage and safe temporary restrictions.
- Publish and require acknowledgement of mutual conduct standards.
- Staff and test the safety escalation process before enabling public dispatch.

P1 before broad rollout:
- Private evidence upload with strict size/type checks, access logging, retention and deletion controls.
- Reporter privacy protections and retaliation controls.
- Structured investigation outcomes and proportional enforcement.
- Admin MFA/step-up authentication and independent review for severe sanctions.
- User-facing appeal status and reinstatement notifications.

## Acceptance tests

1. A passenger reports a driver: the report is recorded, admin in-app notifications are created, and the passenger sees no false claim of human acknowledgement.
2. A driver reports a passenger: identical report protections and review rights apply.
3. An ordinary report does not automatically suspend either account.
4. A high-risk temporary restriction has a documented reason, scope, reviewer, expiry and appeal route.
5. The reported participant can respond without seeing unnecessary reporter contact details.
6. Every case status change creates a durable event; prior decisions cannot be silently overwritten.
7. A dismissed or unsubstantiated report does not itself lower account standing or trigger automatic punishment.
8. A serious restriction is appealable and independently reviewed.
9. Temporary restrictions expire or are explicitly renewed after review.
10. Admin notification creation, delivery and human acknowledgement are displayed as separate states.
11. If no safety operator is on duty, the UI clearly says so and directs immediate danger to 112.
12. Conduct rules apply equally to drivers and passengers, with accessible policy acknowledgement.

## Release gate

NO-GO for public dispatch until the conduct policy, case history, proportionate enforcement, appeal process and staffed urgent-safety response are implemented and tested. This review is documentation only. No application code, user data, database records, settings or deployments were changed.
