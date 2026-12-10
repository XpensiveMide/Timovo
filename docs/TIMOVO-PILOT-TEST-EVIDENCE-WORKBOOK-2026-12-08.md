# TIMOVO Pilot Test Evidence Workbook

**Purpose:** Live working register for executing the controlled pilot test plan and recording reviewable evidence.  
**Status:** Blank execution workbook — no test has been run or passed by creating this file.  
**Date created:** 8 December 2026  
**Repository:** `XpensiveMide/Timovo`  
**Branch:** `feature/timovo-live-trip-map`  
**Companion plan:** `docs/TIMOVO-CONTROLLED-PILOT-TEST-PLAN-2026-12-08.md`  
**Candidate city/service:** Akure / one standard ride service (proposed only; requires separate approval).

---

## 1. Workbook rules

- The default status for every test is **NOT RUN**.
- Use only: **NOT RUN, PASS, FAIL, BLOCKED, NOT APPLICABLE (approved)**.
- PASS requires execution plus evidence reviewed by someone other than the tester.
- A screenshot alone does not prove backend security, RLS, payment integrity, audit logging or backup restoration.
- Critical or High failures block the affected gate until fixed and retested. Critical risks cannot be waived for the first pilot.
- BLOCKED and NOT RUN mean the control is unproven, not passed.
- NOT APPLICABLE requires written approval from the accountable control owner and a reason.
- Record only synthetic test data. Keep sensitive evidence in an access-controlled repository; enter only evidence IDs here.
- Stop immediately if a test reaches production, real users, live payment rails or unauthorised data. Follow the stop conditions in the companion plan.
- This workbook is an execution record, not permission to deploy, launch, alter production data or activate payments.

## 2. Pilot scope control

| Field | Approved value | Evidence / approval reference |
|---|---|---|
| City and boundary | Not approved | — |
| Enabled service | Not approved | — |
| Pilot operating hours | Not approved | — |
| Driver cohort | Not approved | — |
| Passenger cohort | Not approved | — |
| Test environment identifier | Not recorded | — |
| App build / commit | Not recorded | — |
| Backend project / migration version | Not recorded | — |
| Test window | Not scheduled | — |
| Evidence repository and access owner | Not assigned | — |
| Test lead | Not assigned | — |
| Independent reviewer | Not assigned | — |

**Scope change log**

| Change ID | Date | Requested change | Risk / impact review | Approver | Decision |
|---|---|---|---|---|---|
| CHG-001 | — | No change recorded | — | — | NOT REQUESTED |

## 3. Master test register

The IDs, names and initial severities below are derived from the controlled pilot test plan. Record actual results only after execution. Use the full steps and expected outcomes in that plan.

| Test ID | Test case | Severity | Status | Run ID | Evidence ID(s) | Defect ID | Tester | Reviewer | Date |
|---|---|---|---|---|---|---|---|---|---|
| A-001 | Confirm test/production separation | Critical | NOT RUN | — | — | — | — | — | — |
| A-002 | Synthetic account creation and role assignment | High | NOT RUN | — | — | — | — | — | — |
| A-003 | Session revocation and offboarding | High | NOT RUN | — | — | — | — | — | — |
| B-001 | Valid passenger request | High | NOT RUN | — | — | — | — | — | — |
| B-002 | Invalid or out-of-area request | High | NOT RUN | — | — | — | — | — | — |
| B-003 | Driver fare proposal | Critical | NOT RUN | — | — | — | — | — | — |
| B-004 | Fare declined or expired | High | NOT RUN | — | — | — | — | — | — |
| B-005 | No eligible driver available | High | NOT RUN | — | — | — | — | — | — |
| B-006 | Assignment eligibility | Critical | NOT RUN | — | — | — | — | — | — |
| B-007 | Vehicle-to-assignment match | Critical | NOT RUN | — | — | — | — | — | — |
| B-008 | Duplicate taps and retries | High | NOT RUN | — | — | — | — | — | — |
| C-001 | Driver arrival and pickup | High | NOT RUN | — | — | — | — | — | — |
| C-002 | Start and complete trip | Critical | NOT RUN | — | — | — | — | — | — |
| C-003 | Passenger cancellation | High | NOT RUN | — | — | — | — | — | — |
| C-004 | Driver cancellation and reassignment | High | NOT RUN | — | — | — | — | — | — |
| C-005 | Concurrent state changes | Critical | NOT RUN | — | — | — | — | — | — |
| D-001 | Verification approval and rejection | High | NOT RUN | — | — | — | — | — | — |
| D-002 | Expired or revoked documents | Critical | NOT RUN | — | — | — | — | — | — |
| D-003 | Vehicle update after assignment | Critical | NOT RUN | — | — | — | — | — | — |
| E-001 | Notification delivery and failure | High | NOT RUN | — | — | — | — | — | — |
| E-002 | GPS permission denied | High | NOT RUN | — | — | — | — | — | — |
| E-003 | GPS stale or inaccurate | High | NOT RUN | — | — | — | — | — | — |
| E-004 | Network interruption | Critical | NOT RUN | — | — | — | — | — | — |
| E-005 | Map provider unavailable | Medium/High | NOT RUN | — | — | — | — | — | — |
| F-001 | Passenger complaint intake | High | NOT RUN | — | — | — | — | — | — |
| F-002 | Driver complaint intake | High | NOT RUN | — | — | — | — | — | — |
| F-003 | Urgent safety wording | Critical | NOT RUN | — | — | — | — | — | — |
| F-004 | Case privacy and evidence access | Critical | NOT RUN | — | — | — | — | — | — |
| F-005 | Fair review and appeal | High | NOT RUN | — | — | — | — | — | — |
| F-006 | Support coverage honesty | Critical | NOT RUN | — | — | — | — | — | — |
| G-001 | Passenger data isolation | Critical | NOT RUN | — | — | — | — | — | — |
| G-002 | Driver data isolation | Critical | NOT RUN | — | — | — | — | — | — |
| G-003 | Staff least privilege | Critical | NOT RUN | — | — | — | — | — | — |
| G-004 | Storage access control | Critical | NOT RUN | — | — | — | — | — | — |
| G-005 | Privileged functions and grants review | Critical | NOT RUN | — | — | — | — | — | — |
| G-006 | Sensitive access audit | High | NOT RUN | — | — | — | — | — | — |
| G-007 | Data minimisation and retention | High | NOT RUN | — | — | — | — | — | — |
| G-008 | Secret and client bundle inspection | Critical | NOT RUN | — | — | — | — | — | — |
| H-001 | Sandbox payment success/failure | Critical | NOT RUN | — | — | — | — | — | — |
| H-002 | Webhook signature validation | Critical | NOT RUN | — | — | — | — | — | — |
| H-003 | Duplicate and out-of-order webhook events | Critical | NOT RUN | — | — | — | — | — | — |
| H-004 | Ledger and provider reconciliation | Critical | NOT RUN | — | — | — | — | — | — |
| H-005 | Refund workflow | High | NOT RUN | — | — | — | — | — | — |
| H-006 | Driver payout controls | Critical | NOT RUN | — | — | — | — | — | — |
| I-001 | Database backup restore | Critical | NOT RUN | — | — | — | — | — | — |
| I-002 | Storage object restore | Critical | NOT RUN | — | — | — | — | — | — |
| I-003 | Recovery objectives | High | NOT RUN | — | — | — | — | — | — |
| I-004 | City/service pause | Critical | NOT RUN | — | — | — | — | — | — |
| I-005 | Restart after pause | High | NOT RUN | — | — | — | — | — | — |
| I-006 | Provider/platform outage rehearsal | High | NOT RUN | — | — | — | — | — | — |
| J-001 | Supported iOS device coverage | High | NOT RUN | — | — | — | — | — | — |
| J-002 | Supported Android device coverage | High | NOT RUN | — | — | — | — | — | — |
| J-003 | Accessibility basics | Medium/High | NOT RUN | — | — | — | — | — | — |
| J-004 | Low-data and slow-network mode | Medium/High | NOT RUN | — | — | — | — | — | — |

**Register note:** 54 individual test cases were extracted from the companion plan. If a test is split into multiple runs, preserve the same test ID and create a unique run ID for each execution. Never overwrite a failed result; append a retest record.

## 4. Detailed test run sheet

Copy this section once per execution. Attach additional steps/evidence references where necessary.

### Test execution record — blank template

| Field | Entry |
|---|---|
| Test ID / title | |
| Run ID | |
| Readiness gate | |
| Environment name / identifier | |
| App commit / build | |
| Backend migration / config version | |
| Device / OS / browser | |
| Synthetic fixture IDs | |
| Preconditions verified by | |
| Tester | |
| Independent reviewer | |
| Execution date / timezone | |
| Status | NOT RUN |
| Severity | |
| Related defect ID | |
| Evidence IDs | |

**Execution steps and actual observations**

| Step # | Action performed | Expected result | Actual result | Pass / fail | Evidence ID |
|---|---|---|---|---|---|
| 1 | | | | | |
| 2 | | | | | |
| 3 | | | | | |
| 4 | | | | | |
| 5 | | | | | |

**Review and disposition**

- Why this status was selected:
- Deviations / limitations:
- Defect or incident created:
- Immediate containment required:
- Retest required:
- Tester attestation:
- Reviewer decision and notes:
- Reviewer date:
- Final status:

## 5. Evidence register

Use one row per evidence artifact. Store raw evidence in an approved, access-controlled location. Never store passwords, API keys, full identity documents, payment credentials, private messages or precise location trails in this workbook or public GitHub.

| Evidence ID | Related test/run | Artifact type | Secure reference (not public URL unless approved) | Redaction checked | Captured by | Reviewed by | Captured date | Retention / expiry | Integrity hash | Review status |
|---|---|---|---|---|---|---|---|---|---|---|
| EV-001 | — | — | — | — | — | — | — | — | — | NOT REVIEWED |

Evidence acceptance checklist:
- [ ] Evidence belongs to the recorded test environment and build.
- [ ] Evidence timestamp and capture method are recorded.
- [ ] Sensitive data and secrets are redacted.
- [ ] Evidence is stored with least-privilege access.
- [ ] Evidence demonstrates the control being claimed, not merely a related screen.
- [ ] Reviewer has independently opened and checked the evidence.
- [ ] Retention and deletion requirements are recorded.

## 6. Defect and corrective-action tracker

Create a defect for every FAIL and for any material issue discovered during testing. Do not erase original failed runs after a fix.

| Defect ID | Test ID / run ID | Severity | Description / expected vs actual | Impact | Owner | Containment / mitigation | Fix reference / commit | Retest run | Retest result | Reviewer | Status / due date |
|---|---|---|---|---|---|---|---|---|---|---|---|
| DEF-001 | — | — | No defect recorded | — | — | — | — | — | — | — | NOT OPENED |

**Defect closure checklist**
- [ ] Root cause documented.
- [ ] Corrective change independently reviewed.
- [ ] Original failed scenario retested.
- [ ] Relevant regression tests passed.
- [ ] Evidence attached and reviewed.
- [ ] Risk owner approved closure.
- [ ] No unresolved Critical/High impact remains for the gate.

## 7. Incident and stop-work log

Use this for any unexpected production contact, real-user impact, data exposure, live payment, security event or safety concern. Follow the incident response process; this log is not a substitute for it.

| Incident ID | Date/time | Related test | Trigger / observation | Stop action taken | Systems/data affected | Incident owner | Containment reference | Restart approval |
|---|---|---|---|---|---|---|---|---|
| INC-001 | — | — | No incident recorded | — | — | — | — | — |

## 8. Readiness gate summary

A gate is not PASS until its required tests and non-software evidence are reviewed. Do not average away a Critical failure.

| Gate | Related test suites / tests | Required non-test evidence | Gate status | Blockers | Accountable approver | Approval reference |
|---|---|---|---|---|---|---|
| Legal and regulatory | Legal review; scope controls | Written qualified local review, permits and insurance | NOT ASSESSED | Not supplied | Platform owner + local adviser | — |
| City operations and staffing | A-series, F-006, I-004/I-005 | Named roster, hours, training, handover | NOT ASSESSED | Not supplied | Operations lead | — |
| Driver and vehicle supply | D-series, B-006/B-007 | Verified eligible cohort and vehicle evidence | NOT ASSESSED | Not supplied | City lead + onboarding lead | — |
| Safety and incident response | F-series | Actual staffed coverage, policies, rehearsals | NOT ASSESSED | Not supplied | Safety owner | — |
| Product and dispatch | B/C/E/J series | End-to-end test evidence and supported device matrix | NOT ASSESSED | Not supplied | Product/engineering owner | — |
| Payments and reconciliation | H-series, sandbox only | Provider sandbox, ledger and reconciliation evidence | NOT ASSESSED | Not supplied | Finance owner | — |
| Security and privacy | A/G/I series | Access audit, privacy review, restore evidence | NOT ASSESSED | Not supplied | Security/privacy owner | — |
| Customer and driver support | F-001/F-002/F-006 | Verified channels, coverage and case handling | NOT ASSESSED | Not supplied | Support lead | — |
| Resilience and pause controls | E-series, I-series | Outage, pause/restart and recovery rehearsal | NOT ASSESSED | Not supplied | Operations + engineering | — |

## 9. Metrics and execution summary

Fill only from completed, reviewed records.

| Metric | Current value |
|---|---:|
| Total planned test cases | 54 |
| PASS | 0 |
| FAIL | 0 |
| BLOCKED | 0 |
| NOT RUN | 54 |
| Approved NOT APPLICABLE | 0 |
| Open Critical defects | 0 recorded; not evidence of zero risk |
| Open High defects | 0 recorded; not evidence of zero risk |
| Evidence items reviewed | 0 |
| Gates passed | 0 |
| Gates still unassessed | 9 |

Do not treat the zero defect counters above as evidence that no defects exist; no execution has yet taken place.

## 10. Formal sign-off record

Each approver confirms that they reviewed the evidence relevant to their responsibility. Blank signature fields mean no approval has been given.

| Role | Name | Decision (PASS / BLOCK / NOT SIGNED) | Conditions / unresolved risks | Evidence pack reference | Signature / approval reference | Date |
|---|---|---|---|---|---|---|
| City Operations Lead | | NOT SIGNED | | | | |
| Operations Lead | | NOT SIGNED | | | | |
| Legal reviewer | | NOT SIGNED | | | | |
| Safety owner | | NOT SIGNED | | | | |
| Support lead | | NOT SIGNED | | | | |
| Finance owner | | NOT SIGNED | | | | |
| Security/privacy owner | | NOT SIGNED | | | | |
| Product/engineering owner | | NOT SIGNED | | | | |
| Platform owner | | NOT SIGNED | | | | |

## 11. Final pilot decision

| Decision field | Record |
|---|---|
| Candidate city / exact boundary | |
| Enabled service | |
| Operating hours | |
| Driver and passenger cohort limits | |
| Test environment / build | |
| Test execution window | |
| Critical tests passed / applicable total | |
| High tests passed / applicable total | |
| Critical / High failures remaining | |
| BLOCKED / NOT RUN tests | |
| Approved NOT APPLICABLE tests and rationale | |
| Open incidents / defects | |
| Residual risks, owners and expiry dates | |
| Evidence pack reference | |
| Required role sign-offs complete | NO |
| Platform owner decision | **NO-GO — DEFAULT** |
| Decision date / next review | |

### GO decision checklist

- [ ] All applicable Critical tests PASS with independently reviewed evidence.
- [ ] All applicable High tests PASS or have a permitted, documented mitigation accepted by the accountable risk owner.
- [ ] No unresolved Critical defect or safety, legal, privacy, security or financial blocker.
- [ ] Legal, insurance, operating scope and service terms are confirmed in writing.
- [ ] Driver and vehicle eligibility and supply are evidenced.
- [ ] Support and safety coverage match published operating hours and statements.
- [ ] Security, privacy and least-privilege tests are passed.
- [ ] Database and storage backup restoration has been independently validated.
- [ ] Payment sandbox tests and reconciliation are passed; live payment activation remains separately authorised.
- [ ] City pause, outage and restart controls have passed.
- [ ] Required accountable owners have signed.
- [ ] Platform owner has issued a separate, explicit written GO decision for this exact scope.

**Default remains NO-GO.** Completion of the workbook does not automatically authorise a public launch, live payment, production deployment or expansion to another city/service.

## 12. Change history

| Version | Date | Change | Author / reviewer |
|---|---|---|---|
| 1.0 | 8 December 2026 | Initial evidence workbook created from controlled pilot test plan | TIMOVO project documentation |

---

**Preservation statement:** This workbook is documentation only. It does not modify TIMOVO application code, existing accounts, profiles, bookings, messages, verification, database schema, permissions, Cloudflare configuration, payment settings or production deployment.
