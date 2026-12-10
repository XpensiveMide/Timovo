# TIMOVO Customer Support, Complaints, Conduct and Dispute-Resolution Review

Date: 2026-12-09  
Scope: Read-only review of the TIMOVO development-branch frontend and current Supabase schema, policies and relevant public functions. No records, settings, policies, deployments or payment systems were changed.

## Executive summary

TIMOVO already has useful foundations: passengers and assigned drivers can submit confidential trip reports; admins can review them; completed-trip ratings are supported in both directions; and the admin review function checks admin membership. However, the current system is an incident-reporting foundation, not a complete customer-support operation.

The largest launch blockers are operational rather than cosmetic: there is no verified staffed support desk, response-time commitment, escalation/on-call process, customer-facing report-status history, general support ticket channel, or appeal workflow. The emergency control only opens the phone dialler for 112; TIMOVO does not contact emergency services or dispatch responders. Do not advertise 24/7 safety support until staffing and response procedures actually exist.

## What is already present

1. **Trip safety reports:** Passenger or assigned driver can submit a report tied to a booking, with categories for unsafe driving, harassment/threats, identity mismatch, vehicle condition, payment dispute, property damage and other.
2. **Server-side authorization:** `submit_trip_safety_report` checks sign-in, category, description length, booking existence, and that the caller is the passenger or assigned driver. It records the other participant as the reported account.
3. **Confidential report access:** RLS allows the reporter to read their own reports and admins to read all reports. The reported participant does not receive direct access to the report.
4. **Admin review:** `admin_review_trip_safety_report` verifies the signed-in user is in `admin_users`, accepts under_review/resolved/dismissed, stores an internal note and reviewer/time, and notifies the reporter.
5. **Two-way trip reviews:** After a completed trip, both passenger and assigned driver may rate the other participant from 1 to 5 and optionally leave a comment. The server checks trip completion and participant identity; a unique constraint allows one review per person per trip.
6. **Ratings privacy:** Reviewers can see their own reviews, reviewees can see received reviews, and admins can see reviews. Ratings are not generally public to arbitrary users through the reviewed RLS policies.
7. **Emergency wording is honest:** The interface says to call 112 in immediate danger and explicitly explains that the link opens the phone dialler and TIMOVO does not contact emergency services or dispatch responders.

## Findings and risks

### P0 — No evidence of a staffed, monitored safety/support operation

The app sends database notifications to admins when a safety report is submitted, but this does not prove that a person is on duty, sees the alert promptly, acknowledges it, contacts affected users, or can escalate an emergency. Notifications are in-app records; the previously completed notification review found no push/SMS/email delivery or background notification service.

**Recommendation:** Before accepting public trips in any city, appoint named duty owners and backups, publish actual support hours and channels, define a response-time target, and test the full alert-to-human-response path. If no one is available, clearly disclose the limitation and do not promise immediate response or 24/7 coverage.

### P1 — Reporter has no durable in-app case tracking

After submission, the frontend displays a report reference once and says the team has been notified. The reporter can read their own report row under RLS, but the current interface does not reload a report list, show status changes, display a resolution summary, or explain how to add further information. The status update notification is generic.

**Recommendation:** Add a private “My reports” view showing reference, submitted date, category, status, last update, and safe next steps. Keep internal admin notes hidden. Let the reporter add a follow-up through a controlled append-only message/event mechanism, not by editing the original report.

### P1 — No escalation, severity, assignment, or response-time controls

The report schema has status, internal note, created/reviewed timestamps and reviewer ID. It has no severity, assigned case owner, acknowledgement time, first-response time, escalation deadline, closure reason, or reopen state. The admin interface displays the newest 100 reports without pagination or assignment/response timers.

**Recommendation:** Introduce triage levels, assigned owner, acknowledgement/first-response/resolution timestamps, escalation rules, closure reason and controlled reopen process. Build a queue that highlights overdue and high-risk reports, supports pagination, and records every action in an append-only event history.

### P1 — Report updates overwrite the prior review note and state

The admin RPC updates the same report row. Each review action replaces status, admin_note, reviewed_at and reviewed_by; prior internal notes and transitions are not preserved as a durable event sequence.

**Recommendation:** Keep the current row as the latest case summary, but add an append-only case-event table for every status change, assignment, note, contact attempt, escalation and closure. Restrict event insertion to authorized server-side functions and prevent ordinary update/delete.

### P1 — Report creation and notification are transactionally coupled

The insert trigger writes the reporter's receipt notification and notifications for every admin in the same database transaction as the report. If notification insertion fails, report insertion can fail too. A notification failure should not prevent a safety report from being stored.

**Recommendation:** Persist the report first and write a durable notification/outbox event in a reliable transaction pattern. A worker can retry delivery independently. Monitor undelivered alerts and provide a fallback queue so the case remains visible.

### P1 — Evidence and incident context are limited

The report form accepts category and a text description only. It does not provide a safe evidence-upload workflow, incident timestamp/location capture, witness details, or structured trip context beyond booking linkage. Evidence must be handled carefully to avoid exposing sensitive photos, identity documents, private messages or location data.

**Recommendation:** Add optional, consent-based evidence attachments with private storage, file validation, strict access logs and retention limits. Capture incident time/location only when needed and explain it to the reporter. Do not make evidence upload mandatory for urgent reporting.

### P1 — No independent appeal or review path

The admin can resolve or dismiss a report, but no appeal process is visible. A participant who disputes a decision or a driver/passenger who believes they were treated unfairly has no structured route to request a second review. The current status model does not include appealed or reopened.

**Recommendation:** Add a separate appeal workflow reviewed by a different authorized person where possible. Keep original decision and appeal outcome; do not allow the original reviewer to silently overwrite the case history.

### P1 — Account deletion can erase incident evidence

The reviewed foreign keys cascade-delete trip safety reports when the booking, reporter or reported account is deleted. This can remove the evidence needed to investigate serious safety incidents or resolve a dispute. This aligns with the separate data-retention/account-closure review.

**Recommendation:** Complete legal/privacy review and define a proportionate retention schedule. Preserve necessary case evidence under restricted access and pseudonymization where legally justified; do not rely on cascading account deletion for safety-record lifecycle.

### P2 — General customer support is not a separate service

The current report form is tied to a completed/assigned trip. No general help centre or ticket route was identified for registration/login problems, lost property after the trip, payment receipt questions, accessibility, account closure, driver onboarding, or pre-booking questions.

**Recommendation:** Add a general support channel with topic, booking reference when applicable, contact preference, ticket status and reply history. Keep it separate from confidential safety reports so routine support does not enter the safety queue and sensitive reports are not treated as ordinary tickets.

### P2 — Conduct standards are not yet a full, visible policy

The report categories cover several serious incidents, but the reviewed frontend does not present a complete mutual code of conduct, enforcement ladder, anti-harassment policy, discrimination policy, intoxication/unsafe-driving rules, passenger property rules, or clear consequences and appeal rights.

**Recommendation:** Publish a short, readable passenger-and-driver code before booking. Apply rules fairly to both sides; define warnings, temporary restrictions, investigation, permanent removal for serious/repeated misconduct, evidence standards and appeal rights. Avoid automatic punishment based solely on an unverified allegation.

### P2 — Ratings need moderation and anti-retaliation safeguards

The rating function correctly limits reviews to completed-trip participants and one review per participant per trip. However, reviews are immutable after submission, and no review-dispute/moderation workflow was found. A rating/comment can therefore remain even if it contains private information, threats, abuse or demonstrably false content.

**Recommendation:** Keep ratings one-time and non-editable to limit manipulation, but provide a report-review process for abusive/private content, a documented moderation standard, and a right of reply where appropriate. Do not let a party remove a valid low rating merely because they dislike it.

## Recommended support operating model before launch

- **Emergency:** clear 112 instructions; do not claim TIMOVO dispatches emergency services unless an actual staffed and tested response arrangement exists.
- **Safety case intake:** private report with booking context, minimal necessary details, optional secure evidence.
- **Triage:** severity, immediate-risk check, named case owner and backup.
- **Acknowledgement:** truthful status and response-time expectation based on staffed capacity.
- **Investigation:** contact both parties appropriately, preserve relevant records, avoid disclosing reporter identity unnecessarily, and record evidence access.
- **Decision:** reasoned outcome, proportionate action, and communication to affected parties without exposing confidential details.
- **Appeal:** independent second review and recorded final outcome.
- **Learning:** aggregate trends and safety improvements without exposing personal information.
- **Routine support:** separate ticket channel for account, booking, payment, lost-property and onboarding questions.
- **City launch gate:** do not activate a service city until local driver coverage, support owner, emergency escalation contacts, complaint handling and customer communication have been tested.

## Recommended implementation order

1. Establish actual support ownership and hours for the first pilot city.
2. Make report references and status visible to the reporter.
3. Add severity, assignment, response deadlines and immutable event history.
4. Decouple report persistence from notification delivery with a retryable outbox.
5. Add general support tickets and an appeal route.
6. Publish passenger and driver conduct rules and moderation standards.
7. Complete legal review of evidence handling and retention.
8. Run test cases for report submission, notification failure, admin access, reporter privacy, status transitions, appeals, and account closure before any public launch.

## Evidence and limitations

Reviewed the feature-branch `index.html` report form, rating flow, emergency wording and admin safety-report queue; Supabase `trip_safety_reports`, `trip_reviews` and `notifications` columns, constraints and RLS policies; and the source of `submit_trip_safety_report`, `admin_review_trip_safety_report`, `submit_trip_review`, and notification triggers.

This was a static review. No real reports, customer accounts, driver accounts or private evidence were opened. No report was submitted, no admin action was performed, and no notification was sent. Staffing, real-world response capacity, legal compliance and emergency-service arrangements cannot be verified from code/schema alone.
