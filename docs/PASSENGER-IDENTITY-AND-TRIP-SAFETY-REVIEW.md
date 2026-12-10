# TIMOVO Passenger Identity and Trip Safety Review

Review date: 2026-12-07

Scope: read-only review of deployed profile, trip-review, trip-safety-report policies/functions and feature-branch passenger UI. No production data, policies, functions, or deployments were changed.

## Confirmed protections

- Profile role cannot be changed by a user through the profile editor. Database triggers reject role changes.
- Profile UPDATE is restricted to the owner's row; authenticated column grants allow editing full name, phone, and avatar URL, not role or creation metadata.
- Notifications are visible only to their recipient; users can mark only their own notifications as read.
- Trip counterpart profiles are exposed through a security-definer function only to the passenger and assigned driver on an accepted, arrived, in-progress, or completed trip.
- Driver details (name, phone, and vehicle details) are exposed only to the owning passenger for an assigned active trip and only where the driver is approved.
- Safety reports can be submitted only by a passenger or assigned driver on that booking. The server determines the other trip participant; the client cannot choose an arbitrary reported user.
- Safety-report categories and description lengths are validated server-side.
- New safety reports notify the reporter and all configured administrators.
- Only administrators can review safety reports through an authorization-checked function.
- Trip reviews can be submitted only by one of the two participants on a completed trip, rating the other participant. Ratings are 1–5, comments are limited to 1,000 characters, and a unique constraint allows one review per person per trip.
- Anonymous users cannot execute the safety-report, review-submission, or report-review RPCs.

## Passenger identity verification gap

The inspected production schema does not contain a passenger/buyer verification-request table or a passenger identity-document workflow. Passenger accounts appear to rely on authenticated account creation and profile data; the reviewed schema does not establish that a passenger's legal identity, phone ownership, or payment identity has been independently verified.

This does not mean every passenger must upload identity documents for every ordinary trip. A proportionate design could use verified phone/email at signup, risk-based identity checks, and stronger checks for unusual activity or higher-risk services. The app should clearly distinguish:
- authenticated account,
- verified phone/email,
- identity checked,
- driver verified.

Do not display a passenger as identity-verified merely because they have a profile or can sign in.

## Safety operations gap

The database captures safety reports and notifies administrator accounts, but the review did not establish a staffed, time-bound safety response operation, an emergency escalation rota, or a 24/7 support service. A notification is not the same as a monitored emergency response.

Before launch, TIMOVO needs:
- named safety-case ownership and an escalation process,
- a documented response-time target and coverage hours,
- a way to contact support during an active trip,
- evidence-preservation and access-control procedures,
- procedures for threats, harassment, collisions, medical emergencies, identity mismatch, and law-enforcement requests,
- clear messaging that users should call local emergency services (112 in Nigeria) when in immediate danger; TIMOVO does not itself dispatch emergency services.

## Abuse and privacy hardening

- Safety-report submissions have no evident database-level rate limit or duplicate-report throttle. Add abuse controls carefully, without blocking legitimate repeated reports about distinct incidents.
- Reports are private to the reporter and administrators; reported users do not have direct SELECT access to the report record. This protects reporter confidentiality, but TIMOVO needs a fair internal process for investigating and responding.
- Review text can contain sensitive allegations. Keep it private to trip participants and authorized administrators; do not publish comments publicly without moderation and a clear policy.
- The current driver details function chooses the most recently created vehicle record. Since vehicles do not yet have a verified/approved lifecycle, displayed vehicle details may not represent a separately verified vehicle. Resolve this alongside the vehicle-verification review.
- A report can be created for a booking in any state as long as the caller is a participant. This can be useful for post-trip reporting; establish retention and triage rules rather than restricting reports only to active trips.

## Required tests before release

1. Passenger A cannot view Passenger B's profile or notifications.
2. A passenger cannot change their own role to driver/admin.
3. A non-participant cannot call counterpart-profile, driver-details, review, or safety-report functions for another person's booking.
4. Driver phone/vehicle details are unavailable to unrelated users and unavailable after the active-trip window closes.
5. Only the passenger and assigned driver can submit reports for a booking; the server chooses the reported party.
6. Only administrators can read and review all safety reports.
7. One participant cannot review the same trip more than once; neither participant can review an incomplete/cancelled trip.
8. Abuse controls do not suppress urgent or legitimate reports.
9. Verify the real-world support process, emergency wording, response ownership, and staff coverage with drills before accepting public trips.

## Release decision

Profile-role protection, trip-participant authorization, confidential reporting, and one-review-per-participant-per-completed-trip are enforced server-side. However, passenger identity verification is not established by the reviewed schema, and the existence of report notifications does not prove an operational safety-response service. **Do not launch public rides until proportionate passenger verification and an accountable safety-response process are in place and tested.**

## Change record

Read-only review only. No production database, user profiles, safety reports, reviews, policies, functions, or deployments were modified.
