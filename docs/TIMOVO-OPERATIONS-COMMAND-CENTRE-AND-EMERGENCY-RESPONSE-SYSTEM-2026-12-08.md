# TIMOVO Operations Command Centre and Emergency Response System

**Date:** 8 December 2026  
**Repository:** `XpensiveMide/Timovo`  
**Development branch:** `feature/timovo-live-trip-map`  
**Status:** Read-only operations, product and technical specification — not implemented  
**Scope:** Nigeria-first pilot; jurisdiction-specific adaptation required for expansion  
**Change boundary:** Documentation only. No accounts, bookings, messages, reports, notifications, staff records, database schema, code, storage, payments, settings or deployments were changed.

## 1. Executive decision

TIMOVO needs one accountable operating model for the moments when the app cannot solve a problem by itself. The Operations Command Centre (OCC) is the proposed coordination function for passenger support, driver support, active-trip safety, city operations, incidents, service recovery and platform reliability.

It is not merely a dashboard. It is a staffed operating process with:
- A defined duty owner for every operating period.
- Separate urgent safety and routine service queues.
- Clear case ownership and escalation.
- Verified contact channels.
- Reliable status and delivery acknowledgements.
- An auditable decision history.
- Trained people with limited, role-based access.
- Backup arrangements when a person, network or system fails.

**Launch recommendation remains NO-GO for public dispatch until a real support rota, escalation process, tested case workflow, backup/restore evidence and city readiness are established.** A database notification or active city flag is not an operations centre.

## 2. Operating principles

1. Passenger and driver receive equal dignity and access to support.
2. Immediate threats to life or physical safety take precedence over service recovery.
3. Direct users to local emergency services when immediate danger exists; never tell them to wait for TIMOVO.
4. Never claim a human has been notified, a case assigned or emergency help dispatched without evidence.
5. Every open case has one accountable owner, a current status and a next action.
6. Reports are allegations until assessed; avoid automatic guilt or punitive action.
7. Preserve relevant evidence lawfully and restrict access.
8. Use the least intrusive action that reasonably addresses the risk.
9. Be transparent about operating hours and response limitations.
10. Keep the service usable on low bandwidth and provide a fallback when app connectivity fails.
11. Use documented, repeatable procedures rather than relying on one founder's phone.
12. Learn from incidents and near misses without discouraging honest reporting.

## 3. Existing verified foundation and gaps

Read-only review of current documentation, frontend behavior, public schema and selected database function definitions found:

### 3.1 Existing capabilities
- A `trip_safety_reports` table records booking, reporter, reported participant, category, description, status and latest review metadata.
- `submit_trip_safety_report` requires authentication, checks that the reporter is a booking participant, derives the other participant from the booking and enforces an allowed category and description length.
- A trigger creates in-app notifications for the reporter and accounts in `admin_users`.
- `admin_review_trip_safety_report` checks admin membership and can set `under_review`, `resolved` or `dismissed`, with one current note/reviewer/time.
- Booking status changes create in-app notifications for passenger and assigned driver.
- Passenger and driver cancellation RPCs validate booking ownership/assignment and allowed pre-trip states.
- The app has an emergency control that can show a 112 call prompt on active trip screens.
- Existing support documentation describes fair review, complaint categories and the need for human accountability.

### 3.2 Important limitations
- In-app notification insertion does not prove delivery, visibility or human acknowledgement.
- The current safety-report review function overwrites the current status/note metadata; a complete append-only case event timeline is not established.
- No demonstrated duty roster, case assignment queue, service-level clock, escalation acknowledgement or on-call fallback exists.
- The emergency prompt does not itself prove a successful call, TIMOVO dispatch or responder arrival.
- The existing booking notification trigger creates database notifications, not proof that SMS, push, email or a recipient device received them.
- No end-to-end offline incident intake and recovery workflow is established.
- No evidence that all advertised operating hours are covered by trained staff.
- No proven city-level command/incident ownership model is in place.

The current system is a useful foundation, not a fully staffed customer-support operation.

## 4. What the Operations Command Centre owns

The OCC coordinates, but does not replace emergency services, police, hospitals, insurers, payment providers, local authorities or the user's own judgment.

Core functions:
- **Safety desk:** active threats, harassment, assault, unsafe driving, identity mismatch and serious vehicle hazards.
- **Passenger care:** booking help, cancellations, pickup problems, lost property and service complaints.
- **Driver care:** passenger misconduct, unsafe pickup/drop-off, breakdowns, account access and operational help.
- **Trip operations:** assignment failure, late arrival, route/location data failure, trip status inconsistency and safe recovery.
- **Payments and reconciliation:** payment-status questions and disputes routed to authorized finance staff; no manual claim that money moved without provider/ledger evidence.
- **City operations:** driver availability, service-zone status, local incident patterns, operating-hour controls and partner escalation.
- **Platform reliability:** app outage, location service degradation, notification delivery failure, authentication problems and suspected security incidents.
- **Quality and appeals:** fair review, policy consistency, complaint trends and independent appeal.

Do not give every agent access to every function. Safety evidence, identity documents, payment records and account restrictions require separate permissions.

## 5. Case taxonomy and priority

Every incoming request is classified by risk and operational need. Users should not have to understand internal department names.

### P0 — Immediate danger / life safety
Examples: active assault or threat, suspected abduction, serious injury, medical emergency, credible imminent violence, person trapped in immediate danger.

Actions:
1. Tell the person to contact local emergency services immediately if able.
2. Do not delay emergency contact while collecting a TIMOVO form.
3. If staffed safety duty is available, alert the duty lead through the tested urgent channel.
4. Assign one human owner and record acknowledgement.
5. Preserve only relevant evidence under the incident protocol.
6. Escalate to the designated senior duty manager.
7. Keep the person informed without making promises beyond confirmed actions.

### P1 — Serious safety / urgent risk
Examples: harassment, threatening conduct, unsafe driving, identity or vehicle mismatch, credible stalking concern, dangerous vehicle condition, passenger/driver stranded in an unsafe location.

Actions: prompt human triage during published support hours, protective next steps, evidence preservation and escalation where risk increases.

### P2 — Urgent service disruption
Examples: breakdown, driver cannot locate pickup, passenger cannot contact driver, trip status stuck, lost item needed urgently, payment state blocks a current journey.

Actions: practical service recovery, safe alternative, accurate status and follow-up owner.

### P3 — Routine support
Examples: fare explanation, receipt, profile update, ordinary lost property, feedback, non-urgent account question.

Actions: queue, acknowledgement, clear expected response window and case closure after resolution.

### P4 — Platform or security incident
Examples: outage, suspicious account access, data exposure, mass notification failure, payment-provider outage or GPS service degradation.

Actions: route to technical/security incident process, preserve logs, limit access and coordinate user communication.

A category is only a starting signal. Trained staff must reassess priority when new information arrives. A user must be able to request urgent human review if the initial category was wrong.

## 6. Service levels: publish only what staffing can meet

The following are proposed internal targets for a small, staffed pilot, not current capabilities or public promises. They must be validated in tabletop exercises and measured before publication.

| Priority | Proposed acknowledgement target during staffed hours | Initial action |
|---|---:|---|
| P0 | Immediate alert to duty lead; human acknowledgement target under 2 minutes where a staffed channel exists | Direct emergency-service guidance; safety lead takes ownership |
| P1 | Within 10 minutes | Human triage and protective next steps |
| P2 | Within 30 minutes | Assign operations owner and recovery action |
| P3 | Within 1 business day | Queue and respond with a clear case reference |
| P4 | On-call technical acknowledgement according to incident severity | Contain, investigate and communicate |

These are planning targets, not guaranteed emergency response times. The OCC must not advertise 24/7 coverage until a tested rota and backup are funded and staffed for every hour. Outside published support hours, the app must show the next available support window and urgent local emergency guidance.

Measure acknowledgement separately from resolution. A difficult investigation may take longer than a first response; users should receive periodic updates rather than silence.

## 7. Staffing and accountability

### 7.1 Minimum pilot roles
- **Duty Operations Lead:** accountable for the shift, prioritization and escalation.
- **Safety Case Handler:** handles P0/P1 safety cases and sensitive evidence.
- **Passenger Support Agent:** passenger booking and service issues.
- **Driver Support Agent:** driver operational and safety support.
- **Technical On-call Owner:** app, backend, notification, location and security incidents.
- **Finance/Payments Reviewer:** payment status, reconciliation and refunds when enabled.
- **City Operations Coordinator:** local supply, operating area and partner coordination.
- **Independent Appeals Reviewer:** reviews significant decisions not made by the original case owner.

In a tiny pilot, trained staff may cover multiple non-conflicting roles, but one person must not investigate their own alleged misconduct or independently approve their own appeal. Sensitive cases require separation of duties.

### 7.2 Shift handover
Every shift handover includes:
- Open P0/P1/P2 cases and current owner.
- Next action and due time.
- Contact attempts and confirmed outcomes.
- Active platform incidents.
- City/driver supply constraints.
- Any legal hold or restricted evidence access.
- Named receiving person and handover acknowledgement.

Never leave an urgent case assigned only to a person whose shift has ended.

### 7.3 Absence and outage fallback
Maintain:
- Primary and secondary duty contacts.
- A tested escalation channel independent of the primary app.
- A documented absence/failed-acknowledgement escalation.
- A manual incident log with restricted access and later reconciliation.
- A clear public support-hours message.
- A safe shutdown procedure for a city if support coverage fails.

Do not use a personal phone or informal chat group as the only permanent incident record.

## 8. Case lifecycle and user experience

Proposed lifecycle:
1. **Received:** system accepted the request; no human review implied.
2. **Queued:** awaiting a case owner.
3. **Assigned:** named role/person accepted responsibility.
4. **Acknowledged:** a human has reviewed the initial report and the user has been sent a truthful acknowledgement.
5. **Investigating:** evidence and participant responses are being assessed.
6. **Action pending:** a documented next step is underway.
7. **Resolved:** outcome and rationale recorded.
8. **Appeal requested:** a different authorized reviewer is required.
9. **Appeal review:** independent review underway.
10. **Closed:** final outcome communicated and retention schedule applied.

Each case should show a reference, current status, last update and expected next update. Avoid exposing staff personal contact details. Users must be able to add relevant information without opening duplicate cases unnecessarily.

### 8.1 Acknowledgement delivery
Use a delivery ladder:
- In-app inbox/notification.
- Push notification where permission and token are valid.
- SMS or email only where consent, provider delivery and cost are handled.
- Human call-back only where the person requested/consented or urgent protocol requires lawful contact.

Track attempted, accepted by provider, delivered where supported, and human acknowledgement as separate states. Do not equate provider acceptance with delivery to a person's screen.

## 9. Incident command procedure

For a serious event, one duty lead coordinates the response. The lead should not improvise medical, police or legal advice.

### 9.1 First response
- Establish whether anyone is in immediate danger.
- Ask only the minimum information needed to understand location and urgent risk.
- Encourage local emergency services when appropriate.
- Confirm the safest available communication method.
- Avoid asking the person to confront the other participant.
- Avoid repeated calls/messages that could expose or escalate the situation.
- Tell the user what TIMOVO can and cannot do.

### 9.2 Stabilization
- Assign case owner and next update time.
- Preserve relevant booking/assignment and communication records.
- Record actions with timestamp and staff identity.
- Coordinate with emergency services or other authorized bodies only through lawful channels.
- Apply proportionate temporary platform safeguards only when justified and authorized.
- Protect the reporter from unnecessary disclosure and retaliation.

### 9.3 Resolution and learning
- Explain the decision and any limits on information that can be shared.
- Offer appeal for consequential decisions.
- Review whether product, training, vehicle or operational changes are needed.
- Record de-identified lessons for safety review.
- Do not publish identifiable incident details.

## 10. City operating model

Every active city requires an explicit operating boundary and accountable local owner.

City readiness record should include:
- Approved operating zones and hours.
- Verified driver/vehicle supply by zone and shift.
- Named city operations contact and backup.
- Safety escalation coverage.
- Local emergency number/referral verification.
- Local legal, insurance and licensing sign-off.
- Driver onboarding and conduct training.
- Passenger communication and service recovery.
- Connectivity and GPS limitations.
- Incident response tabletop result.
- Suspension/closure criteria.

An active `service_cities` flag is not proof of readiness. If there is no duty coverage, no verified driver supply or a material safety/security incident, pause new bookings in the affected area using an authorized, tested process. Do not strand an active passenger; prioritize safe completion and communication.

The initial city list is Akure, Ado-Ekiti, Osogbo, Ibadan, Lagos and Benin City, but only one tightly bounded pilot zone should be activated after readiness evidence is complete. No city expansion should be inferred from a configuration flag.

## 11. Driver and passenger service standards

### 11.1 Respectful communication
- Use calm, plain language.
- Do not blame a person for reporting.
- Do not mock accents, language, disability, gender, location or income.
- Do not pressure either party to withdraw a complaint.
- Do not threaten ratings, account access or livelihood to end a dispute.
- Offer text-based help where voice calls are unsafe or inaccessible.

### 11.2 Driver assistance
Support should cover:
- Passenger threats, abuse or unsafe conduct.
- Unsafe pickup/drop-off.
- Breakdown and vehicle defect.
- Route or location failure.
- App crash, booking mismatch or lost connectivity.
- Payment status and fare dispute.
- Account restriction explanation and appeal.
- Lost property and incident follow-up.

### 11.3 Passenger assistance
Support should cover:
- Driver/vehicle mismatch.
- Driver no-show or late arrival.
- Unsafe pickup or route concern.
- Harassment or threatening behaviour.
- Lost property, cancellation and fare dispute.
- Accessibility or family-travel needs.
- App/network/location failure.
- Payment status and refund query where payment is enabled.

## 12. Payments and refunds: strict evidence boundary

The current project has not established a complete payment ledger, atomic booking/payment reconciliation and refund workflow. The OCC must not:
- Mark a payment successful based only on a screenshot or user statement.
- Promise a refund before provider and ledger status are verified.
- Ask users to send card PIN, OTP, password or full payment credentials.
- Make informal cash adjustments without an authorized audit trail.
- Enable online payment simply to reduce support workload.

When payments are introduced, finance staff must use provider references, webhook/reconciliation status, immutable ledger entries, refund authorization and separation of duties. Any manual exception requires dual review and recorded rationale.

## 13. Technical architecture proposal

Logical model only; no schema changes made.

Potential additive entities:
- `support_cases`: case ID, requester, category, priority, source, booking reference, current status, assigned team/owner, next-update deadline, created/updated/closed times.
- `support_case_events`: append-only status, assignment, acknowledgement, contact attempt, escalation, note and decision events.
- `support_case_messages`: case-scoped user/agent communication with visibility and delivery states.
- `support_case_attachments`: private evidence references, file type, size, uploader, retention and access metadata.
- `support_duty_roster`: staff role, coverage interval, primary/backup and handover acknowledgement.
- `support_escalations`: source case, target role, due time, acknowledged time and outcome.
- `support_service_hours`: city, channel, coverage and published availability.
- `platform_incidents`: severity, affected service/city, owner, start/end, mitigation and post-incident review.
- `support_audit_events`: sensitive record access and privileged actions.

Do not duplicate the existing safety-report data blindly. Decide whether a safety report becomes a specialized support case through a stable reference or remains its own domain record linked to a case. Preserve existing IDs and history.

### 13.1 Security requirements
- RLS on every user-accessible support table.
- Requester can read only their own case and authorized messages.
- Assigned staff can access only cases within role and assignment scope.
- Safety evidence requires stricter permissions than routine case text.
- Admin membership alone should not imply unrestricted evidence access.
- Privileged RPCs validate caller, role, state transition, ownership and input bounds.
- Append-only events; no client-side ability to rewrite case history.
- No broad authenticated table-wide DELETE/TRUNCATE permissions.
- Rate limits and abuse controls for case creation and attachments.
- Malware scanning and strict file type/size limits for uploads.
- Encryption at rest and in transit; signed access links with short expiry where appropriate.
- Audit privileged reads, exports, assignment and decisions.
- Retention and deletion by documented lawful schedule.
- No service-role secrets in browser code.

### 13.2 Reliability and idempotency
- Unique request idempotency key to prevent duplicate cases on retry.
- Server-side state transition validation.
- Transactional creation of case plus initial event.
- Durable queue/outbox for external notifications.
- Retry with backoff and dead-letter handling.
- Separate provider-delivery state from human acknowledgement.
- Reconciliation job for notification events that fail or remain uncertain.
- Monitoring for queue age, unassigned P0/P1 cases and failed escalation.
- Manual fallback when database or push provider is unavailable.

### 13.3 OCC dashboard
Dashboard views should include:
- Unassigned P0/P1 cases, visually prominent.
- Cases approaching acknowledgement/update deadlines.
- Assigned owner and backup.
- City and active booking reference.
- Contact/delivery state.
- Case event timeline.
- Evidence access controls.
- Platform incident banner.
- Shift handover queue.
- Audit trail and escalation outcome.

Do not show full identity documents, private trip coordinates or sensitive evidence in a general-purpose queue preview.

## 14. Outage and continuity playbooks

### App unavailable
- Publish an independently hosted status/support page.
- Provide verified contact route and operating hours.
- Do not accept new bookings if booking state cannot be trusted.
- Continue to support already-active trips through the documented fallback.

### Location service degraded
- Show stale/unavailable state; never simulate live movement.
- Offer direct participant communication and emergency guidance.
- Record the incident and affected service scope.
- Pause new dispatch if safe operation cannot be supported.

### Notification provider failure
- Keep the in-app case state durable.
- Retry delivery through configured channels.
- Escalate urgent cases through the independent duty channel.
- Do not display “delivered” without evidence.

### Database or authentication outage
- Do not ask staff to bypass access controls or share credentials.
- Use restricted manual continuity log.
- Avoid duplicate or contradictory booking actions.
- Reconcile all manual events after service restoration.
- Follow backup/restore and incident communications procedure.

### Safety duty unavailable
- State clearly that TIMOVO human safety support is unavailable.
- Show local emergency instructions.
- Pause new public trips if the advertised service requires support coverage that cannot be provided.
- Escalate staffing failure to executive owner.

## 15. Incident categories and playbook checklist

For every category, define trigger, first message, owner, evidence, escalation, closure and appeal.

| Category | First priority | Responsible function |
|---|---|---|
| Active violence / immediate threat | P0 | Safety duty lead |
| Medical emergency | P0 | Safety duty lead; emergency services |
| Harassment / intimidation | P1 or P0 by immediacy | Safety case handler |
| Driver/vehicle mismatch | P1 | Trip operations + safety |
| Breakdown / unsafe vehicle | P1/P2 | Driver care + city operations |
| Driver no-show / pickup failure | P2 | Passenger support |
| Passenger abuse / unsafe conduct | P1 or P0 by immediacy | Driver care + safety |
| Lost property | P2/P3 | Support |
| Fare or payment dispute | P2/P3 | Support + finance |
| App outage / GPS failure | P2/P4 | Technical on-call |
| Suspected data breach/account takeover | P4, escalate by risk | Security/technical lead |
| Account restriction appeal | P3 unless safety-critical | Independent appeals reviewer |

## 16. Training and quality assurance

Before handling live cases, staff must complete:
- TIMOVO booking lifecycle and state limitations.
- Passenger and driver mutual conduct standards.
- De-escalation and trauma-informed communication.
- Emergency escalation and limits of non-emergency staff.
- Child safeguarding and vulnerable-person protocols.
- Privacy, evidence handling and data minimization.
- Fraud, impersonation and social-engineering awareness.
- Payment security and prohibited credential requests.
- Accessibility and respectful language.
- Case documentation and independent appeals.

Use synthetic scenarios and tabletop exercises. No training exercise should place real users at risk or trigger real emergency calls.

Review a sample of closed cases for quality, fairness, response accuracy and privacy. Staff must have a safe channel to report misconduct by colleagues or management.

## 17. Metrics and management review

Measure:
- P0/P1 acknowledgement time and unassigned age.
- Percentage of cases with named owner and next action.
- First response and resolution time by category.
- Cases reopened and appeal outcomes.
- Notification attempt/provider acceptance/delivery where available.
- Escalation failures and missed handovers.
- Passenger and driver satisfaction after case closure.
- Repeat safety concerns and substantiated incident patterns.
- City support coverage and staffing gaps.
- Platform incident duration and affected bookings.
- Refund/reconciliation exception rate when payments are enabled.
- Unauthorized access and privacy incidents.

Do not reward staff for closing cases quickly at the expense of fair resolution. Do not suppress reports to improve dashboard statistics. Interpret incident rates against trip volume and reporting confidence.

## 18. Launch gates

### Gate A — Governance
- Named executive owner and safety lead.
- Written incident policy, escalation matrix and appeals procedure.
- Verified local emergency guidance.
- Privacy, legal and insurance review.

### Gate B — People
- Trained primary and backup duty personnel.
- Published service hours supported by rota.
- Shift handover and absence coverage.
- Independent reviewer for consequential decisions.

### Gate C — Technology
- Durable case state and append-only history.
- Assignment, acknowledgement and escalation.
- Delivery-state accuracy.
- Role-based access, audit and evidence protection.
- Offline fallback and idempotent retry.
- Security and abuse testing.

### Gate D — Operations
- Tabletop scenarios passed.
- Realistic staffing load tested.
- City readiness record signed.
- Support channels tested from passenger and driver devices.
- Safe pause procedure proven.

### Gate E — Pilot
- Small invited cohort only.
- Limited zone and hours.
- Daily review of serious incidents.
- Clear stop criteria and named authority to pause service.

Do not open public dispatch until every applicable gate has evidence and sign-off.

## 19. Implementation order

1. Recover migration provenance and complete a verified database plus Storage backup/restore rehearsal.
2. Confirm current safety report and notification behavior with automated tests.
3. Design support case lifecycle and permissions without replacing existing reports.
4. Implement append-only event history and human assignment/acknowledgement in an isolated test environment.
5. Add durable notification delivery tracking and escalation.
6. Build role-specific OCC views with least-privilege access.
7. Establish staff rota, training and independent appeal coverage.
8. Run security, concurrency, outage and tabletop tests.
9. Conduct a closed pilot only after explicit approval.
10. Review evidence and only then expand coverage.

No production schema or code changes are authorized by this document.

## 20. Decisions required

1. What hours can TIMOVO genuinely staff in the first pilot city?
2. Who is the accountable duty lead and who is the backup?
3. Which contact channels can be monitored independently of the app?
4. Which P0/P1 escalation route is legally and operationally verified?
5. Who can apply temporary protective restrictions, and who independently reviews them?
6. What response targets can the actual staffing model sustain?
7. What information may support agents see by default, and what requires safety-case access?
8. Which service types and zones must pause if support coverage fails?
9. How will a manual incident log be secured and reconciled after an outage?
10. Who signs the final city readiness and public-launch decision?

## 21. Explicit non-implementation statement

This is a specification and read-only audit:
- No staff accounts or duty rota were created.
- No support case or safety report was created or changed.
- No notification was sent to a passenger or driver.
- No phone call or emergency dispatch occurred.
- No booking, location, payment or account data was modified.
- No schema, RLS, RPC, application code, storage object or deployment was changed.
- No 24/7 support or human monitoring capability is represented as currently live.

**Operating standard:** every user who asks for help should know whether the request was received, whether a human owns it, what happens next and what TIMOVO cannot do. A reliable platform does not hide behind an automated notification.
