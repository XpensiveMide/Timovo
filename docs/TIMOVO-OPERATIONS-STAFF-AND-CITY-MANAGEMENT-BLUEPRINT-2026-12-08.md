# TIMOVO Operations Staff and City Management Blueprint

**Status:** Proposed operating model — requires product-owner and local legal review  
**Date:** 8 December 2026  
**Repository:** `XpensiveMide/Timovo`  
**Working branch:** `feature/timovo-live-trip-map`  
**Scope:** Operating model, role boundaries, city readiness, case handling and governance. This document does not implement or activate operational processes.

## 1. Executive intent

TIMOVO should operate as one platform with consistent standards and locally accountable city operations. The control centre is not merely an admin dashboard: it is the coordination layer connecting customers, drivers, business accounts, support staff, safety reviewers and city managers.

The operating principle is **central standards, local execution, auditable decisions**.

The design must not imply that a person, team, service level, emergency response or verification process exists until TIMOVO has staffed it, trained it, tested it and published its actual availability.

## 2. Operating principles

1. **People before throughput.** Safety, lawful conduct and fair treatment take priority over trip volume.
2. **Equal dignity.** Passenger, driver, courier, business customer and staff members are all protected by the same rules against threats, harassment, violence, discrimination, coercion and abuse.
3. **Least privilege.** Staff receive only the access required for their assigned work.
4. **Separation of duties.** A person should not approve their own sensitive action, alter evidence and close the resulting case, or create and reconcile the same financial adjustment.
5. **Evidence before enforcement.** Preserve relevant records, hear affected parties, document reasoning and provide an appeal route.
6. **Local accountability.** Each enabled city has a named accountable lead and an accurate public support route.
7. **Honest availability.** No fabricated driver availability, dispatch status, ETA, safety response or support coverage.
8. **Privacy by default.** Limit access to precise location, identity documents, contact details, messages and incident evidence.
9. **Resilient operations.** Clear procedures for outages, low connectivity, GPS failure, payment uncertainty and unavailable services.
10. **Incremental launch.** Enable only the services and cities that pass readiness gates.

## 3. Proposed organisation and accountability

### 3.1 Core functions

| Function | Primary accountability | Must not do |
|---|---|---|
| Platform Operations Lead | Operating standards, cross-city performance, incident command designation | Bypass access controls or personally approve every local case |
| City Operations Lead | Local service readiness, driver supply, service-area accuracy, local partner coordination | Change global policy unilaterally |
| Dispatch / Service Coordinator | Monitor unassigned work, investigate dispatch failures, communicate truthful status | Invent ETAs or force unsafe assignments |
| Driver Onboarding & Verification Reviewer | Review submitted documents against defined criteria and record decisions | Guarantee identity or vehicle safety from a document check alone |
| Customer Support Agent | Resolve routine booking, account and service questions | Access sensitive records without case need |
| Safety Case Reviewer | Triage conduct and safety reports, preserve evidence, coordinate escalation | Promise emergency intervention without an active, verified response capability |
| Trust & Appeals Reviewer | Independently review contested moderation and account restrictions | Be the sole reviewer of their own original decision |
| Finance Operations | Reconcile payment events, refunds and approved adjustments | Edit ledger history or approve their own payout |
| Privacy / Security Owner | Access governance, retention, incident response and security review | Treat dashboard access as permission to view all data |
| Quality & Training Lead | Staff training, quality sampling, policy updates and coaching | Set incentives that reward unsafe speed or case closure |

One person may temporarily cover more than one non-conflicting function in a small pilot, but sensitive duties must remain separated. Where separation is impossible, require a second authorised reviewer and record the exception.

### 3.2 Accountability model

- **Platform owner:** approves product policy, risk appetite, city expansion and material changes.
- **Operations lead:** accountable for the operating model and cross-city control.
- **City lead:** accountable for local readiness and day-to-day service quality.
- **Case owner:** responsible for a specific case until accepted handoff or documented closure.
- **Independent reviewer:** reviews specified high-impact or appealed decisions.
- **Technical owner:** accountable for system reliability, access controls, backups and auditability.

Every operational queue must have a named accountable owner, a backup owner and a documented handoff method. A queue without an owner must not be represented as monitored.

## 4. Role-based access model

Access is granted to named staff accounts, never shared team passwords. Use individual authentication, MFA where supported, session expiry, periodic access review and immediate revocation on role change or departure.

| Capability | City lead | Dispatch | Support | Verification | Safety reviewer | Finance | Platform admin |
|---|---:|---:|---:|---:|---:|---:|---:|
| City service status | Manage own city | View | View | View | View | View | Manage all |
| Booking operational summary | Own city | Assigned queue | Case-linked | No default | Case-linked | Payment-linked | Controlled |
| Precise live location | Exceptional, case-based | Active assignment only | No default | No | Safety case only | No | Break-glass only |
| Driver documents | No default | No | No | Assigned review | Only if case requires | No | Restricted |
| Customer messages | No default | Assignment context only | Case-linked | No | Safety case only | No | Break-glass only |
| Incident evidence | No default | No | Case-linked minimum | No | Assigned case | No | Restricted |
| Refund / adjustment | Request only | No | Request only | No | No | Approve within limits | Dual-control override |
| Account restriction | Recommend | No | No | Eligibility hold only | Temporary safety action per policy | No | Authorised policy action |
| Staff permissions | Recommend local access | No | No | No | No | No | Grant/revoke with audit |
| Audit records | Own city read-only | Own actions | Own actions | Own actions | Own cases | Financial actions | Controlled global access |

This matrix is a starting point, not a final technical permission specification. Convert it into explicit capabilities and enforce them server-side. Hiding a button in the interface is not an access control.

### 4.1 Sensitive access rules

- Use case-scoped access to precise trip coordinates, identity documents and private communications.
- Mask phone numbers and personal identifiers by default where feasible.
- Log every access to sensitive evidence, including the staff identity, case reference, reason, timestamp and action.
- Do not allow ordinary staff to export bulk identity documents, messages or precise location histories.
- Break-glass access must require a documented reason, short duration, alerting and retrospective independent review.
- Admin accounts must not be used for ordinary customer or driver activity.
- Staff must never ask customers or drivers to send passwords, one-time codes or payment PINs.

## 5. City operating model

Initial candidate cities in the product plan are Akure, Ado-Ekiti, Osogbo, Ibadan, Lagos and Benin City. A city name in the roadmap does not mean the service is active there.

Each city receives a readiness record containing:

- Named city lead and deputy, with verified contact route.
- Approved service boundaries and pickup/drop-off restrictions.
- Services actually enabled: rides, bike delivery, parcels, logistics, business transport or executive travel.
- Driver and vehicle onboarding capacity.
- Customer support coverage and published operating hours.
- Safety escalation contacts and their confirmed availability.
- Local legal, licensing, insurance, tax and consumer-protection review.
- Payment and refund method validation.
- Network and device reliability assessment.
- Driver/customer communication and training materials.
- Incident, outage and business-continuity procedures.
- Launch approval, review date and pause authority.

### 5.1 City service states

| State | Meaning | Customer-facing behaviour |
|---|---|---|
| Planned | Not yet open for service | Do not accept bookings |
| Readiness review | Operational checks underway | Clearly state not yet available |
| Limited pilot | Restricted service, area, hours or cohort | Show exact restrictions before booking |
| Open | All launch gates passed | Accept only supported services and areas |
| Degraded | Partial outage or constrained capacity | Explain what is unavailable; do not promise normal service |
| Paused | New bookings stopped | Show honest pause message and support route |
| Closed | Service withdrawn | Do not accept new bookings; manage existing obligations |

A city lead may request a pause. A designated operations authority must be able to pause a city or service quickly when safety, legality, reliability or supply conditions require it. Restart requires a recorded review and approval; never silently resume.

### 5.2 Daily city rhythm

**Opening checks**
- Confirm responsible staff coverage and handover.
- Confirm service availability, operating areas and published hours.
- Review unresolved safety cases and overdue support cases.
- Check dispatch, map/GPS, notification and payment-provider health.
- Confirm driver supply is sufficient for the services being offered.
- Verify the customer-facing status matches actual operational capacity.

**During operations**
- Monitor unassigned requests and dispatch exceptions.
- Review abnormal cancellations, repeated driver/customer complaints and possible account abuse.
- Keep a clear queue owner for each unresolved case.
- Communicate delays and service degradation accurately.
- Escalate safety concerns using the approved severity matrix.

**Closing and handover**
- Reconcile open work, not just completed work.
- Record unresolved cases, owner, next action and due review.
- Reconcile payment exceptions through the approved finance workflow.
- Review outages, near misses and repeated failure patterns.
- Confirm overnight coverage or explicitly mark the service unmonitored/closed.

## 6. Incident and complaint lifecycle

Every report must receive a unique case reference, a recorded time, a case category, a severity assessment, an owner and a next action. The initial report is an allegation, not a finding.

### 6.1 Suggested lifecycle

1. **Receive:** accept reports from passengers, drivers, couriers, businesses or staff. Offer accessible reporting routes.
2. **Acknowledge:** show the case reference and explain the actual support hours and expected next update, based on real staffing.
3. **Triage:** identify immediate danger, safeguarding concerns, threats, violence, harassment, discrimination, fraud, property loss or routine service issues.
4. **Protect:** where policy and law permit, apply proportionate temporary protections such as stopping a new assignment between the parties or restricting contact. Do not punish by default.
5. **Preserve:** retain only relevant evidence under a defined legal and privacy retention policy. Record provenance and access.
6. **Investigate:** collect relevant statements and records, give each affected party a fair opportunity to respond where safe and appropriate.
7. **Decide:** apply published policy consistently; document evidence, reasoning, decision-maker and confidence/limitations.
8. **Notify:** communicate the outcome in language that protects other people's private information.
9. **Appeal:** provide a separate reviewer for material restrictions or disputed findings.
10. **Close and learn:** record resolution, follow-up, retention deadline and any systemic corrective action.

### 6.2 Severity framework

| Level | Example | Required handling concept |
|---|---|---|
| P0 — Immediate danger | Credible imminent threat, serious violence, urgent medical emergency | Direct the person to local emergency services immediately; use an internal response only if a trained, staffed and verified capability exists |
| P1 — Serious safety | Threats, stalking, sexual harassment, assault allegation, credible coercion | Prioritised trained human review, protective measures and evidence preservation |
| P2 — Significant service harm | Discrimination, repeated harassment, suspected fraud, unsafe conduct without immediate danger | Assigned reviewer, documented investigation and timely updates |
| P3 — Routine service | Fare dispute, delay, lost item, ordinary cancellation complaint | Standard support queue and clear resolution path |

The levels are proposed categories, not a promise of response times. Publish service targets only after staffing, training, escalation coverage and performance measurement demonstrate that TIMOVO can meet them.

### 6.3 Emergency boundary

TIMOVO is not a substitute for police, ambulance, fire or other public emergency services. The app must never imply that pressing a safety control automatically summons help unless a tested integration and staffed response workflow truly do so. If there is immediate danger, users must be clearly advised to contact the appropriate local emergency service. Do not publish unverified emergency numbers or claim 24/7 coverage.

## 7. Fair treatment and enforcement

Rules apply to all sides of a trip and all service categories.

Prohibited conduct includes:
- Violence, threats, intimidation or coercion.
- Sexual harassment or unwanted sexual conduct.
- Discrimination or hateful abuse.
- Deliberate property damage or theft.
- Repeated abusive communications.
- Unsafe driving or knowingly unsafe vehicle use.
- Fraud, impersonation, account sharing or deliberate manipulation of fares or trip records.

Enforcement should be proportionate and evidence-based. Consider severity, repetition, credibility, context, immediate risk and relevant prior substantiated findings. A report alone must not automatically become a permanent ban.

Possible measures, subject to policy and law:
- Education or warning.
- Required training or document re-check.
- Temporary feature or assignment restriction.
- Temporary account suspension while a serious risk is reviewed.
- Permanent removal for substantiated severe or repeated violations.
- Referral to appropriate authorities where legally required or appropriate.

Provide clear reasons, an appeal route and a human review for high-impact decisions. Protect reporters against retaliation. Apply safeguards against malicious or knowingly false reports without discouraging genuine reporting.

## 8. Dispatch and service quality controls

Dispatch should optimise for suitability and safety, not merely shortest distance or lowest proposed fare.

Before assignment, validate:
- The driver is eligible and currently available for that service.
- The vehicle type, make/model, colour and registration match the approved record.
- Service-specific capacity and equipment requirements are met.
- The driver has accepted the request and the fare/terms are clear.
- The customer sees the assigned vehicle and driver identity details required by policy before pickup.
- The assignment does not conflict with a safety restriction or relevant operational block.

If a driver proposes a fare, present it transparently and allow the customer to accept or decline. Do not silently change the agreed price. Record cancellation reason categories without assuming fault. Repeated cancellations should trigger fair investigation, not automatic penalties.

## 9. Staff conduct, training and quality

Before staff access production tools, require:
- Identity and role verification appropriate to the risk.
- Signed confidentiality and acceptable-use commitments.
- Training on privacy, security, respectful communication and data minimisation.
- Role-specific training for dispatch, verification, finance or safety work.
- Incident reporting and conflict-of-interest training.
- A supervised practice environment using synthetic records.
- A documented competency check and access approval.

Quality assurance should sample case notes, decision consistency, privacy access, customer communication and correct handoffs. Coaching and retraining should precede punitive action for ordinary skill gaps. Deliberate misuse of data, retaliation, discrimination, fraud or evidence tampering requires formal investigation.

Staff performance must not be measured only by number of trips dispatched or cases closed. Balance speed with safety, accuracy, fairness, customer outcomes, driver outcomes, privacy and repeat-contact rates.

## 10. Core operational measures

Use metrics with definitions and denominators. Do not display vanity metrics without context.

| Measure | Definition to agree before launch |
|---|---|
| Dispatch acceptance | Eligible requests accepted by a driver / eligible requests offered |
| Assignment time | Median and 90th percentile from valid request to confirmed assignment |
| Completion rate | Completed valid bookings / confirmed bookings, with exclusions stated |
| Cancellation rate | Cancellations split by initiator and reason, not one blended score |
| Support first response | Time from case receipt to first meaningful human response |
| Case resolution | Time to resolution, split by category and severity |
| Reopen rate | Closed cases reopened within a defined window |
| Safety case handling | Time to triage and protective action, reported by severity |
| Verification quality | Rework, appeal and reversal rates, not just approvals per hour |
| Payment reconciliation | Unmatched provider events and unresolved balance exceptions |
| Driver experience | Payout accuracy, support outcomes, cancellation fairness and satisfaction |
| Customer experience | Booking clarity, issue resolution, repeat usage and satisfaction |
| City reliability | Availability and error rates by service, city and time window |

Metrics must be segmented responsibly and protected from small-group re-identification. Do not use raw trip count or driver acceptance rate as a sole basis for deactivation.

## 11. Platform and audit requirements

The operational model depends on technical controls that must be independently verified before launch:

- Server-side role and permission enforcement on every sensitive operation.
- Append-only or tamper-evident audit events for staff actions and sensitive data access.
- Case assignment, reassignment and handoff history.
- Immutable references to evidence, with access logs and retention deadlines.
- Idempotent handling of payment and webhook events.
- A reconciled financial ledger and dual approval for sensitive adjustments.
- Alerting for failed dispatch, notification, payment and background jobs.
- Tested backup restoration and documented recovery objectives.
- Secure secrets management, MFA and session revocation.
- Data retention, deletion, legal hold and data-subject request workflows.
- Staff access review and offboarding automation.
- Monitoring dashboards that distinguish actual telemetry from demo or delayed data.

A UI mockup is not proof that these controls exist. The current project must be audited against each requirement before production use.

## 12. Launch gates for each city and service

Do not open a city or service until all applicable gates are evidenced and signed off:

1. **Legal:** local transport, delivery, employment/contracting, insurance, privacy, tax and consumer obligations reviewed.
2. **People:** named accountable lead, trained staff, actual coverage hours and backup arrangements.
3. **Supply:** sufficient eligible drivers and suitable vehicles for the exact service and operating area.
4. **Trust:** verified onboarding criteria, complaint policy, safety triage and appeals route.
5. **Product:** booking, dispatch, cancellation, communication and status states tested end-to-end.
6. **Payments:** provider events, refunds, reconciliation and payout controls tested; no ambiguous payment states.
7. **Security:** role access, audit logs, incident response, backup restore and vulnerability checks passed.
8. **Support:** published support routes and hours match real staffing.
9. **Resilience:** network degradation, GPS failure, provider outage and emergency pause rehearsed.
10. **Approval:** city lead, operations owner and relevant risk owners sign the launch record.

Start with a deliberately limited pilot. Expand geography, service types and operating hours only after measurable reliability and safety reviews.

## 13. Rollout sequence

### Phase A — Define and validate
- Approve role definitions and responsibility assignments.
- Confirm actual support and safety coverage.
- Complete city-specific legal and insurance review.
- Define case categories, severity and retention rules.
- Audit current database, storage, RLS and admin privileges.

### Phase B — Build safely
- Translate the permission matrix into backend-enforced capabilities.
- Add case ownership, handoff and audit history where missing.
- Add city/service state controls with explicit pause authority.
- Add staff training and test accounts.
- Build reports from validated, privacy-safe source data.

### Phase C — Rehearse
- Run synthetic incident and complaint scenarios.
- Test staff offboarding and permission revocation.
- Simulate provider outage, failed notifications and lost connectivity.
- Test emergency messaging and confirm it does not overstate TIMOVO's response.
- Restore backups in an isolated environment and record results.

### Phase D — Controlled pilot
- Open only a signed-off city, service, area and time window.
- Monitor daily operational and safety measures.
- Hold a documented weekly review with driver and customer feedback.
- Pause promptly when a critical control fails.

### Phase E — Expand deliberately
- Publish evidence from the pilot.
- Fix root causes before adding volume.
- Repeat the readiness assessment for every new city and service.

## 14. Product-owner decisions still required

These decisions must be explicitly approved rather than silently assumed:

1. Which staff roles are initially hired or assigned, and who is accountable for each?
2. What are the real support hours and escalation coverage for the first pilot city?
3. Which city and which single service will launch first?
4. What local emergency guidance has been verified by qualified local sources?
5. Which staff actions require dual approval, and what are the financial limits?
6. What retention periods apply to trip location, messages, identity documents and incident evidence?
7. Who independently hears appeals and reviews safety decisions?
8. Which service pause conditions require immediate shutdown?

## 15. Non-negotiable implementation guardrails

- Preserve existing accounts, profiles, bookings, messages, verification and database contracts.
- No wholesale rewrite or destructive migration.
- No production permissions or schema changes until backups and restore are verified, a migration plan is reviewed, and the user explicitly authorises the change.
- No live deployment, public launch, payment activation or customer-data mutation from this blueprint.
- Use synthetic data in prototypes and training.
- Never represent a mock dashboard value as a live operational fact.
- Treat the operations control centre prototype as a design reference only.

---

**Recommended next artifact:** a city-by-city pilot readiness scorecard, beginning with one candidate city and one service. The scorecard should expose missing evidence and block launch until accountable owners sign off.
