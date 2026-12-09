# TIMOVO Admin Control Centre and City Operations — Product, Security and Operating Specification

**Date:** 2026-12-09  
**Status:** Design specification only; no production app, database, account, payment, storage, infrastructure or deployment changes  
**Repository:** `XpensiveMide/Timovo`  
**Branch:** `feature/timovo-live-trip-map`  
**Budget:** ₦0-first; no paid plan, paid vendor or billable infrastructure dependency

## 1. Purpose

Define the internal control centre used by authorised TIMOVO staff to operate a safe, accountable transport and logistics platform. It covers administration, city operations, driver and vehicle verification, bookings, service activation, support, safety, payments oversight, fraud review, reporting and controlled expansion.

The Control Centre is a privileged operational system—not a public dashboard and not a shortcut around database security. It must enforce least privilege, server-side authorization, audit trails, separation of duties and human review for consequential decisions.

A national operating model may be designed centrally, but each city and service must be activated only when actual driver/vehicle supply, operational ownership, customer support and safety capacity are proven.

## 2. Non-negotiable principles

1. **Least privilege:** staff see and change only what their role requires.
2. **Server-side authority:** hiding a button is not access control; every privileged action is validated by the backend.
3. **Accountability:** sensitive reads and every consequential change are attributable and auditable.
4. **Two-person review for high-impact actions:** where practical, high-risk actions require a second authorised reviewer.
5. **No silent deletion:** preserve booking, payment, safety, verification and audit history; use reversible status changes where appropriate.
6. **Fair treatment:** reports and allegations are not proof; provide evidence review, reason codes and appeals.
7. **No fake operational status:** distinguish queued, assigned, acknowledged, in progress, resolved and closed.
8. **No unsupported 24/7 promise:** publish only the support hours that real staff cover.
9. **Preserve existing users and workflows:** upgrade around current accounts, profiles, bookings, messages, verification and admin records.
10. **₦0 constraint:** do not require paid AI, maps, SMS, KYC, analytics, storage or hosting to implement this design.

## 3. Control Centre navigation

Recommended role-aware modules:

- **Operations Overview:** service health, booking queue, active trips, delivery exceptions and staffing status.
- **Live Operations:** active bookings and trips, stale location warnings, driver availability and unresolved exceptions.
- **People:** passenger and driver account lookup, status and support history with privacy controls.
- **Driver & Vehicle Verification:** document queue, vehicle review, expiry tracking and appeals.
- **Bookings & Dispatch:** booking search, offers, assignment state, cancellations and manual intervention records.
- **Cities & Services:** city/service activation, operating hours, capacity and pilot readiness.
- **Safety & Complaints:** incident queue, severity, ownership, evidence and appeal.
- **Payments & Reconciliation:** provider events, payment attempts, refunds and unresolved discrepancies.
- **Business & Logistics:** business workspace review, cargo exceptions, proof of delivery and quotation queues.
- **Support Inbox:** passenger/driver requests and service recovery.
- **Reports:** operational metrics with role-appropriate aggregation.
- **Staff & Permissions:** staff membership, role assignment and access reviews.
- **Audit Log:** immutable-style event history and privileged data access.
- **System Health:** integration status, scheduled jobs and service degradation.

Do not show modules to roles that cannot use them, but still enforce backend authorization independently.

## 4. Staff roles and separation of duties

Suggested roles (names can be adapted to actual staffing):

| Role | Core responsibility | Must not automatically receive |
|---|---|---|
| Platform owner | Policy, access governance, launch approvals | Routine access to every private document by default |
| Security administrator | Staff access, security incidents, audit review | Payment refunds or case findings without separate role |
| City operations lead | Local supply, service activation recommendation, daily operations | Global user export, secret access, unrestricted payments |
| Dispatch operator | Booking/offer exceptions and trip support | Driver identity documents, bank details, global policy edits |
| Driver verification reviewer | Identity and vehicle document review | Payment control or unrelated passenger messages |
| Trust & safety case owner | Incident investigation and proportionate action | Unrelated finance records |
| Customer support agent | Customer/driver support and approved corrections | Admin grants, verification approval, refunds |
| Finance/reconciliation officer | Payment matching, refund review and statements | Identity document browsing or safety case evidence |
| Business/logistics reviewer | Business access and cargo/vehicle suitability | Platform-wide access grants |
| Auditor/read-only analyst | Aggregated reporting and sampled audit | Mutating actions and unnecessary direct identifiers |

A staff member may hold multiple roles only where staffing requires it and conflicts are documented. For refunds, driver deactivation, admin grants and severe safety restrictions, require second-person approval where practical. No staff member should approve their own privileged access request.

## 5. Staff onboarding, authentication and access lifecycle

- Staff accounts must be individually attributable; no shared admin login.
- Require strong authentication supported by the platform; encourage or require MFA/passkeys for privileged roles where available.
- Staff access must be explicitly granted by an authorised owner/security administrator.
- Record who approved the grant, role, scope, date and review date.
- Default to time-limited access for temporary reviewers.
- Remove access immediately when staff leave or change duties.
- Review privileged access regularly and after incidents.
- Never put service-role keys, database passwords or provider secrets in browser code, support notes or public repositories.
- Do not allow staff to impersonate a passenger or driver silently. If a support-view mode is ever implemented, make it read-only by default, time-limited, reason-coded and audited.
- Admin privilege must not be inferred from a client-side profile flag alone.

Current read-only review found an `admin_users` allow-list and multiple SECURITY DEFINER functions with authenticated EXECUTE permission. The inspected functions include ownership/admin guards, but behavioral tests have not been run. Do not bulk revoke privileges or assume every function is safe; test each action in an isolated environment using synthetic accounts before changing grants or code.

## 6. Operations overview and live queue

The overview should display operational facts, not vanity metrics:
- New booking requests awaiting offers.
- Accepted bookings and active trips.
- Drivers online and eligible by city/service.
- Stale driver-location updates.
- Pickup and delivery exceptions.
- Unassigned or overdue support cases.
- Verification queue age.
- Payment attempts requiring reconciliation.
- Refunds awaiting review/provider confirmation.
- City/service staffing and coverage state.

Every number needs a definition, time window and source. Do not count a driver as available merely because their account is approved; availability also depends on vehicle, service area, service type and online status.

Use status labels such as:
- **Healthy:** data fresh and required service checks passing.
- **Degraded:** partial outage or stale source.
- **Blocked:** required dependency unavailable or safety gate unmet.
- **Unknown:** no trustworthy current data.

Do not show a green “all systems operational” badge when monitoring or staff coverage is absent.

## 7. Driver and vehicle verification queue

Reviewer workflow:
1. Receive a new submission with a case/reference ID.
2. Confirm the submitter owns the account/document submission.
3. Check document category, legibility, expiry and required fields.
4. Compare identity and required records according to an approved policy.
5. Review each vehicle separately for ownership/authorisation, registration, roadworthiness evidence, insurance and capacity/configuration as applicable.
6. Record a reasoned outcome: pending, approved, rejected, expired, suspended or needs resubmission.
7. Notify the driver with the specific missing/failed requirement, without exposing reviewer-only notes.
8. Provide an appeal or correction route.
9. Record reviewer, timestamp, policy version and evidence references.

Driver approval must not imply that every vehicle owned by that driver is approved. A vehicle must be independently eligible and active for the relevant service. Expiry should trigger warning and, when policy requires, prevent new assignments until renewed.

Identity documents belong in private storage with narrow access and retention rules. Do not expose document URLs in public profile responses or ordinary support screens.

## 8. Booking, dispatch and trip operations

Operators may:
- Search by booking reference and authorised customer/driver identifiers.
- View booking state, service, route summary, offer status and assigned driver/vehicle.
- Contact participants through supported channels.
- Record a support intervention and reason.
- Escalate a mismatch, safety concern, stale location or supply shortage.
- Apply only approved state transitions through validated server operations.

Operators must not:
- Directly edit arbitrary booking rows to force a trip state.
- Mark a trip complete without authoritative evidence and policy.
- fabricate driver location, ETA, fare or customer confirmation.
- silently replace a driver or vehicle.
- reveal one passenger's information to another passenger.
- bypass vehicle approval or passenger confirmation.

Manual reassignment, where eventually supported, must revalidate driver, vehicle, city, service, capacity, payment and passenger consent. Record old/new assignment, operator, reason and customer notification. If the backend cannot safely perform the transition, the console must direct staff to escalate rather than editing raw data.

## 9. City and service activation management

A city is not “live” because it appears in a dropdown. Activation requires:
- Defined service boundary and address handling.
- Correct state/city mapping and active service-area record.
- Enough approved, eligible drivers and vehicles for the service.
- Local operations owner and published support hours.
- Safety incident intake and escalation.
- Tested booking, cancellation and payment flows.
- Emergency guidance and local operating procedures.
- Verified ability to handle the category (rides, bike, parcel, logistics, executive, business).
- Clear launch criteria and rollback plan.

Use a state machine:
- Draft → readiness review → approved for pilot → active pilot → paused → retired.
- A service can be active in one city and inactive in another.
- Pause should stop new bookings while preserving active trip support and historical records.
- Reopening requires a recorded review, not merely flipping a hidden flag.

The existing service-city concept must be preserved and extended carefully. Do not activate all Nigerian states/cities at once without supply and support. National reach is the long-term product ambition; actual availability is city-by-city and service-by-service.

## 10. Trust, safety and complaint case management

Case queue fields:
- Case ID and linked booking/trip.
- Reporter and reported party with restricted identity visibility.
- Category and severity.
- Time received and acknowledgement status.
- Assigned owner and escalation role.
- Evidence references and chain-of-custody metadata.
- Contact attempts and participant responses.
- Interim safety action and rationale.
- Finding, outcome, reason and reviewer.
- Appeal status and final resolution.

Suggested severity tiers:
- **S0 — General service issue:** routine support or non-safety complaint.
- **S1 — Service conduct:** discourtesy, repeated lateness or low-level policy concern.
- **S2 — Significant concern:** harassment allegation, repeated misconduct, serious property dispute.
- **S3 — Urgent safety:** credible threat, violence allegation, serious collision or immediate risk.
- **S4 — Critical emergency:** immediate danger requiring emergency services.

S3/S4 require prompt human escalation only during staffed coverage; outside those hours, the interface must direct users to appropriate emergency services and clearly state TIMOVO's actual response availability. The app must not imply that a report dispatches responders.

An allegation is not a finding. Temporary restrictions must be proportionate, reasoned, time-bounded where possible and appealable. Preserve access to reporting and appeal channels even if an account is restricted. Separate the investigator from final reviewer for severe cases where staffing permits.

## 11. Payments, refunds and reconciliation

Finance module must distinguish:
- Booking fare agreed.
- Payment attempt created/pending/succeeded/failed/cancelled.
- Provider settlement/reconciliation state.
- Refund requested/approved/submitted/succeeded/failed.
- Driver payable amount and actual payout state, if a ledger/payout system exists.

Controls:
- Provider webhook and server-side verification remain authoritative.
- Match provider reference, booking, payer, currency and amount.
- Detect duplicate references and concurrent checkout attempts.
- Reconcile provider records with internal payment attempts.
- Prevent a cancellation from silently abandoning a successful payment.
- Require approved refund reason, amount, reviewer and provider reference.
- Record partial refunds and failed refunds accurately.
- Separate booking status from financial status.
- Do not allow support agents to alter payment success.
- Do not display a driver wallet balance or mark a payout paid without a real ledger and settlement proof.

Current review identified that online checkout and Paystack webhook verification exist, but cancellation after a successful payment lacks a complete refund execution/status workflow. Stable checkout idempotency and payment summary gaps also remain. This module is oversight design, not evidence of a working finance console or refund system. Keep real-money launch blocked until these gaps are fixed and tested.

## 12. Business and logistics operations

Provide queues for:
- Business workspace review and member access.
- Scheduled staff journeys and recurring templates.
- Parcel pickup/delivery exceptions and proof-of-delivery.
- Cargo declarations and prohibited-item review.
- Vehicle capacity and equipment suitability.
- Heavy/oversized/regulated load manual assessment.
- Quote approval and re-quotation after scope changes.
- Damage, loss and delivery dispute cases.

Do not promise cargo insurance, claims compensation, credit terms or monthly billing unless legal terms, a real financial ledger and an adequately staffed claims process exist.

## 13. Support inbox and customer recovery

Support case should include:
- Unique reference.
- Requester role and verified contact route.
- Related booking/payment/case IDs.
- Category, urgency and current owner.
- Customer-visible status.
- Internal notes separated from customer-visible replies.
- Action history and escalation.
- Resolution summary and reopen/appeal path.

Support staff may correct limited profile fields only through audited, validated workflows. They must not ask customers to send passwords, OTPs, card numbers or secret keys. Provide safe account recovery instructions rather than changing authentication credentials manually.

## 14. Audit log and privileged data access

Log at minimum:
- Staff login and access grant/revocation.
- Role changes and scope changes.
- Viewing sensitive verification documents.
- Opening private safety evidence.
- Passenger/driver account restrictions and reinstatements.
- Verification approvals/rejections.
- Booking reassignment and manual intervention.
- City/service activation or pause.
- Payment/refund review decisions.
- Export or bulk data access.
- Policy/configuration changes.

Each event should include actor, role, action, target reference, timestamp, reason, outcome and correlation/request ID. Avoid storing full document contents, secrets or unnecessary personal data in audit payloads. Audit logs must not be editable by ordinary operators. Define retention, access and export controls. Alert on unusual bulk reads, repeated failed privileged actions and access outside assigned scope where feasible.

## 15. Reporting and performance measures

Operational reports should include:
- Booking request-to-offer and offer-to-acceptance conversion.
- Completed trips/deliveries and cancellation reasons.
- Service availability and driver supply by active city/service.
- Pickup/delivery exceptions and stale-location frequency.
- Vehicle mismatch and substitution incidents.
- Payment reconciliation and refund ageing.
- Safety case acknowledgement, ownership and resolution.
- Driver/vehicle verification turnaround.
- Support case backlog and reopen rate.
- Business quote response and delivery completion.

Do not rank or punish drivers solely for declining offers, going offline, or receiving unverified complaints. Interpret ratings with sample size and context. Track fairness across driver cohorts and city/service groups without exposing sensitive attributes. Metrics must have definitions and guard against staff gaming.

## 16. Privacy and data minimisation

- Use role-scoped search and mask direct identifiers where possible.
- Reveal phone/contact information only when required for a legitimate assigned job or support case.
- Keep precise trip location visible only to authorised trip participants and necessary dispatch staff during the operational window.
- Restrict identity and vehicle documents to designated reviewers.
- Restrict finance records to finance roles and necessary auditors.
- Restrict safety evidence to assigned case roles.
- Separate internal notes from user-visible messages.
- Use private Storage buckets and short-lived access URLs for sensitive evidence.
- Set retention/deletion policies for location, messages, documents, reports and financial records.
- Record and review staff access to sensitive records.

## 17. Reliability, degraded operation and incident response

The console should show dependency health for authentication, database, booking RPCs, location updates, payment provider/webhook, notifications and storage. Do not infer health from the page loading.

If a dependency fails:
- Disable only the unsafe action, not unrelated read-only information.
- Show the source and last successful update.
- Preserve queued cases and draft notes safely.
- Avoid duplicate actions on retry.
- Provide a documented manual escalation route.
- Record the incident and affected service area.
- Restore only after a smoke test and reconciliation.

Manual spreadsheets or phone calls must not become an untracked shadow database. If temporary offline operations are necessary, define who records the action, where the authoritative record is updated, and how reconciliation occurs.

## 18. ₦0 implementation and controlled rollout

No paid plan, AI service, map provider, SMS gateway, KYC provider, analytics package, storage expansion or billable infrastructure is required by this design. Reuse existing free-tier capabilities within quotas; if a control cannot be implemented safely without cost, keep it manual or unavailable.

**Phase A — Recovery gate**
- Complete full database backup, authentication export and Storage file archive.
- Restore into an isolated environment.
- Recover and verify migration source history.
- No production schema or code change before the backup/restore gate.

**Phase B — Authorization proof**
- Build synthetic staff/passenger/driver/admin accounts in an isolated environment.
- Execute the role-based authorization matrix.
- Test every SECURITY DEFINER/admin RPC for ownership, role, input and cross-tenant access.
- Verify sensitive storage access and audit logging.
- No bulk privilege changes based on warnings alone.

**Phase C — Read-only operations prototype**
- Build role-aware dashboards and queues from safe, scoped views.
- Confirm all displayed status fields have authoritative sources.
- Do not add mutation controls until server actions are tested.

**Phase D — Controlled staff actions**
- Add one validated action at a time with audit, reason, idempotency and rollback.
- Require second-person review for high-impact actions.
- Test with synthetic records.

**Phase E — City pilot operations**
- Select one city and one or two genuinely supported services.
- Assign actual city owner, support hours and safety escalation.
- Test supply, trip exceptions, payment/refund and staff handover.

**Phase F — Expansion**
- Activate additional services/cities only after measurable readiness review.
- Pause a service if safety, supply, support or payment controls fail.

## 19. Acceptance test matrix

1. Passenger and driver cannot open admin routes or invoke admin actions.
2. Anonymous user cannot read private profiles, reports, verification files or financial records.
3. City operator can access only assigned city/service scope.
4. Dispatch operator cannot approve identity documents or issue refunds.
5. Verification reviewer cannot change payment status.
6. Finance officer cannot browse identity documents or unrelated safety evidence.
7. Safety case owner cannot export global passenger data.
8. Removed staff member immediately loses privileged access.
9. Expired temporary access is rejected server-side.
10. Staff cannot grant themselves or approve their own role.
11. Every sensitive document/evidence view is audited.
12. Admin search masks unnecessary personal identifiers.
13. Booking intervention preserves original status and records actor/reason.
14. Reassignment requires driver/vehicle eligibility and passenger notification/consent.
15. City pause blocks new requests but preserves active trip support.
16. Service activation requires recorded readiness approval.
17. Payment state cannot be edited by ordinary support staff.
18. Refund state is provider-confirmed and reconciled.
19. Duplicate checkout/webhook events are handled idempotently.
20. Safety allegation does not automatically cause permanent deactivation.
21. Interim restrictions are reasoned, proportionate and appealable.
22. S3/S4 cases show real emergency and staffed-support guidance.
23. Audit records cannot be edited by ordinary staff.
24. Export and bulk access require explicit role and are logged.
25. Degraded dependency states do not show false green health.
26. Existing user accounts, bookings, messages, verification and admin allow-list remain intact.

## 20. Current verified constraints and open risks

Read-only work recorded the following:
- The Supabase project has an `admin_users` allow-list and admin checks in reviewed privileged functions.
- A prior SQL review found 28 public SECURITY DEFINER functions: 17 executable by authenticated users and none executable by anon in the inspected privilege snapshot. Eleven were not callable by anon/authenticated roles.
- The function definitions inspected included guards for admin allow-list, `auth.uid()`, booking ownership, trip participation and input validation. This is code inspection, not behavioral proof.
- The role-based authorization test matrix has been written but not executed.
- No verified isolated staging environment is available.
- Existing reports have reporter/admin access patterns, but there is no proven staffed case queue, SLA, appeal workflow or 24/7 monitoring.
- Payment/refund workflow is incomplete; no complete refund or payout console has been proven.
- Full database/Auth/Storage backup and isolated restore remain incomplete.
- No production changes are included in this document.

Do not treat these findings as proof that every production policy or endpoint is safe. Re-run read-only inspection before implementation and behavior-test in isolation.

## 21. Decisions required before implementation

1. Which staff roles will actually exist in the first pilot, and who owns each?
2. Which city is first, and which service categories will be active?
3. What are the real support hours and escalation contacts?
4. Which actions require two-person approval?
5. What are the document and safety evidence retention periods?
6. Which reports can be exported, by whom and for what purpose?
7. What city-level staffing and driver supply thresholds are required for activation?
8. What payment/refund controls must be completed before online payments are enabled?

Until backup/restore, isolated authorization tests, audit controls, payment/refund integrity and real support coverage are proven, this Control Centre remains a blueprint. Do not claim that TIMOVO has a staffed national operations centre or 24/7 safety desk.
