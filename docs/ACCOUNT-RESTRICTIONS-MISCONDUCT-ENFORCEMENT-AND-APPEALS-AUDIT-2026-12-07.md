# TIMOVO — account restrictions, misconduct enforcement and appeals audit

**Date:** 7 December 2026  
**Scope:** Read-only review of live public schema, account/profile/driver/booking/report RLS, selected triggers and SECURITY DEFINER functions, and the feature-branch admin and customer/driver UI.  
**Status:** Findings and design recommendations only. No production database, account, report, policy, deployment or live code was changed.

## Executive decision

**NO-GO for a public launch that promises account suspension, misconduct enforcement or appeals.**

The current project has some useful foundations:
- signup creates a customer profile by default;
- profile role changes are blocked by database triggers;
- driver approval is admin-only and driver availability is guarded;
- booking creation and driver offers have server-side ownership/eligibility checks;
- passengers and drivers can report each other on a booking;
- only admins can read all reports and use the report-review RPC.

But this audit found no account-level suspension/restriction state, no account enforcement action history, no appeal table or appeal RPC, and no server-side restriction check on the booking/offer/availability paths. Driver verification rejection is not a general misconduct suspension. The admin interface currently approves or rejects pending drivers and reviews reports; it does not provide a complete account enforcement and appeal workflow.

## 1. Account identity and role protection

Live `handle_new_user()` creates a profile with role `customer`, regardless of user metadata. The profile role constraint allows customer/driver, and BEFORE UPDATE triggers prevent users changing their own role through profile editing.

Profiles contain identity/contact display fields and timestamps, but no account status, restriction reason, suspension interval, risk state, appeal state or enforcement version.

**Positive:** role escalation through the profile editor is blocked by database triggers.

**Gap:** role protection is not the same as account restriction. There is no server-authoritative account eligibility state to consult when a customer books or a driver works.

## 2. Customer booking eligibility

The bookings INSERT RLS policy requires the signed-in user to create their own pending booking with no assigned driver.

The BEFORE INSERT `validate_new_booking()` trigger confirms caller ownership, checks an active city and fare sanity, then forces pending/unassigned state.

Neither the policy nor trigger checks an account restriction/suspension state. The inspected schema has no such field to check.

**Risk:** if TIMOVO needs to stop a customer who has been restricted for threats, violence, harassment, fraud or repeat abuse, the inspected booking path has no account-level enforcement gate. Hiding the booking button in the UI would not be sufficient.

## 3. Driver availability and offer eligibility

The existing driver verification and availability checks provide meaningful onboarding controls. The offer trigger also checks approved driver status, online availability and active operating city.

However, there is no independent account misconduct state in the driver record or inspected related schema. Driver verification status only has pending/approved/rejected. It does not represent temporary suspension, permanent removal, appeal pending or reinstatement.

**Risk:** a misconduct restriction cannot be reliably represented or consistently enforced across all driver actions. A driver can be verification-approved without there being a distinct account-level eligibility state.

## 4. Safety reports and administration

The safety report table records booking, reporter, reported account, category, description, status and basic reviewer metadata. Categories include unsafe driving, harassment, identity mismatch, vehicle condition, payment dispute, property damage and other.

The `submit_trip_safety_report()` SECURITY DEFINER RPC:
- requires authentication;
- checks the category and description length;
- verifies the reporter is the customer or assigned driver on the booking;
- inserts the report.

An INSERT trigger creates in-app notifications for the reporter and each admin. This does not establish SMS, email, push delivery, acknowledgement or staffed emergency response.

The `admin_review_trip_safety_report()` RPC:
- checks admin membership;
- accepts open workflow values under_review, resolved or dismissed;
- updates the report row and reviewer metadata;
- sends the reporter an in-app status notification.

Gaps:
- no strict transition graph (e.g. terminal reports can be reopened or changed without an explicit governed transition);
- no mandatory reason for resolution or dismissal;
- no append-only report event/audit history;
- no separate urgent-danger state or escalation workflow;
- no linked enforcement decision or restriction action;
- no independent appeal process;
- no verified operational acknowledgement or response-time commitment.

The admin UI's report note is optional and described as an internal review note. It does not present an enforcement decision with duration, scope, reason, effective time, reviewer and appeal route.

## 5. Database permissions and evidence preservation

The safety-report RLS policies inspected allow admins to read all reports and reporters to read their own reports. No authenticated UPDATE or DELETE row policy was found in the inspected policy list, while authenticated table-level UPDATE, DELETE and TRUNCATE grants exist.

RLS does not protect against TRUNCATE. This audit did not attempt any destructive operation or test an exploit. The broad grants are unnecessary for a client-facing report workflow and should be reduced after migration provenance and staging verification.

The report foreign keys cascade on booking, reporter or reported-user deletion. This creates an evidence-retention concern: account deletion or booking deletion can remove incident records. Safety evidence needs a defined retention/legal-hold policy and a deliberate pseudonymization approach rather than accidental cascade deletion.

## 6. Appeals and reinstatement

No appeal table, appeal RPC, appeal status field, appeal deadline, independent reviewer assignment, or reinstatement workflow was found in the inspected live public schema and frontend.

A fair enforcement system should not treat every allegation as proven. It should distinguish:
- report received;
- urgent temporary protective restriction, where necessary and proportionate;
- investigation in progress;
- evidence reviewed;
- substantiated / unsubstantiated / inconclusive outcome;
- warning, time-limited restriction, permanent removal or no action;
- appeal submitted, under review, upheld, varied or overturned;
- reinstated, including any conditions.

The accused party should receive a clear explanation when safe and lawful, without disclosing reporter-sensitive information or exposing a person to retaliation. Emergency protective action may be immediate, but should receive prompt human review and a meaningful appeal.

## 7. Required account enforcement design

Build one authoritative account-safety model that applies to passengers and drivers, separate from role and driver verification.

Minimum model:
- account_id;
- account_state (active, temporarily_restricted, suspended, permanently_removed);
- scope/capabilities affected (booking, offering, availability, messaging, calls, etc.);
- reason category and policy version;
- effective_at, expires_at and review_due_at;
- enforcement source and linked incident/report;
- decision maker and immutable event history;
- notice-delivery status;
- appeal status, submitted_at, reviewer, outcome, reason and outcome time;
- reinstatement conditions and completion.

Server-side enforcement must be checked in:
1. customer booking INSERT trigger/RPC;
2. driver availability RPC;
3. driver offer INSERT trigger;
4. offer acceptance RPC (recheck both driver and booking participants where applicable);
5. trip messaging, calling and other abuse-sensitive capabilities;
6. any administrative or alternate API path that can create the same action.

Do not rely on frontend button hiding, profile role, driver verification status or a single browser session. Restrictions must be transactional and race-safe: a restriction applied while an offer is pending must invalidate the offer at acceptance. A restriction during an active trip must use the separate safety-exit/incident workflow, not strand either party or silently reassign the trip.

## 8. Fair enforcement principles for TIMOVO

Apply the rules equally to passengers and drivers:
- threats, violence, harassment, discrimination, intimidation, assault, deliberate property damage, fraud and dangerous conduct are serious violations;
- no retaliation for reporting in good faith;
- distinguish intentional abuse from misunderstandings, emergencies, accessibility needs, road conditions and justified cancellations;
- use proportionate warnings and time-limited restrictions for lower-severity repeat issues;
- urgent safety risks may justify immediate temporary protection pending human review;
- permanent removal requires documented evidence and senior review;
- allow an appeal by a person who is not the original decision-maker where practicable;
- preserve incident evidence with restricted access and retention controls;
- do not promise a human response, emergency dispatch or notification unless the operation actually exists and is monitored.

## 9. Required tests before release

1. Restricted customer cannot create a booking through UI, direct REST INSERT or RPC.
2. Restricted driver cannot go online or submit a new offer through direct API.
3. Pending offers from a newly restricted driver fail at passenger acceptance.
4. Restriction and acceptance races are serialized and deterministic.
5. Expired restrictions do not silently reinstate accounts where a human review is required.
6. Reinstatement restores only permitted capabilities and does not bypass driver/vehicle verification.
7. A report alone does not automatically prove guilt or trigger permanent removal.
8. A serious urgent report can trigger a documented temporary safety measure and prompt review.
9. Reporter and accused party see only information they are entitled to see.
10. Appeals are recorded, independently reviewed where possible, and outcomes are notified.
11. Report evidence survives account deactivation/deletion under the approved retention policy.
12. Non-admin users cannot change report decisions, enforcement history or appeals.
13. Direct SQL/API tests confirm least-privilege grants and RLS; no destructive test against production.

## 10. Safe implementation sequence

1. Recover exact live migration history and complete verified DB and Storage backups/restoration.
2. Design account safety state, enforcement events and appeals in an isolated staging project.
3. Implement server-side gates and race-safe checks before adding UI controls.
4. Add admin case management with mandatory decision reasons and append-only audit history.
5. Add customer/driver notices, appeal intake, independent review and reinstatement.
6. Add retention/legal hold and least-privilege database grants.
7. Run authorization, concurrency, evidence-retention, privacy and regression tests.
8. Conduct real-device tests and train a staffed response operation before advertising any safety response promise.

## Release decision

**NO-GO.** TIMOVO can receive and review safety reports, and has useful driver approval controls, but it does not yet have a complete account-level restriction, enforcement, appeal and reinstatement system. Do not advertise that repeat misconduct is automatically handled or that an appeal process exists until the server-side model and human operations are implemented and tested.

No production migration, database write, policy change, account update, report update, storage operation, deployment or live trip was performed.
