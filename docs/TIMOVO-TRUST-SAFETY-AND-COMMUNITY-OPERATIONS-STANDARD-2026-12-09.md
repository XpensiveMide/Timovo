# TIMOVO Trust, Safety and Community Operations Standard — Design Proposal — 2026-12-09

## 1. Purpose and status
This document defines the operating model TIMOVO should establish before inviting the public into a controlled pilot. It covers passenger and driver conduct, safety severity, complaint routing, escalation, staff responsibilities, temporary restrictions, fair review and appeals.

**Status: design proposal only.** It is not evidence that TIMOVO currently has a staffed safety desk, 24/7 monitoring, emergency dispatch, a trained operations team, or the response capacity described below. Proposed response targets become public promises only after staffing, training, tooling and end-to-end tests prove they can be met.

No production app, database, account, payment, storage, or deployment changes are included.

## 2. Operating principles
1. Human safety takes priority over trip completion, fare collection, ratings or driver utilisation.
2. The platform must never imply that a report submission is an emergency call or that a responder has been dispatched.
3. Treat passengers and drivers fairly. Apply the same evidence standard and conduct expectations to both.
4. Do not presume guilt from an allegation, a low rating, a cancellation or an automated signal alone.
5. Restrict access to sensitive reports, identity documents, messages and location data to people who need them for a defined case task.
6. Preserve evidence lawfully and proportionately; do not encourage users or staff to publish allegations or private information.
7. Explain important restrictions, give a route to challenge errors, and record the reason and decision-maker.
8. Do not promise nationwide service, 24/7 support or response times until each enabled operating area has verified capacity.

## 3. Conduct standard for every account

### Passenger expectations
- Treat drivers respectfully; no threats, harassment, discrimination, intimidation, violence or unwanted physical contact.
- Enter accurate pickup and destination details and be reachable during the pickup process.
- Do not request unlawful, dangerous or prohibited activity.
- Do not damage, steal from or deliberately soil a vehicle.
- Follow reasonable safety instructions, including seat-belt and vehicle-capacity requirements.
- Do not share another person's private details, trip link, phone number, image or location without permission, except where lawfully required for immediate safety.

### Driver expectations
- Drive lawfully and safely; never drive while impaired, dangerously fatigued or distracted by the app.
- Do not harass, threaten, discriminate against, intimidate, assault or unlawfully detain a passenger.
- Use only the approved, active vehicle assigned to the booking; do not substitute a vehicle or driver without the required passenger confirmation.
- Keep vehicle registration, insurance, licence and profile information current and truthful.
- Do not ask for an unauthorised fare change, force off-platform payment, or misrepresent a trip's status.
- Protect passenger identity, contact details, trip information and location.
- Do not use a passenger's personal information for marketing, contact after the trip, or any purpose unrelated to the booking without valid consent.

### Shared rules
- No weapons, illegal goods, trafficking, exploitation, theft, fraud, sexual harassment or violence through the service.
- No retaliation for making a good-faith report, participating in an investigation or appealing a decision.
- False reports deliberately made to harm another person may be reviewed, but a report must not be penalised merely because it cannot be substantiated.
- Ratings are feedback, not proof of misconduct. Safety cases require a separate review.

## 4. Incident severity and routing

| Level | Examples | Initial handling | Possible interim action |
|---|---|---|---|
| S0 — Immediate danger | Violence in progress, credible threat to life, serious medical emergency, suspected abduction | Tell user to contact Nigeria emergency services (112) immediately; TIMOVO report is secondary. If a staffed safety operator exists, escalate immediately under its verified protocol. | Restrict relevant account or trip access only where necessary and proportionate; preserve relevant records. |
| S1 — Critical safety | Sexual assault allegation, serious threat, stalking, dangerous driving with immediate risk, identity/vehicle substitution during an active trip | Priority human review as soon as the staffed service is available; do not represent an unstaffed queue as monitored. | Temporary safety hold may be appropriate based on credible risk; separate both parties if feasible. |
| S2 — Serious conduct | Harassment, discriminatory abuse, repeated intimidation, unsafe vehicle condition, suspected fraud affecting safety | Prioritised case review; collect each party's account and available evidence. | Warning, feature restriction, temporary hold or no action depending on evidence and risk. |
| S3 — Service complaint | Rudeness, lateness, route disagreement, property damage without immediate danger, fare disagreement | Standard complaint workflow; link payment issues to payment/refund support. | Coaching, fare review, mediated resolution where appropriate, or no action. |
| S4 — Product/support | App issue, lost item, accessibility request, account access | Route to the relevant support queue; lost-item handling must protect both parties' contact details. | Support action; no conduct penalty unless separate evidence warrants it. |

A user who reports immediate danger must see a prominent external emergency option. The existing `tel:112` action must continue to say that it opens the user's phone dialler and does not dispatch TIMOVO responders. The app must not wait for a report form to be completed before showing emergency instructions.

## 5. Proposed complaint and incident workflow
1. **Intake:** collect booking reference, reporter, category, description, approximate event time and safe contact preference. Do not require a long narrative before allowing a high-risk report.
2. **Immediate triage:** identify active-trip danger and direct users to emergency services. Ask only for information needed to route the case.
3. **Case creation:** assign a unique case ID, severity, owner, status and timestamps. Preserve a snapshot/reference to relevant booking, assigned driver/vehicle and payment attempt without copying unnecessary personal data.
4. **Evidence preservation:** retain relevant app events, booking state, vehicle assignment, payment provider reference, messages and location only where lawful, necessary and access-controlled. Avoid indiscriminate surveillance or indefinite retention.
5. **Separate accounts' statements:** invite each party to respond safely and independently where appropriate. Never reveal the reporter's private contact details or unnecessary personal information.
6. **Decision:** record findings, evidence considered, policy clause, rationale, action, decision-maker and review date.
7. **Notification:** tell each party only what they need to know. Do not disclose another person's confidential statement or internal security controls.
8. **Appeal/reopen:** provide a clear route to challenge factual errors or submit material new evidence. Urgent risk controls can remain in place during appeal where proportionate.
9. **Closure and retention:** close with a reason, record the outcome, apply a documented retention schedule and delete or de-identify data when no longer required, subject to legal holds.

## 6. Operational roles and separation of duties

### Safety case owner
- Owns triage, case timeline, evidence checklist, safe communications and follow-up.
- Cannot approve their own access outside role scope or erase case history.
- Escalates conflicts of interest and credible imminent risk.

### City operations lead
- Owns local driver onboarding quality, service-area readiness, vehicle/driver mismatch escalation and local operational coordination.
- Does not decide serious safety allegations alone where an independent reviewer is available.

### Trust and safety reviewer
- Applies conduct policy consistently, records evidence and rationale, recommends proportionate measures and manages appeals assigned to them.
- Must not be the sole reviewer of their own original decision on appeal.

### Payments support
- Handles fare/payment evidence, payment-attempt status, refunds and provider reconciliation.
- Must not mark a refund complete based only on a browser redirect or a user's claim; rely on verified provider and ledger state.

### Administrator / system custodian
- Manages role access and operational configuration with least privilege.
- Every privileged action must be attributable and logged.
- Admin database access is not a substitute for case ownership or trained safety operations.

### Staffing truth
Before a pilot, TIMOVO must name the actual people responsible for each role, verify their availability and train them. If only one operator is available, disclose the limited support hours and create an independent escalation/appeal arrangement before making serious enforcement decisions. Do not claim 24/7 monitoring without a real rota and tested coverage.

## 7. Interim restrictions, suspension and fairness

### Available measures (least restrictive first)
- Guidance or documented warning.
- Targeted feature restriction (for example, temporarily preventing new bookings or offers).
- Temporary account hold pending urgent safety review.
- Temporary driver-offline state or vehicle-specific hold.
- Longer suspension or permanent removal after documented review.

### Decision safeguards
- Assess severity, credibility, recency, corroboration, repeat pattern and immediate risk.
- A temporary precaution is not a final finding of guilt.
- Give the affected person a concise reason and expected review point, unless disclosure would create a concrete safety or investigation risk.
- Provide a way to submit an explanation and appeal.
- Do not impose automatic permanent bans based solely on ratings, unverified reports, demographic characteristics, location, or an opaque risk score.
- Apply consistent standards to passengers and drivers while recognising different platform capabilities and responsibilities.
- Keep a human accountable for consequential decisions.

### Driver cancellation policy
- An ordinary cancellation before trip start should not automatically imply misconduct or force a driver offline.
- Repeated avoidable cancellations may trigger coaching or a pattern review using fair context (e.g. passenger no-show, unsafe pickup, app/network fault, vehicle problem).
- A credible safety report may justify a temporary safety hold while reviewed.
- Make the status and reason visible to the driver; provide a route to correct errors and appeal.
- Restore availability only after eligibility checks pass; a safety hold must not be silently cleared by a normal online toggle.

### Passenger restrictions
- Apply equivalent evidence-based rules for threats, harassment, fraud, property damage and repeated abuse.
- Where a passenger is restricted, preserve access to safety reporting and appeal channels; do not block an emergency report because an account is suspended.

## 8. Privacy, evidence and security requirements
- Role-based access to report content, identities, attachments and location history.
- Separate public support information from confidential case notes.
- No public exposure of reporter identity or raw incident descriptions.
- Private evidence storage with short-lived, authorised access; never place identity documents or incident attachments in the public GitHub repository.
- Log access, downloads, status changes, exports and administrative actions.
- Define purpose-specific retention periods for reports, messages, location and payment evidence; legal holds must be explicit and reviewable.
- Provide a secure deletion/de-identification process consistent with applicable legal obligations.
- Do not use trip location as a general employee or driver surveillance feed; access only for a defined operational/safety purpose.
- Review third-party processors, access permissions, data transfer and breach response before launch.

## 9. Proposed service levels — internal targets, not current promises
These targets are planning goals only. They must not be displayed publicly until staffing and monitoring are funded, scheduled and tested.

| Queue | Planning target after a staffed pilot begins |
|---|---|
| S0 immediate danger | User directed to 112 immediately; staffed operator escalation only where a real operator is on duty |
| S1 critical safety | Acknowledge within 15 minutes during declared staffed coverage; otherwise clearly disclose next available coverage and keep emergency instructions visible |
| S2 serious conduct | Acknowledge within 4 staffed hours |
| S3 service complaint | Acknowledge within 1 business day |
| S4 product/support | Acknowledge within 2 business days |
| Appeal | Independent review target within 5 business days |

Measure actual acknowledgement and resolution times. Publish only service levels consistently met. Never imply a guaranteed emergency response based on an internal target.

## 10. Required operational dashboard
At minimum, a safety operations queue should show:
- Case ID, severity, status, received time, age and next action.
- Assigned owner and backup/on-duty status.
- Booking reference, trip state and approved vehicle reference.
- Safe contact preference and whether the user was directed to emergency services.
- Evidence checklist and access history.
- Escalation deadline, last acknowledgement and next review time.
- Restriction/hold status, reason, expiry/review date and appeal state.
- Resolution reason, outcome and retention/deletion date.

Use aggregate reporting for management; restrict personally identifiable details to case workers with a legitimate need.

## 11. Launch acceptance gates
Before any controlled public pilot:
1. Name and train the actual safety, operations, payments and appeal owners; document operating hours and backup coverage.
2. Test report submission and access using passenger, assigned driver, unrelated user, anonymous user, non-admin and admin test accounts in an isolated environment.
3. Prove report and admin notifications reach the monitored queue, including failures, retries and after-hours handling.
4. Test S0–S4 triage with scripted scenarios and verify emergency copy never implies TIMOVO dispatch.
5. Test evidence access, privacy, retention, export and deletion with synthetic data.
6. Test temporary holds, driver online/offline state, cancellation, reactivation and appeal, including attempts to bypass a safety hold.
7. Test payment dispute routing and refund state against verified provider outcomes.
8. Review policies for Nigerian legal/regulatory requirements and local emergency contact accuracy before launch.
9. Run tabletop exercises and a limited pilot drill; record failures and close them before widening access.
10. Publish only verified service areas, operating hours, support coverage and service-level commitments.

## 12. Decisions to resolve before implementation
- Who is the named safety case owner and backup for the first pilot?
- What exact hours can support be staffed at launch?
- Who independently hears an appeal if the original reviewer is the only admin?
- What retention periods apply to incident reports, trip messages and location evidence?
- Which high-risk categories trigger an immediate temporary hold, and what evidence threshold is required?
- What support channel is available if the in-app report cannot be submitted?
- Which city/service area has enough trained operational coverage to pilot safely?

## 13. Current evidence and non-claims
The read-only review found:
- An emergency dialler shortcut to 112 with an explicit no-dispatch disclaimer.
- A participant-bound trip safety report RPC with category and description validation.
- Notifications to the reporter and configured admin users on report creation.
- Admin-only report review states: under review, resolved and dismissed.
- Driver cancellation functions do not themselves change driver availability; the driver dashboard has a separate manual availability toggle.
- No proven staffed 24/7 safety desk, emergency dispatch, guaranteed response time, full incident event history or tested appeal workflow.

These findings describe the inspected implementation, not a guarantee of runtime behavior. Behavioral tests have not been performed against real users or bookings.

## 14. Change control
This is a design-only document on `feature/timovo-live-trip-map`. Do not implement schema, policy, front-end, notification or suspension changes until the full database/Auth/Storage backup and isolated restore are completed, the design decisions above are resolved, and synthetic tests plus rollback steps are approved. Keep all work at zero cost; do not enable paid infrastructure or upgrade plans.
