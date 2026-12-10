# TIMOVO City-by-City Pilot Readiness Scorecard — Akure

**Status:** Working assessment template — NOT approved for launch  
**Date:** 8 December 2026  
**Repository:** `XpensiveMide/Timovo`  
**Working branch:** `feature/timovo-live-trip-map`  
**Candidate pilot city:** Akure, Ondo State, Nigeria  
**Initial service proposal:** One narrowly scoped ride service, subject to owner approval and local readiness evidence  
**Assessment rule:** Unknown means **Not assessed**, never Pass. No score in this document represents a completed check.

---

## 1. Decision at a glance

| Gate | Current status | Evidence required | Accountable sign-off |
|---|---|---|---|
| Legal and regulatory | NOT ASSESSED | Written local legal review covering transport, operating model, insurance, consumer protection, tax and privacy | Platform owner + qualified local adviser |
| City operations and staffing | NOT ASSESSED | Named city lead/deputy, actual support hours, staffing roster and handover | Operations lead |
| Driver and vehicle supply | NOT ASSESSED | Verified eligible driver cohort and approved vehicles for the exact service area | City lead + onboarding lead |
| Safety and incident response | NOT ASSESSED | Tested reporting, triage, escalation, evidence and appeal procedures; real coverage clearly stated | Safety owner |
| Product and dispatch | NOT ASSESSED | End-to-end test evidence for booking, fare agreement, driver assignment, vehicle display, trip completion and cancellation | Product/engineering owner |
| Payments and reconciliation | NOT ASSESSED | Successful test transactions, verified provider events, refund workflow, ledger reconciliation and payout controls | Finance owner |
| Security and privacy | NOT ASSESSED | Server-side permission audit, data minimisation, retention rules, backup restore and incident response | Security/privacy owner |
| Customer and driver support | NOT ASSESSED | Published support routes/hours matching trained and staffed coverage; test cases and handoff | Support lead |
| Resilience and pause controls | NOT ASSESSED | Rehearsed network, GPS, notification, payment and dispatch failure scenarios; tested pause/restart authority | Operations + engineering |
| Pilot approval | BLOCKED | All critical gates passed, open risks accepted by authorised owners, signed launch record | Platform owner |

**Current launch decision: NO-GO / NOT READY.** This is a conservative default because the checks have not been evidenced in this scorecard. It is not a claim that the city or platform cannot become ready.

## 2. How to score the assessment

Each control receives one status:

- **NOT ASSESSED:** No reliable evidence has been reviewed.
- **IN PROGRESS:** Work is assigned, but evidence is incomplete.
- **PASS:** Evidence is current, reviewed and linked; accountable owner has signed.
- **FAIL / BLOCKER:** A required control is absent, failed or unsafe.
- **NOT APPLICABLE:** Only with a written reason and approval from the relevant control owner.

A checklist tick, verbal assurance, screenshot without provenance or mockup is not sufficient evidence for a critical control.

### Readiness calculation

Do not average away a critical failure. A city is **GO** only when:
1. Every critical gate is PASS.
2. No unresolved critical safety, legal, security, payment or operational blocker remains.
3. All conditional risks have a named owner, mitigation and due date approved by the proper authority.
4. The pilot scope, operating hours, support coverage and public availability statement match actual capacity.
5. The platform owner signs the launch decision after reviewing the evidence pack.

A high percentage cannot override a failed critical gate.

## 3. Akure pilot scope — proposed, not approved

The first pilot should be deliberately small. The following are planning fields, not confirmed operational decisions.

| Scope field | Proposed value / current state | Approval needed |
|---|---|---|
| City | Akure, Ondo State | Confirm city boundaries and operating area |
| Service | One standard ride service only | Product owner and operations |
| Service area | To be mapped and reviewed; do not assume all of Akure | City lead + legal/safety review |
| Pilot hours | Not set | Confirm real staffing and driver availability |
| Driver cohort | Small, individually onboarded and monitored | Onboarding + city lead |
| Customer cohort | Controlled pilot group before broad public access | Platform owner |
| Fare approach | Driver proposes; passenger explicitly accepts or declines | Confirm current implementation and user terms |
| Vehicle disclosure | Customer sees assigned vehicle details before pickup | Verify end-to-end |
| Additional services | Bike delivery, parcels, logistics, executive and business transport remain disabled unless separately assessed | Product + operations |
| Public launch date | Not set | Only after signed GO decision |

**Important:** Akure is selected here as the proposed first assessment city based on the product roadmap. This document does not verify current local demand, driver supply, regulations, partner coverage or the user's current location.

## 4. Detailed readiness checklist

For every row, record: status, evidence URL or controlled document reference, reviewer, review date, expiry/recheck date, blocker, mitigation and accountable owner.

### A. Legal, regulatory and insurance

- [ ] Confirm the legal entity responsible for operating TIMOVO and the contracting model for drivers.
- [ ] Obtain qualified local advice on applicable transport, ride-hailing, dispatch, delivery and local authority requirements for the proposed service.
- [ ] Confirm required permits, registrations, licences and any city/state approvals.
- [ ] Confirm vehicle roadworthiness and driver eligibility requirements.
- [ ] Confirm appropriate motor, passenger, third-party and platform-related insurance coverage; verify exclusions and policy validity.
- [ ] Review worker/contractor classification, employment obligations and occupational safety requirements.
- [ ] Review consumer protection, fare disclosure, cancellation, complaints and refund obligations.
- [ ] Review applicable tax, invoicing, recordkeeping and reporting duties.
- [ ] Review privacy, data protection, location processing, cross-border processing and data-subject rights.
- [ ] Approve user terms, driver terms, privacy notice, safety policy and community standards.
- [ ] Record written legal review and the person authorised to accept residual risk.

**Gate:** No ride is offered until the applicable legal and insurance requirements are confirmed in writing by qualified local reviewers.

### B. City leadership and operational staffing

- [ ] Name the Akure City Operations Lead and deputy.
- [ ] Confirm identity, role, contact method and escalation route for each person.
- [ ] Define actual staffed operating hours, days and holidays.
- [ ] Define who owns dispatch exceptions, support cases, driver onboarding and city pauses.
- [ ] Confirm handover procedure between shifts and after-hours status.
- [ ] Train staff on respectful communication, privacy, security, complaints and incident handling.
- [ ] Confirm staff have individual accounts, appropriate access and MFA where supported.
- [ ] Test immediate access revocation for a departing or reassigned staff member.
- [ ] Confirm staff capacity is sufficient for the chosen pilot cohort and operating window.
- [ ] Publish only the support hours and response expectations that can genuinely be met.

### C. Driver and vehicle readiness

- [ ] Define objective driver eligibility and onboarding criteria.
- [ ] Verify driver identity using a lawful, proportionate process.
- [ ] Verify driving credentials and validity through appropriate checks.
- [ ] Verify vehicle ownership/authorisation, registration and required roadworthiness evidence.
- [ ] Confirm insurance and other legally required documents are valid for the service.
- [ ] Inspect vehicle condition using a documented checklist appropriate to the service.
- [ ] Record make, model, colour, registration and vehicle type accurately.
- [ ] Capture a current vehicle image if the product and privacy policy support it.
- [ ] Ensure the assigned vehicle shown to the customer matches the approved vehicle record.
- [ ] Confirm drivers understand fare proposals, acceptance, cancellation and payout terms.
- [ ] Train drivers on passenger respect, non-discrimination, safe driving and incident reporting.
- [ ] Establish document expiry alerts and a process to suspend eligibility when required documents expire.
- [ ] Test driver account recovery and support routes.
- [ ] Confirm enough eligible drivers are available for the limited area and hours without relying on speculative supply.

### D. Customer readiness and fairness

- [ ] Explain how fare proposals work before a customer confirms a booking.
- [ ] Show total price or clearly explain any variable components before acceptance.
- [ ] Show assigned driver and exact approved vehicle details before pickup.
- [ ] Provide a clear cancellation flow and disclose any applicable fee before confirmation.
- [ ] Provide accessible complaint routes for both passengers and drivers.
- [ ] Ensure customers can report harassment, threats, discrimination, unsafe conduct or property issues.
- [ ] Explain what TIMOVO can and cannot do in an emergency.
- [ ] Provide a way to contact support without exposing another person's private details.
- [ ] Test the complete booking journey on supported mobile devices and slow connections.
- [ ] Check readable text, language clarity, contrast and touch-target size.

### E. Safety, incidents and appeals

- [ ] Appoint a trained safety case owner and independent appeal reviewer.
- [ ] Define incident categories and severity levels.
- [ ] Confirm whether any real-time safety response is staffed; if not, state this clearly.
- [ ] Verify local emergency guidance with qualified sources before displaying it in-app.
- [ ] Ensure urgent danger messaging directs users to appropriate local emergency services; do not imply TIMOVO automatically dispatches responders.
- [ ] Test report intake, case reference creation, acknowledgement, triage, assignment and handoff.
- [ ] Define temporary protective actions and who may authorise them.
- [ ] Define evidence preservation, access logging and retention/deletion rules.
- [ ] Ensure allegations are not automatically treated as proven misconduct.
- [ ] Provide a fair opportunity to respond where safe and appropriate.
- [ ] Provide independent review for material restrictions and contested decisions.
- [ ] Test anti-retaliation protections and reporting confidentiality.
- [ ] Rehearse scenarios involving threats, violence allegations, harassment, discrimination, road collisions, lost property and false reports.

**Hard blocker:** Do not launch if users are led to believe there is a 24/7 emergency desk, live rescue team or guaranteed human response when no such verified capability exists.

### F. Product, dispatch and trip lifecycle

- [ ] Test account creation, sign-in, recovery and role separation.
- [ ] Test pickup and destination selection within the approved service area.
- [ ] Test driver fare proposal, passenger acceptance and decline.
- [ ] Test request expiry, no-driver-found and retry behaviour.
- [ ] Test assignment only to an eligible, available driver and suitable vehicle.
- [ ] Test customer display of assigned driver and exact vehicle before pickup.
- [ ] Test driver arrival, pickup confirmation, trip start, completion and cancellation.
- [ ] Test trip status consistency across passenger, driver and operations views.
- [ ] Test duplicate taps, repeated requests and retry-safe operations.
- [ ] Test GPS delay, inaccurate location, permission denial and loss of connectivity.
- [ ] Test notifications and in-app status when push delivery fails.
- [ ] Test customer and driver contact/privacy protections.
- [ ] Test blocked, suspended or ineligible accounts cannot bypass restrictions.
- [ ] Confirm all dashboard metrics clearly distinguish live data, delayed data and demo data.

### G. Payments, refunds and driver payouts

- [ ] Confirm which payment methods are enabled for the pilot.
- [ ] Verify provider onboarding, merchant account ownership and production readiness.
- [ ] Test payment success, failure, timeout, duplicate callback and delayed webhook.
- [ ] Verify webhook signatures and idempotent event handling.
- [ ] Confirm a payment cannot be marked successful solely from a client-side redirect.
- [ ] Reconcile provider transactions against an internal transaction ledger.
- [ ] Test partial and full refunds, failed refunds and customer communication.
- [ ] Define driver earnings calculation, fees, payout timing and dispute process.
- [ ] Test payout approval, reconciliation and failed payout handling.
- [ ] Require dual control for sensitive manual financial adjustments.
- [ ] Confirm receipts, statements and tax records are accurate.
- [ ] Confirm support agents cannot alter ledger entries or approve their own adjustments.

**Hard blocker:** No live payment collection or driver payout until the complete payment and reconciliation flow is tested and explicitly authorised.

### H. Security, privacy and data governance

- [ ] Audit server-side role enforcement and Row Level Security for every relevant table and storage bucket.
- [ ] Review privileged functions, grants, security-definer execution and admin access.
- [ ] Confirm precise location is only accessible to the people and systems that need it for a defined purpose.
- [ ] Review external map, analytics, messaging and payment data sharing.
- [ ] Define retention periods for trip locations, messages, identity documents, support records and incident evidence.
- [ ] Define deletion, legal hold and data-subject request procedures.
- [ ] Confirm staff access and sensitive record access are auditable.
- [ ] Verify backups cover database and storage objects.
- [ ] Restore a backup in an isolated environment and record the result.
- [ ] Define recovery objectives and owner for service restoration.
- [ ] Test security incident reporting, containment, notification assessment and recovery.
- [ ] Check secrets are not embedded in client-side code or public repositories.
- [ ] Confirm account/session revocation and offboarding work.
- [ ] Review third-party processors and contractual safeguards.

**Hard blocker:** A backup is not proven until a restore has been completed and checked. A dashboard screenshot is not evidence of RLS or backend permission enforcement.

### I. Support and customer operations

- [ ] Define staffed channels: in-app, email, phone or other channels actually supported.
- [ ] Publish correct hours, expected response windows and out-of-hours guidance.
- [ ] Define ticket categories, ownership, severity and escalation.
- [ ] Test a customer booking complaint from intake to closure.
- [ ] Test a driver payment complaint from intake to finance handoff.
- [ ] Test a lost-property case with privacy safeguards.
- [ ] Test a customer/driver conduct complaint and appeal.
- [ ] Ensure staff can see only case-relevant information.
- [ ] Define complaint closure criteria and reopen process.
- [ ] Collect feedback from both drivers and passengers in the pilot.

### J. City resilience and service pause

- [ ] Define city and service pause authority.
- [ ] Test disabling new bookings without corrupting existing trips.
- [ ] Define how active trips are handled during a pause.
- [ ] Test map/GPS outage and fallback communication.
- [ ] Test notification provider outage.
- [ ] Test payment provider outage and ambiguous payment state.
- [ ] Test driver supply shortage and dispatch backlog.
- [ ] Test platform outage, degraded mode and customer messaging.
- [ ] Define restart checklist and independent approval.
- [ ] Rehearse a city handover and staff unavailability scenario.

## 5. Pilot acceptance tests

The pilot must pass these scenario tests in a non-production environment before any live cohort is invited.

| Test | Expected outcome | Evidence |
|---|---|---|
| Passenger requests ride | Valid request appears with correct pickup, destination and terms | Test run ID + logs |
| Driver proposes fare | Passenger sees exact proposal and can accept or decline | Screen recording + event log |
| No eligible driver | Honest unavailable state; no invented driver or ETA | Test run ID |
| Driver assigned | Correct driver and approved vehicle are shown to passenger | Database fixture + UI test |
| Vehicle mismatch | Assignment is blocked or safely corrected before pickup | Negative test |
| Passenger cancels | Correct policy and any fee are shown; reason recorded | Test run ID |
| Driver cancels | Customer informed; fair reason capture; reassignment policy applied | Test run ID |
| GPS lost | App communicates uncertainty; no false live-location claim | Test run ID |
| Notification delayed | Booking state remains correct; fallback route is available | Provider logs |
| Payment callback duplicated | One financial effect only | Ledger reconciliation |
| Safety report filed | Case created, assigned and handled according to actual coverage | Synthetic case ID |
| Staff role overreaches | Backend denies unauthorised access and records attempt where supported | Security test |
| Staff account revoked | Access ends within defined session/revocation policy | Test record |
| Backup restore | Database and required storage objects restored and validated | Restore report |
| City paused | New requests blocked, active trips handled safely, accurate customer message | Rehearsal report |

## 6. Risk register — initial items to validate

These are risks to investigate, not confirmed incidents.

| Risk | Potential impact | Minimum mitigation | Owner |
|---|---|---|---|
| Insufficient eligible driver supply | Long waits, cancellations, unsafe pressure to accept | Limit area/hours/cohort; pause when supply is inadequate | City lead |
| Unverified legal/insurance position | Enforcement, liability, user harm | Qualified local review and documented sign-off | Platform owner |
| No staffed safety response | False reassurance during urgent danger | Honest emergency messaging; do not imply internal rescue capability | Safety owner |
| Vehicle record mismatch | Passenger trust and safety failure | Match approved vehicle to assignment; block mismatch | Onboarding + engineering |
| Payment state ambiguity | Double charge, missing payment or payout disputes | Idempotency, ledger, reconciliation and tested support path | Finance |
| Overbroad staff permissions | Privacy breach or unauthorised account action | Least privilege, case scoping, audit and periodic review | Security owner |
| Weak connectivity or GPS | Incorrect pickup, route or trip state | Degraded-state UX and rehearsed fallback | Engineering |
| Inadequate support coverage | Unresolved complaints and safety reports | Restrict hours/cohort to real coverage; visible support status | Support lead |
| Backup restore failure | Prolonged data loss or outage | Isolated restore testing and documented recovery | Technical owner |
| Premature expansion | Quality and safety controls fail under load | City-by-city gates; no automatic expansion | Operations lead |

## 7. Evidence register

Use this table during the actual assessment. Do not paste identity documents, private customer data, credentials or precise trip coordinates into this public repository document. Store sensitive evidence in an appropriately access-controlled system and reference it by internal evidence ID.

| Evidence ID | Control / gate | Secure evidence reference | Reviewer | Date reviewed | Recheck / expiry | Status |
|---|---|---|---|---|---|---|
| AK-LEGAL-001 | Legal and regulatory review | Not supplied | Unassigned | — | — | NOT ASSESSED |
| AK-OPS-001 | City lead and staffing roster | Not supplied | Unassigned | — | — | NOT ASSESSED |
| AK-DRIVER-001 | Eligible driver and vehicle cohort | Not supplied | Unassigned | — | — | NOT ASSESSED |
| AK-SAFETY-001 | Safety response and case rehearsal | Not supplied | Unassigned | — | — | NOT ASSESSED |
| AK-PRODUCT-001 | End-to-end booking and dispatch tests | Not supplied | Unassigned | — | — | NOT ASSESSED |
| AK-PAY-001 | Payment and payout reconciliation | Not supplied | Unassigned | — | — | NOT ASSESSED |
| AK-SEC-001 | Access, privacy and backup restore audit | Not supplied | Unassigned | — | — | NOT ASSESSED |
| AK-SUPPORT-001 | Support coverage and case handling | Not supplied | Unassigned | — | — | NOT ASSESSED |
| AK-BCP-001 | Outage and pause/restart rehearsal | Not supplied | Unassigned | — | — | NOT ASSESSED |

## 8. Pilot review cadence

**Before pilot:** Complete the entire checklist, collect evidence, resolve blockers and obtain signed approval.

**During limited pilot:** Review operational health and open safety/support cases every operating day. Review metrics, driver and customer feedback, incidents, privacy access and payment reconciliation at least weekly. Reduce scope or pause when control performance falls below approved thresholds.

**After pilot:** Conduct a documented review of service quality, cancellations, fare fairness, safety reports, support outcomes, driver experience, payment exceptions, privacy/security events and system reliability. Decide whether to continue, modify, pause or expand.

Do not set numeric service-level promises until a baseline has been measured and staffing can reliably support the target.

## 9. Launch decision record

Complete only after the evidence has been reviewed.

- **City:** Akure
- **Service:** ____________________
- **Approved service area:** ____________________
- **Approved operating hours:** ____________________
- **Pilot cohort / limits:** ____________________
- **Support hours and channel:** ____________________
- **Safety escalation coverage:** ____________________
- **Critical blockers remaining:** ____________________
- **Accepted residual risks and owners:** ____________________
- **Evidence pack location:** ____________________
- **City Operations Lead:** ____________________
- **Operations Lead:** ____________________
- **Legal reviewer:** ____________________
- **Safety reviewer:** ____________________
- **Security/privacy reviewer:** ____________________
- **Finance reviewer:** ____________________
- **Platform owner decision:** GO / NO-GO
- **Decision date and next review:** ____________________

A GO decision applies only to the exact city, service, geography, operating hours and pilot cohort recorded above. Any material change requires reassessment.

---

## 10. Product and implementation guardrails

- Preserve existing TIMOVO accounts, profiles, bookings, messages, verification and database contracts.
- This scorecard is an assessment artifact; it does not certify that any gate has passed.
- Do not modify production code, database schema, permissions, user records, payments or infrastructure as part of completing this document.
- Do not deploy or publicly launch from this scorecard.
- Use synthetic test accounts and data for acceptance testing.
- Do not enable other cities or services simply because Akure passes.
- Reassess the full set of applicable gates for Ado-Ekiti, Osogbo, Ibadan, Lagos and Benin City independently.

**Next recommended artifact:** a controlled pilot test plan that turns each acceptance test above into repeatable test cases, expected results, evidence capture and pass/fail sign-off.
