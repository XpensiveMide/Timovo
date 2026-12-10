# TIMOVO customer and driver privacy, location, messaging, and data-lifecycle audit

**Date:** 2026-12-07  
**Scope:** Read-only review of live Supabase RLS and Storage policies/bucket settings, plus the feature-branch browser code for profile loading, trip chat, and driver location sharing.  
**Change status:** Documentation only. No customer or driver data was read from application rows, no files were opened, no locations were accessed, and no database or Storage setting was changed.

## Executive assessment

**Some important privacy boundaries are already present, especially participant-scoped trip chat, active-trip location visibility, private driver-document storage, and owner-only profile reads. However, location and identity-data lifecycle controls need improvement before public scale.** The most important concerns are retention/cleanup guarantees, sensitive document upload constraints, public profile-photo exposure, and message access continuing after a trip has ended.

## Controls verified

### Profiles
- Authenticated profile SELECT and UPDATE policies are restricted to the row whose ID equals `auth.uid()`.
- The client loads the signed-in user's own name, phone, and avatar URL.
- The profile-photo bucket is public, limited to JPEG/PNG/WebP and 5 MiB; public object reads are allowed. Upload/update/delete policies restrict the first folder segment to the signed-in user's ID.

**Meaning:** profile records are not generally readable through the inspected RLS policy, but any uploaded profile photo is intentionally public. Users should be told not to upload identity documents, private addresses, or other sensitive images as profile photos.

### Driver identity documents
- The `driver-documents` bucket is private.
- Drivers can upload/read objects only under their own user-ID folder; admins can read objects in that bucket.
- Driver document rows can be read by their owner and admins.
- The client creates a five-minute signed URL for an admin to view a document.
- **Verified gap:** the private bucket currently has no configured maximum file size or MIME allowlist.

**Required control:** enforce size, MIME, extension, file-signature/content validation and malware scanning where feasible. Use a narrow upload policy and server-side validation. Never trust browser-provided MIME alone. Keep documents private and log every staff view/download.

### Live location
- Customers can read a driver's location only when the matching booking assigns that driver to that customer and the trip status is accepted, arrived, or in progress.
- Drivers can read their own location rows.
- Driver location INSERT/UPDATE/DELETE policies restrict the driver ID to the signed-in driver.
- The browser requests location permission, writes updates at approximately five-second intervals, and tells drivers to keep the page open.
- The browser removes a trip's location row when the driver stops sharing. It also attempts to clear stale rows when the driver dashboard reloads and when the browser geolocation watch fails.

**Limitations and risks:**
- Browser geolocation is not guaranteed to continue in the background or after the app/browser is closed.
- The cleanup logic is client-driven. If the device closes, loses connectivity, or the driver never reloads the dashboard, old coordinates may remain stored.
- The customer SELECT policy stops exposing the row once the booking leaves the active statuses, but that is access revocation, not deletion.
- No automatic database retention/expiry mechanism was found in the reviewed schema.
- Driver location INSERT/UPDATE RLS checks the driver identity but does not itself verify that the referenced booking is currently assigned to that driver and active. The read policy still requires the booking match, so this is not proof of a customer location disclosure; it is an integrity-hardening opportunity.

**Required control:** move location writes behind a narrow server-side operation that verifies the active assigned trip; add server-enforced expiry/cleanup independent of the driver's browser; store only the precision and duration needed; stop sharing immediately on trip completion, cancellation, safety exit, reassignment, or driver logout. Display last-updated time and clearly mark stale data as stale. Never imply background tracking is guaranteed.

### Trip messages
- Authenticated users can read messages when they are the customer or assigned driver on the referenced booking.
- Sending requires the sender to be the signed-in user, a participant in the booking, a non-null assigned driver, and an active trip status (accepted, arrived, in progress).
- The client displays the most recent 50 messages and only displays the composer while the trip is active.

**Verified gap:** the SELECT policy checks participation but not booking status. A former trip participant can continue reading the chat history after the trip ends, while the send policy stops new messages. This may be a deliberate support/evidence feature, but the retention and access rule is not documented or time-bounded in the inspected policy.

**Required control:** explicitly decide whether chat remains available after completion for receipts/disputes. If retained, define a retention period and restrict access to participants plus separately authorized case reviewers; record any staff access. If access should end after a short post-trip window, enforce that in RLS/server logic, not just in the UI. Preserve evidence under a documented legal/safety hold where necessary.

### Notifications
- Users can read and mark as read only their own notification rows.
- The inspected policy does not grant users access to other users' notification rows.

## P0/P1 privacy gaps

### P0 — Private driver-document uploads lack bucket-level limits
The private bucket has no size limit or MIME allowlist. A malicious or compromised account could attempt oversized or unexpected uploads, creating storage cost, abuse, or unsafe-file handling risks.

### P0 — Location retention depends on the browser
A browser-only cleanup path is not sufficient for a safety-sensitive location service. The database needs independent expiry and cleanup, with a strict rule for trip end, cancellation, reassignment, safety exit, and abandoned sessions.

### P1 — Location writes need server-side trip validation
RLS currently checks ownership of the driver ID, but not the active assignment in the INSERT/UPDATE check itself. A narrowly scoped RPC should verify the booking belongs to the authenticated driver and remains in an allowed active state before accepting coordinates.

### P1 — Post-trip chat access is indefinite in the inspected policy
Read access remains available to both booking participants without a status/time boundary. Decide and enforce the intended support/evidence window.

### P1 — Public profile photos need clear consent and safe defaults
The profile-photo bucket is public by design. Make that explicit in upload UX, prevent sensitive document uploads, strip EXIF metadata (especially GPS), and use a deliberate remove/replace flow. Consider private originals and sanitized public derivatives.

### P1 — Account deletion, suspension, and retention policy are not proven
This audit did not find or verify a complete account deletion workflow, data export, retention schedule, legal hold, or a safe process for handling messages, reports, documents, and financial records after suspension/deletion. Do not cascade-delete safety/payment evidence without a retention/legal review.

## Required privacy test plan

1. Unauthenticated user attempts to read profile rows, trip messages, locations, notifications, and driver documents.
2. Customer A attempts to read Customer B's profile, messages, notifications, and trip location.
3. Customer reads location before driver assignment, after cancellation, after completion, and after safety exit.
4. Driver attempts to write location for another driver's booking and for an inactive/unassigned booking.
5. Driver closes the browser mid-trip; server-side expiry stops the location from being presented as live.
6. Old location rows expire even if the driver never returns to the dashboard.
7. Former trip participants read chat after completion according to the explicitly approved retention window.
8. Driver attempts to upload an oversized file, spoofed MIME, executable, or unsupported file type.
9. Public profile photo URL is tested without authentication; EXIF/GPS metadata is absent from the public derivative.
10. Suspended user cannot continue new trip messaging or location sharing.
11. Account deletion request preserves only legally required financial/safety evidence and removes or anonymizes other data according to policy.
12. Admin document access is logged; expired signed URLs stop working.

## Safe implementation order

1. Complete and test database plus Storage backups before changing retention or access policies.
2. Recover exact migration history; do not infer migration SQL from the current schema.
3. Decide and document data-retention windows for location, chat, profile photos, verification documents, safety reports, and financial records.
4. Add server-side location write validation and independent expiry/cleanup.
5. Configure private document bucket size/MIME limits and server-side content validation.
6. Decide and enforce post-trip chat access window and case-review exceptions.
7. Add public-photo EXIF stripping and clear disclosure in the upload flow.
8. Build and test account export/deletion/suspension flows with legal and evidence holds.
9. Run the privacy test plan in staging with separate customer, driver, and admin accounts.
10. Obtain explicit approval before any production migration or Storage policy change.

## Explicit non-changes

- No live customer or driver records were queried.
- No coordinates, profile photos, messages, notifications, or identity documents were opened.
- No signed document URL was created.
- No account was suspended, deleted, exported, or modified.
- No database policy, table, bucket, Storage object, retention job, or production setting was changed.
- No deployment or launch occurred.

## Release gate

**Do not enable public-scale location sharing or broad driver onboarding until location expiry is server-enforced, private document uploads are constrained, and the intended post-trip message and account-data retention rules are implemented and tested.**