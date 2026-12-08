# TIMOVO Support, Complaints, Dispute Resolution and Human Assistance System

**Date:** 8 December 2026  
**Repository:** `XpensiveMide/Timovo`  
**Development branch:** `feature/timovo-live-trip-map`  
**Status:** Read-only audit and proposed product/operations/engineering specification — not implemented  
**Production status:** No application, database, account, message, report, payment, storage or deployment changes  
**Core promise:** When something goes wrong, passengers and drivers can reach a real, accountable support process and receive fair, understandable treatment.

## 1. Purpose

A reliable mobility platform is not judged only by successful trips. It is also judged by how it responds when a driver is threatened, a passenger feels unsafe, a vehicle is not as described, a fare is disputed, a payment is uncertain, property is lost, or the app fails during a journey.

TIMOVO must provide a coherent support system for both passengers and drivers. The system must distinguish urgent safety incidents from ordinary service complaints, payment disputes, technical problems and account appeals. It must not pretend an automated notification is a human response.

This specification preserves existing accounts, bookings, trip messages, notifications, safety reports, verification records and payment-attempt history. It proposes additive improvements and explicit rollout gates. It does not authorize code or schema changes.

## 2. Non-negotiable support principles

1. **Equal dignity:** passengers and drivers receive respectful, non-discriminatory service.
2. **Human accountability:** a serious report must have an identifiable case owner or duty team, not just an automated receipt.
3. **Safety before convenience:** immediate danger is handled separately from fare, service-quality or account disputes.
4. **Fair hearing:** both parties can provide relevant information; no automatic guilt based solely on an accusation, rating or cancellation.
5. **Evidence-led decisions:** preserve relevant trip records and assess them lawfully, proportionately and with access controls.
6. **No retaliation:** reporting an issue or participating in an investigation must not trigger punishment or deliberate service degradation.
7. **Privacy by design:** disclose case information only to the reporter, authorized case handlers, and others with a legitimate, documented need.
8. **Honest status:** distinguish “received”, “queued”, “assigned”, “under review”, “decision made” and “closed”.
9. **Accessible support:** provide low-bandwidth, mobile-friendly text support and clear alternatives where connectivity is weak.
10. **Appealable outcomes:** explain important decisions and provide a route to request review by a different authorized person.

## 3. Current verified foundation

The feature-branch frontend, public schema metadata, selected function definitions and RLS policies were inspected read-only. No customer or driver report rows were read.

### 3.1 Existing trip safety reports

The current `trip_safety_reports` table contains:
- Report ID and booking ID.
- Reporter and reported participant user IDs.
- Category and description.
- Status and one administrator note.
- Created timestamp, reviewed timestamp and reviewer ID.

The `submit_trip_safety_report` SECURITY DEFINER RPC:
- Requires an authenticated user.
- Accepts an allow-list of categories: unsafe driving, harassment, identity mismatch, vehicle condition, payment dispute, property damage and other.
- Requires a description from 10 to 2,000 characters.
- Locks and reads the booking, then derives the other participant from the booking.
- Allows only the booking passenger or assigned driver to report the other participant.
- Rejects reports when no driver is assigned.
- Creates the report with the default open status.

RLS currently permits the reporter to read their own reports and authorized administrators to read all reports. There is no ordinary authenticated insert/update policy; submission and review use controlled RPCs.

### 3.2 Current notifications and admin review

An insert trigger creates:
- An in-app receipt notification for the reporter.
- An in-app new-report notification for each account in `admin_users`.

The receipt message says the team will review the report. This proves that database notifications are created; it does not prove a human has seen, acknowledged or begun investigating the case.

The `admin_review_trip_safety_report` RPC:
- Requires the caller to be in `admin_users`.
- Allows status values `under_review`, `resolved` and `dismissed`.
- Accepts an optional administrator note up to 2,000 characters.
- Updates the existing report row with one current status, note, reviewer and review timestamp.
- Creates an in-app notification to the reporter that the status changed.

The current review function does not create an append-only event history, assign a named case owner, record a decision rationale as a structured outcome, record an appeal, or require a second reviewer for severe cases.

### 3.3 Current user experience

- A trip safety/service report form is added to relevant assigned-trip cards in the passenger and driver flows.
- The current categories include unsafe driving, harassment/threatening behaviour, identity mismatch, vehicle condition, payment dispute, property damage and other.
- The form asks for a 10–2,000 character description and submits a confidential report.
- The interface says the team has been notified after the RPC succeeds. This should be changed in a future implementation to wording that accurately reflects receipt and human acknowledgement separately.
- The admin dashboard lists up to 100 recent safety reports and permits status updates with an optional internal note.
- The dashboard does not show a defined urgency score, due time, assignment queue, evidence panel, event timeline, appeal workflow or service-level monitoring.
- Trip chat is scoped to active assigned trips. It is not a general customer-support inbox or a durable complaint-management system.
- The emergency assistance panel explains that 112 opens the phone dialler and that TIMOVO does not contact emergency services or dispatch responders. Preserve this honest limitation until a staffed and tested emergency-response operation exists.

### 3.4 Verified gaps

The current system does not yet establish:
- A general support centre or support cases for non-trip issues.
- A dedicated driver support intake separate from passenger intake.
- Human acknowledgement and case ownership.
- Published, staffed response targets and escalation coverage.
- Priority triage and severe-incident escalation.
- A full case timeline or append-only status history.
- Evidence attachment handling, integrity metadata and retention rules.
- Structured fare, cancellation, lost-item, damage, payment, technical and account-appeal workflows.
- A formal response from the reported party where appropriate and safe.
- Independent appeal review and decision audit.
- A case reopen process or clear closure criteria.
- A staffing dashboard, backlog monitoring or service-level reporting.
- An offline/low-data support fallback.
- Verified emergency dispatch or responder coordination.

These are capability gaps, not evidence that existing reports or messages are being mishandled. Operational staffing and actual response performance were not measured in this read-only audit.

## 4. Support entry points

TIMOVO should provide a persistent **Help & Support** entry point for signed-in passengers and drivers, accessible from account/profile and booking history. The current booking-scoped safety report should remain available on eligible trip cards.

### 4.1 Passenger support categories

- Immediate safety concern.
- Driver conduct or harassment.
- Driver identity or vehicle mismatch.
- Unsafe vehicle or driving.
- Fare or offer dispute.
- Cancellation, waiting-time or no-show issue.
- Payment charged, pending or uncertain.
- Refund request.
- Lost property or damage.
- Booking, map, location or connectivity problem.
- Account access, privacy or verification.
- Accessibility or discrimination concern.
- Other.

### 4.2 Driver support categories

- Passenger threats, harassment or violence.
- Unsafe pickup or drop-off situation.
- Passenger identity or booking mismatch.
- Fare, offer or payment dispute.
- Cancellation, no-show or waiting-time issue.
- Property damage or lost item.
- Vehicle, document or verification issue.
- Account restriction or deactivation appeal.
- App, navigation, connectivity or location problem.
- Discrimination or accessibility concern.
- Other.

The same underlying case system should support both roles. Role-specific language may improve usability, but neither side should receive a weaker route to assistance.

### 4.3 Entry point design

A support request should capture only information needed to route the issue:
- Case category and short description.
- Related booking, where relevant.
- Whether anyone is in immediate danger.
- Preferred safe contact method and contact availability.
- Optional supporting files, only after secure upload and retention controls exist.

Never ask a user to enter a password, full payment-card details, one-time password or secret authentication code in a support message.

## 5. Priority and triage

Triage must be based on potential harm and time sensitivity, not on whether the reporter is a passenger, driver, high spender or highly rated user.

| Priority | Examples | Required handling |
|---|---|---|
| P0 — Immediate danger | Active threat, assault, serious road danger, medical emergency, credible imminent harm | Display emergency guidance immediately; route to a staffed safety duty channel only if that channel is genuinely staffed; preserve relevant evidence; follow local emergency escalation policy |
| P1 — Urgent safety | Recent threat, harassment, unsafe vehicle, identity mismatch, serious intimidation after a trip | Human safety-team acknowledgement target, prompt risk assessment, protective interim measures where justified |
| P2 — Time-sensitive service/payment | Payment charged but booking/payment state unclear, active trip disruption, serious property damage, driver stranded | Dedicated operational queue with clear ownership and updates |
| P3 — Standard service | Fare disagreement, cancellation fee question, lost item without immediate risk, ordinary service complaint | Standard support queue with transparent progress |
| P4 — Account/how-to | Login help, profile, document guidance, general product question | Self-service guidance where safe, with human escalation available |

A reporter must be able to flag immediate danger without first completing a long form. The app must not promise that submitting a P0 form summons emergency services.

## 6. Response targets and honest service promises

The following are **proposed operating targets**, not current measured performance or guarantees. They must not be published as promises until TIMOVO has staffed the relevant hours, tested routing and demonstrated capacity.

| Priority | Proposed human acknowledgement target | Update expectation |
|---|---:|---|
| P0 | Immediate emergency guidance; human response target only when duty coverage is active | Continuous ownership while the immediate risk is being managed |
| P1 | Within 15 minutes during staffed safety coverage | Update at least every 30 minutes while urgent action is active |
| P2 | Within 1 hour during published support hours | Update at least every 4 hours during support hours |
| P3 | Within 1 business day | Update at least every 2 business days |
| P4 | Within 2 business days | Update when action is taken or more information is required |

If the target is missed, the case must remain visible as overdue and escalate to a supervisor. Do not auto-close a case because a timer expired. Publish support hours, local time zone and an accurate out-of-hours message for each operating city.

Before a city is activated, TIMOVO must confirm how urgent reports will be received and who is accountable outside ordinary business hours. If there is no staffed safety channel, say so plainly and direct users to local emergency services for immediate danger.

## 7. Case lifecycle

Adopt an explicit, auditable lifecycle:

1. **Submitted:** case accepted by the server and assigned a stable reference.
2. **Queued:** classified and awaiting assignment.
3. **Assigned:** named case owner or accountable duty queue is responsible.
4. **Acknowledged:** a human has reviewed the intake and sent a meaningful acknowledgement.
5. **Investigating:** relevant evidence and party responses are being assessed.
6. **Waiting for reporter:** a specific question or evidence request is outstanding.
7. **Waiting for other party:** a response is requested where appropriate and safe.
8. **Decision pending:** findings and proposed action are being checked.
9. **Resolved:** outcome and rationale communicated; any action completed or tracked.
10. **Dismissed:** evidence does not support the requested finding/action, with an explanation.
11. **Reopened:** new material evidence or a justified appeal has reopened the case.
12. **Closed:** administrative closure after outcome communication and any appeal window, not merely because an agent changed a status.

A safety case may need protective action before the investigation is complete. Record interim measures separately from final findings. An interim restriction is not a declaration of guilt.

## 8. Fair investigation and dispute resolution

### 8.1 Intake and acknowledgement
- Confirm receipt with a unique case reference.
- Tell the reporter the current state and what happens next.
- Identify whether there is immediate danger.
- Ask for only necessary additional information.
- Avoid exposing the reported person's private information.

### 8.2 Evidence review
Where relevant and lawfully available, review:
- Booking ID, status and authoritative state-transition timestamps.
- Driver offer and accepted fare.
- Payment-attempt status and provider verification records.
- Trip messages associated with that booking.
- Location records, including accuracy and staleness limitations.
- Vehicle and driver identity records that were valid for that booking.
- User-submitted photos/documents, once a secure evidence system exists.
- Prior related case outcomes only where access and relevance are justified.

Evidence must be interpreted with context. A missing GPS point does not prove misconduct. A message excerpt may omit context. A payment attempt marked successful is not, by itself, proof that a refund or driver payout has occurred. Do not rely on a current vehicle profile to prove which vehicle was used if booking-bound vehicle history is unavailable.

### 8.3 Fairness to both parties
- Notify the reported party of the substance of allegations when safe, lawful and appropriate.
- Provide a reasonable opportunity to respond.
- Do not reveal the reporter's sensitive contact details unnecessarily.
- Do not require direct confrontation or mediation in cases involving threats, violence, harassment or coercion.
- Keep safety investigations separate from star ratings and ordinary customer-service dissatisfaction.
- Use proportionate measures based on evidence, severity, recurrence and immediate risk.
- Record why evidence was considered reliable or insufficient.

### 8.4 Resolution options
Depending on facts and policy:
- Explanation or information correction.
- Fare/payment reconciliation.
- Refund or adjustment through an authorized payment workflow.
- Lost-property coordination.
- Apology or service recovery where appropriate and voluntary.
- Coaching or warning.
- Temporary safety restriction pending investigation, with review and expiry.
- Account or driver eligibility action after due process.
- Referral to emergency services or competent authorities where legally required or appropriate.

Support agents must not promise refunds, compensation, account reinstatement or a disciplinary outcome before the authorized decision is made.

## 9. Payment and fare disputes

Payment cases must be handled against authoritative server-side payment records, not screenshots alone.

Required future case checks:
- Booking ID, accepted fare and currency.
- Payment-attempt ID, provider, reference and current status.
- Provider-side verification and webhook event history.
- Amount paid, amount refunded and timestamps.
- Whether the booking was cancelled or completed and when.
- Whether a refund has actually been initiated and confirmed.
- Whether a separate driver payout/settlement has occurred.

Current audit context identifies important payment-integrity gaps: payment attempts exist, but booking-level paid state and an immutable financial ledger were not established; webhook-to-booking reconciliation, refund lifecycle and cancellation coordination require further engineering. **Live payments remain NO-GO until those blockers are resolved and tested.**

Never ask a user to pay a second time merely because the first attempt looks uncertain. First verify the existing attempt and provider reference. A support agent must not directly edit payment status or fabricate a refund confirmation.

## 10. Evidence, privacy and security

A future evidence service must:
- Use private storage, not public buckets.
- Restrict uploads to authenticated case participants and authorized case handlers.
- Use short-lived signed access links.
- Validate file type, actual content, size and malware risk server-side.
- Store uploader, timestamp, case ID, file hash, content type and review-access history.
- Prevent public listing and cross-case access.
- Avoid placing sensitive evidence in ordinary notifications or analytics.
- Define retention, deletion, legal hold and access-request processes before launch.
- Preserve an audit trail when evidence is viewed, downloaded, added or removed.

Do not record calls, video or ambient audio by default. Any future recording feature requires clear consent, local-law review, a defined purpose, strict access and retention controls, and an alternative for people who do not consent.

Do not expose precise trip location or private trip messages to general support staff by default. Grant the minimum case-specific access required and log it.

## 11. Case data model — proposed, additive

The following is a proposed logical design, not a migration or claim about existing tables.

### 11.1 Support cases
A new `support_cases` table could contain:
- `id` UUID and human-readable reference.
- `created_by`, `subject_user_id` where applicable.
- `booking_id` nullable for general account/product cases.
- `category`, `priority`, `status`.
- `subject` and sanitized description.
- `assigned_team`, `assigned_to`, `acknowledged_at`.
- `due_at`, `last_customer_update_at`, `resolved_at`, `closed_at`.
- `resolution_code`, `resolution_summary`.
- Created/updated timestamps and version/concurrency fields.

### 11.2 Case events
A separate append-only `support_case_events` table should record:
- Case ID, event type, actor ID and actor role.
- Previous and new status/priority/assignment where relevant.
- Public message or private internal note classification.
- Reason code and timestamp.
- Correlation IDs for system events.

Existing event history must never be rewritten to make an old decision appear different. Corrections should be additional events.

### 11.3 Case messages and attachments
Use case-scoped messages with explicit visibility:
- Reporter-visible response.
- Internal-only case note.
- System-generated status event.

Attachments should reference private object paths and metadata, not public URLs. The access layer must enforce case membership and authorized staff roles.

### 11.4 Assignment and escalation
Assignment should use a controlled server-side operation with:
- Role and team authorization.
- Workload and availability awareness.
- Escalation and reassignment reason.
- Assignment history.
- Overdue queue and supervisor escalation.

Do not let an ordinary client update `assigned_to`, priority, resolution or internal notes directly.

### 11.5 Relationship to existing reports
Do not replace or destroy `trip_safety_reports`. First decide whether to:
- Keep it as the restricted safety-intake record and create a linked support case; or
- Migrate through a reviewed, reversible, additive mapping with verified foreign keys and preserved IDs/history.

The preferred first step is a linked case model, preserving the existing report record as the original safety submission. No migration should be designed until backups and restore evidence are verified.

## 12. Notifications and communication

A notification should state exactly what happened:
- “We received your report. Reference …”
- “A support specialist has acknowledged your case.”
- “Your case is being reviewed.”
- “We need more information from you.”
- “A decision has been made. Open your case for the explanation.”

Do not say “our team has been notified” if only a database notification was queued and there is no monitored duty process. Do not say “resolved” when a case has merely been marked resolved internally but the reporter has not been informed.

Support communications should be:
- Plain-language and respectful.
- Available in English initially, with localization planned for launch markets.
- Concise and accessible on low-end devices.
- Clear about next steps, response hours and limitations.
- Free of threats, blame, sarcasm or assumptions of guilt.

## 13. Driver and passenger protection during a live trip

- Keep the emergency guidance visible on active trip screens.
- Preserve the clear statement that the 112 link opens the phone dialler; it does not dispatch TIMOVO responders.
- Provide a quick “I feel unsafe” route that asks minimal questions and offers immediate local emergency guidance.
- Provide a safe-exit flow only after operational and legal review; never encourage a driver to abandon passengers in an unsafe location or a passenger to exit into traffic.
- Allow a report to be submitted after a trip and from trip history, subject to a published reporting window and an exception path for delayed discovery.
- Do not force a user to use in-trip chat to report threats or abuse.
- Do not expose the reporter's live location to the other party through the support flow.

## 14. Appeals and account restrictions

Any significant restriction, suspension, deactivation or denial of eligibility must:
- Identify the relevant policy category.
- Explain the decision in understandable terms, subject to lawful safety/privacy limits.
- Distinguish temporary protective measures from final findings.
- Provide a deadline and method for appeal.
- Allow relevant new evidence.
- Be reviewed by a person not responsible for the original decision where practicable.
- Record appeal submission, reviewer, outcome, reasons and timestamps.
- Restore access promptly if the restriction is overturned, subject to any independent eligibility requirements.

Do not automatically suspend a person solely because a report was filed, a rating was low, or an allegation is unverified. For credible imminent risk, a temporary proportionate safeguard may be necessary while a prompt human review takes place.

## 15. Support team operating model

Before public operations, define:
- A support owner for each active city.
- A safety duty owner and escalation backup.
- Published support hours and out-of-hours handling.
- Trained staff for safety, payments, driver operations and account access.
- Role-based access and confidentiality training.
- Standard operating procedures and decision authority.
- A supervisor for overdue, appealed and high-severity cases.
- A documented referral pathway for emergency services and legal requests.

One person may cover multiple roles during a small pilot, but the responsibility and availability must be explicit. Do not advertise 24/7 human support unless it is genuinely staffed and tested 24/7.

## 16. Metrics and accountability

Track aggregate operational measures without exposing case details:
- Time to first human acknowledgement by priority.
- Time to assignment and time to resolution.
- Percentage of cases overdue.
- Reopen and appeal rates.
- Appeal overturn rate.
- Payment dispute resolution time.
- Safety-case escalation compliance.
- Repeat issue categories and root causes.
- Customer and driver satisfaction after resolution.
- Support availability by city and hour.

Do not reward agents for closing cases quickly at the expense of fair outcomes. Review case quality and user feedback, not just closure counts. Avoid performance targets that discourage staff from escalating serious cases.

## 17. Rollout and acceptance gates

### Phase 0 — Operational readiness
- Name accountable support and safety owners.
- Publish real support hours and emergency limitations.
- Train staff and approve case-handling policies.
- Verify backup and restore capability before changing existing case data.

### Phase 1 — Product and data design
- Define case taxonomy, roles, event history, privacy model and retention.
- Map existing safety reports without altering them.
- Threat-model cross-user access and staff privilege boundaries.
- Design mobile and low-bandwidth experience.

### Phase 2 — Engineering in isolated test environment
- Implement additive schema and server-authorized RPCs.
- Add case assignment, append-only event history and case messages.
- Add private evidence storage only after security review.
- Add queue filters, overdue escalation and notification delivery tracking.
- Preserve existing trip safety report submission and read permissions.

### Phase 3 — Security and workflow testing
- Passenger cannot read another passenger's case.
- Driver cannot read unrelated driver or passenger cases.
- Reported party cannot see reporter-only private notes or evidence.
- Non-admin cannot access internal case notes.
- Support agent cannot change payment truth or bypass financial authorization.
- Status changes and assignment changes are authorized and append-only.
- Duplicate submissions are idempotent or return the existing case reference.
- Case reopening, appeal and reassignment preserve history.
- Notification failure is visible and does not falsely mark a case as acknowledged.
- Upload validation and signed-link expiry are enforced server-side.
- P0/P1 escalation paths are exercised with real staffed duty coverage.

### Phase 4 — Limited pilot
- Pilot in one operational city only after support staffing and safety coverage are verified.
- Use synthetic test cases first, then a small controlled pilot.
- Measure actual acknowledgement, resolution and appeal outcomes.
- Pause expansion if urgent cases are missed or support backlog becomes unsafe.

### Phase 5 — City-by-city expansion
- Expand only when staffing, local emergency information, training, case performance and incident escalation are ready.
- Revalidate local privacy, consumer, transport, employment and data-retention obligations.

## 18. Decisions required before implementation

1. What support hours can TIMOVO genuinely staff during the first pilot?
2. Who is the named accountable owner for urgent safety cases and backup coverage?
3. Should general support and safety cases share one case inbox with strict role separation, or use separate queues linked by a common case ID?
4. What local legal and data-retention requirements apply to each launch jurisdiction?
5. What response targets can be met based on actual staffing and pilot measurements?

These decisions must be answered before publishing response-time promises or activating new support features.

## 19. Explicit implementation boundary

This document is a specification only. During this task:
- No source code was changed.
- No database schema, function, policy or row was changed.
- No account, booking, report, notification, payment or storage object was changed.
- No support staffing or response-time capability is claimed to exist.
- No production deployment or launch was performed.

TIMOVO should proceed from a verified backup and restore baseline, then implement the support case system in an isolated test environment. Existing safety reports and customer data must be preserved.