# Trip Messaging, Safety Reports, Reviews, and Notification Security Audit — 2026-12-07

**Status: live read-only audit and remediation recommendations. No production changes were made.**

## Executive summary

The live database has useful participant and ownership RLS policies, and server-side RPCs for submitting trip reviews and safety reports. However, the authenticated role currently has broad table-level privileges on these tables, including UPDATE, DELETE and TRUNCATE, while the visible RLS policies are much narrower. RLS does not govern TRUNCATE. Ordinary PostgREST exposure of TRUNCATE is not established by this audit, so this is recorded as an excessive-privilege hardening issue—not as proof that an unauthenticated or ordinary app user can truncate data.

The notification UPDATE policy checks ownership of the row but does not restrict which columns can be updated. If the authenticated role's broad UPDATE grant is used through an exposed table API, the user may be able to alter more than the intended read marker on their own notification. Restricting column privileges is recommended.

## Live facts verified

### Trip messages

- `trip_messages` contains `id`, `booking_id`, `sender_id`, `body`, and `created_at`.
- INSERT policy requires `sender_id = auth.uid()` and an assigned booking participant (customer or assigned driver), with a non-null driver and booking status in `accepted`, `arrived`, or `in_progress`.
- SELECT policy permits the booking's customer or assigned driver to read messages. It does not require the booking to remain active, allowing participants to read historical conversation after the trip ends.
- No UPDATE or DELETE RLS policy was present in the inspected policy result.
- The authenticated role nevertheless has table-level INSERT, SELECT, UPDATE, DELETE, TRUNCATE, REFERENCES and TRIGGER privileges in the live grant inventory. The RLS policies remain the row-level filter for supported operations, but excessive grants should be removed.

### Notifications

- `notifications` stores `user_id`, optional `booking_id`, `notification_type`, `title`, `body`, `read_at`, and `created_at`.
- SELECT policy restricts reads to `user_id = auth.uid()`.
- UPDATE policy checks that the old and new row belongs to the authenticated user.
- The policy does not restrict the UPDATE to `read_at`; the authenticated role has table-level UPDATE and other broad privileges.
- There is no visible authenticated INSERT policy in the inspected policy result. Notification creation is performed by database trigger functions and privileged server-side functions.
- The authenticated role has broad table-level INSERT, UPDATE, DELETE and TRUNCATE privileges in the live grant inventory.

### Trip reviews

- `submit_trip_review(p_booking_id, p_rating, p_comment)` is SECURITY DEFINER and checks authentication, completed booking status, participant identity, 1–5 rating, comment length up to 1,000 characters, and one review per participant/booking via a unique-violation handler.
- The function inserts the review and a trigger notifies the reviewee.
- RLS SELECT policies allow the reviewer to see their own reviews, the reviewee to see received reviews, and admins to see reviews.
- No authenticated INSERT/UPDATE/DELETE RLS policy appeared in the inspected policy result; the intended insert path is the RPC.
- The authenticated role has broad table-level INSERT, UPDATE, DELETE and TRUNCATE privileges in the live grant inventory. This should be reduced to the minimum needed for SELECT, with review writes exclusively through the validated RPC.

### Trip safety reports

- `submit_trip_safety_report(p_booking_id, p_category, p_description)` is SECURITY DEFINER. It checks authentication, allowed categories, description length 10–2,000 characters, booking existence and that the reporter is the passenger or assigned driver.
- It records the other trip participant as the reported user and creates notifications for the reporter and all admin users.
- It currently does not require the booking to be active or completed. This can be appropriate for delayed reporting of incidents, but the allowed reporting window should be explicitly decided and documented.
- RLS SELECT policies allow the reporter to see their own reports and admins to see reports.
- Admin review is performed through `admin_review_trip_safety_report`, which checks admin membership, validates status and note length, updates review fields and notifies the reporter.
- The authenticated role has broad table-level INSERT, UPDATE, DELETE and TRUNCATE privileges despite the narrow visible RLS policies. Report creation/review should remain on the validated RPC paths.

## Priority remediation

### P0 — Reduce direct table privileges

- Revoke unnecessary table-level privileges from `anon` and `authenticated` on `trip_messages`, `trip_reviews`, `trip_safety_reports`, and `notifications`.
- Do not grant TRUNCATE, TRIGGER, REFERENCES or DELETE to ordinary authenticated app users on these operational records.
- For trip messages, grant only the exact SELECT and INSERT capabilities needed by the client; no direct UPDATE/DELETE unless a separately designed edit/delete feature exists.
- For trip reviews, use the validated submission RPC for writes; grant SELECT only where needed.
- For safety reports, use the submission and admin-review RPCs; do not allow clients to update status, reported user, admin notes, reviewer, or timestamps directly.
- For notifications, grant SELECT and a narrowly scoped UPDATE on `read_at` only. Consider an RPC for marking notifications read if column-level grants are awkward for the client.
- Review function EXECUTE grants separately; SECURITY DEFINER functions must authenticate internally and use a safe fixed search_path.

### P1 — Strengthen validation and abuse controls

- Add request rate limits for repeated safety reports and reviews, with clear abuse/duplicate handling.
- Decide and document whether users may submit a safety report after a completed or cancelled booking, and for how long. Preserve delayed reporting for legitimate incidents.
- Add explicit review uniqueness and rating constraints at the database level, not only in RPC code.
- Consider review moderation/visibility rules for abusive content and personal information.
- Validate notification content length and restrict all writes to trusted trigger/RPC paths.
- Add a durable incident workflow with severity, owner, escalation timestamps, and resolution evidence; do not place sensitive incident details in push notification text.

### P2 — Data lifecycle and user experience

- Define retention periods for trip messages, reviews, safety reports, notifications, and location data.
- Preserve incident evidence under a documented legal/safety hold when necessary.
- Allow users to mark notifications read without changing title, body, recipient, type, or creation timestamp.
- Ensure notification read state syncs across devices and remains correct after reconnect.
- Ensure historical trip messages remain accessible only to the original participants and authorized support/admin roles.

## Required tests

- Passenger and assigned driver can read only their own booking's messages.
- A non-participant cannot read or insert trip messages.
- A stale client cannot send messages after the booking becomes terminal.
- Historical messages remain readable to the two original participants after completion/cancellation.
- Authenticated users cannot edit or delete message content unless a deliberate feature is introduced.
- A user can mark their own notification read, but cannot change its title, body, recipient, type, or timestamp.
- A user cannot read, mark read, or delete another user's notifications.
- Reviews can only be submitted for completed trips by the two participants, once per participant.
- Safety reports can only be filed by booking participants; category and description limits are enforced.
- Only admins can review safety reports or set admin notes.
- Direct REST attempts against protected tables fail for all revoked operations.
- Verify actual PostgREST behaviour after privilege changes; do not infer API exposure solely from SQL grants.
- Run concurrency and rate-limit tests for duplicate review/report submissions.
- Verify SECURITY DEFINER function EXECUTE grants and safe search_path settings.

## Deployment safeguards

- First recover exact migration provenance and prove a complete database and Storage backup can be restored.
- Apply privilege changes in staging and test the exact Supabase client operations used by the app.
- Audit all frontend direct table operations before revoking privileges; replace any legitimate write path with a narrowly scoped RPC.
- Deploy least-privilege grants before enabling any new feature that depends on these tables.
- Keep changes additive and reversible; do not remove historical records as part of privilege hardening.

## Explicit non-claims

- This is a live audit, not a deployed fix.
- Broad SQL grants do not alone prove a working end-user exploit through the app's exposed API.
- No production grants, RLS policies, functions, triggers, frontend code, or data were changed.
- Public launch remains blocked by the consolidated readiness gates, including verified backup/restore, payment integrity, vehicle approval, operational safety, and real-device testing.
