# TIMOVO cross-account RLS and table-privilege audit — 2026-12-07

Status: live read-only inspection; no production changes.

## Scope and method

Inspected live Postgres RLS policies, table-level grants, RLS flags, and relevant triggers for bookings, offers, driver records, vehicles, live locations, verification documents, notifications, trip messages, reviews, and safety reports.

This was a static policy/privilege review. It was not an authenticated two-account API penetration test: the available database inspection connection does not impersonate two real end-user JWT sessions. Do not describe this as proof that every IDOR path has been dynamically tested.

## Positive controls observed

- RLS is enabled on every inspected public table in this scope.
- Booking INSERT policy restricts the row to `auth.uid()`, pending status, and no assigned driver. A BEFORE INSERT validation trigger also runs.
- Booking SELECT policy exposes a customer's or assigned driver's own bookings; pending booking discovery for drivers is constrained by driver identity, approval, availability, matching city, and active service city.
- Driver-offer INSERT policy binds `driver_id` to `auth.uid()`; the BEFORE INSERT validation trigger provides additional server-side checks.
- Driver-offer SELECT is limited to the offer's driver or the customer who owns the referenced booking.
- Driver records are selected by the driver themself or an admin allow-list. Driver registration INSERT binds the new row to the caller and requires pending verification and offline state.
- Driver records have two BEFORE UPDATE protection triggers for sensitive fields and driver status. The current authenticated table grant inventory does not show direct UPDATE on `drivers`, so the UPDATE policy alone does not grant a client update capability.
- Vehicle INSERT and SELECT policies bind access to the owning driver. The inspected authenticated table grants show INSERT and SELECT, but no UPDATE grant.
- Driver verification document INSERT binds the document to the caller and forces pending review state with reviewer fields empty. Drivers can read only their own documents; admins can read all. UPDATE is guarded by an admin allow-list and requires approved/rejected state plus reviewer identity and timestamp.
- Trip-message INSERT requires sender identity and membership in the exact assigned active trip. SELECT requires exact trip participation.
- Trip reviews are visible to the reviewer, reviewee, and admins under separate policies.
- Safety reports are visible to the reporter and admins; submission is also validated by a participant-checking RPC.
- Notifications SELECT and UPDATE are limited to the user's own rows, with the update check preserving `user_id = auth.uid()`.

## Important least-privilege finding: authenticated TRUNCATE grants

The live authenticated role currently has table-level `TRUNCATE` on:

- `driver_locations`
- `driver_verification_documents`
- `notifications`
- `trip_messages`
- `trip_reviews`
- `trip_safety_reports`

It also has broader-than-obvious table grants on several of these tables, including DELETE/UPDATE/REFERENCES/TRIGGER. The policy inventory has no DELETE policy on verification documents, notifications, trip messages, trip reviews, or safety reports. The location table has a narrow own-driver DELETE policy.

**Why TRUNCATE matters:** PostgreSQL TRUNCATE is a table-level privilege and is not filtered by row-level security policies. RLS therefore does not neutralize a TRUNCATE grant. The ordinary Supabase REST client does not expose arbitrary SQL statements, so this inspection does not establish that a normal browser user can invoke TRUNCATE through PostgREST. Nevertheless, giving the general authenticated role TRUNCATE on user-data tables violates least privilege and increases impact if another SQL execution path or database vulnerability is ever exposed.

### Recommended remediation (not applied)

After checking actual client usage and function dependencies, prepare a reviewed migration to:

1. Revoke `TRUNCATE` from `authenticated` on all six tables above.
2. Revoke unused `REFERENCES` and `TRIGGER` grants from `authenticated` on these tables.
3. Revoke direct `DELETE` and `UPDATE` where the application does not explicitly require them; preserve only the minimum direct update needed for driver location refresh and notification read-state.
4. Keep document review and report/review moderation behind narrowly scoped server-side admin functions.
5. Preserve the existing trip-message, location, and notification user workflows. Do not revoke permissions blindly; first confirm frontend writes and function execution paths.
6. Test all affected flows with separate customer, driver, and admin accounts before production rollout.

Do not execute these grant changes until a trusted database backup and successful restore rehearsal exist.

## Additional policy observations

- `driver_locations` lets a driver SELECT their own location rows and lets the customer read the assigned driver's location only for the matching active booking. The write trigger validates location writes. Review retention and stale-row cleanup separately.
- `trip_messages` has no direct UPDATE policy; INSERT/SELECT are the intended app paths. Authenticated DELETE/TRUNCATE grants are not needed for ordinary chat behavior and should be removed after usage verification.
- `trip_reviews` and `trip_safety_reports` have no direct authenticated UPDATE/DELETE policies in the inspected policy set. Their authenticated TRUNCATE grants remain the more significant least-privilege issue.
- `notifications` has no INSERT policy for direct authenticated inserts, which is appropriate if notifications are created by trusted triggers/functions. Keep user-facing read and own-row read-state update paths.
- `driver_verification_documents` has no driver UPDATE/DELETE policy; document submission and admin review are the intended paths. Storage object policies and signed URL handling still need a separate audit.

## Dynamic tests still required

Run these using two independent customer accounts, two independent driver accounts, and an admin account in a test environment:

1. Customer A cannot read, update, cancel, or accept offers on Customer B's booking.
2. Driver A cannot create an offer as Driver B or read Driver B's private driver documents.
3. Driver A cannot write a location row attributed to Driver B or attach a location to another driver's active trip.
4. Customer A cannot read Customer B's trip messages, counterpart details, reviews, or safety reports.
5. A non-admin cannot review driver documents, change driver verification, review safety reports, or administer service cities.
6. A normal authenticated user cannot change another user's notification read state or create arbitrary notifications.
7. A user cannot bypass protected driver fields through direct table writes or crafted update payloads.
8. Confirm no client route requires the broad DELETE, TRUNCATE, REFERENCES, or TRIGGER grants.

Use only test accounts and test trips. Do not run destructive probes against production data.

## Release decision

This audit found useful ownership checks in the inspected RLS policies, but it did not perform dynamic multi-user penetration testing. The authenticated TRUNCATE grants are a concrete least-privilege hardening item.

No production grants, policies, triggers, data, Auth settings, or deployments were changed. The wider launch NO-GO remains in force pending backup/restore, payment correctness, vehicle approval enforcement, document validation, safety operations, and real-device testing.
