# TIMOVO data protection, database permissions, file storage, and recovery audit

**Date:** 2026-12-07  
**Scope:** Read-only inspection of current public-table grants, row-level security policies, Storage bucket settings and policies, and SECURITY DEFINER function configuration. This audit supplements the earlier backup/recovery inventory and does not constitute a penetration test or a completed backup.  
**Change status:** Documentation only. No user records, files, secrets, database settings, policies, privileges, or production resources were changed.

## Executive assessment

**TIMOVO has important privacy protections in place, including owner/participant RLS policies and a private driver-document bucket. However, the platform still has meaningful data-loss and over-permission risks. The highest priorities are a verified backup-and-restore process, least-privilege database grants, stricter driver-document upload validation, and evidence-preserving retention.**

## Verified protections

### Row-level security and data ownership
The current policy inventory shows RLS policies for the inspected public application tables:
- Profiles: users can read and update their own profile.
- Bookings: customers and assigned drivers can view their bookings; eligible local drivers can see pending bookings; customers can create only their own pending, unassigned bookings.
- Driver offers: drivers see their own offers; customers see offers for their own bookings.
- Driver locations: drivers see their own locations; the matching passenger sees the assigned driver's location only during accepted, arrived, or in-progress trips.
- Notifications: users read and update their own notifications.
- Trip messages: only booking participants can read; sending is limited to participants on active assigned trips.
- Payment attempts: payer-only read policy.
- Driver verification documents: driver sees own documents; admins can review and view all.
- Vehicles: driver-only access to their own rows.
- Safety reports and reviews have reporter/reviewee/admin-specific read policies.

### Private and public storage buckets
Current bucket settings:
- `driver-documents`: private; no configured maximum file size and no MIME allowlist.
- `profile-photos`: public; 5 MiB maximum; JPEG, PNG and WebP allowlist.

Storage policies:
- Driver documents: authenticated driver can upload and view objects in their own user-ID folder; admins can view driver documents. No driver update/delete object policy was found in the current policy inventory.
- Profile photos: public read; authenticated users can upload, update and delete only objects in their own user-ID folder.

A private bucket protects ordinary object reads, but does not validate that a file is a genuine identity document or safe to process. A MIME declaration supplied by a client is not proof of file contents.

### SECURITY DEFINER functions
The inspected SECURITY DEFINER functions have explicit function-level search_path settings; most use an empty search_path and the trigger/utility functions use pg_catalog. This is a valuable hardening measure. Each privileged function still requires individual review of authorization checks, fully qualified object references, execute grants, and input validation.

## Findings and required safeguards

### P0 — Backups and restore are not proven
The earlier recovery inventory found no verified database dump, Storage object-byte backup, offsite copy, or successful restore test. The project is on the Supabase Free tier; do not assume automatic daily backups are available.

**Risk:** accidental deletion, compromised credentials, failed migration, provider incident, or destructive deployment could cause unrecoverable loss of customer accounts, trip history, driver documents, or operational records.

**Required control:** use the documented free-tier backup runbook from a trusted computer. Export database schema/data and Storage object bytes, include migration/configuration provenance, generate checksums, encrypt the archive, keep an independent offsite copy, and restore into a disposable project. Record recovery time and recovery point achieved. A written runbook is not a completed backup.

### P0 — Authenticated table-level privileges are broader than the intended row-level actions
The current grants inventory shows authenticated table-level privileges including UPDATE/DELETE/TRUNCATE-related grants on several sensitive tables, including driver locations, verification documents, notifications, trip messages, trip reviews, and safety reports. RLS policies restrict row operations, but RLS does not act as a row-level guard for TRUNCATE. The grants are not grantable, but they are still broader than a minimal application permission model.

The public schema default privileges also require attention: the earlier ACL inventory showed broad default grants for anon/authenticated on future objects. New tables/functions may inherit excessive access if not explicitly secured.

**Risk:** a future table or policy mistake can expose data or enable destructive operations. TRUNCATE is especially important because it is not filtered by row-level policies.

**Required control:** inventory actual role grants and default ACLs, then adopt least privilege. Revoke unnecessary TRUNCATE and other unused privileges from client roles; grant only required table/column actions. Establish secure default privileges for future tables, sequences, and functions. Test all changes against a disposable clone first and preserve the application's required workflows.

### P0 — Driver identity documents have no storage size or MIME restrictions
The private driver-document bucket currently has null file-size limit and null allowed MIME types. This is less restrictive than the profile-photo bucket.

**Risk:** oversized files can increase storage/bandwidth costs; arbitrary file types can create malware, parser, or moderation risks. Privacy exposure also increases if documents are retained indefinitely.

**Required control:** enforce small, documented maximum sizes and a strict allowlist of required formats at Storage and application/server boundaries. Verify actual file signatures, not only browser MIME labels. Consider image/PDF processing in a quarantined workflow, malware scanning where feasible, safe preview generation, and restricted short-lived admin access. Do not make identity documents public.

### P1 — Public profile-photo objects need deliberate privacy expectations
The profile-photo bucket is intentionally public. That means anyone who obtains an object URL can view the photo; owner-only upload/update/delete policies do not make reads private.

**Required control:** tell users profile photos are public, prohibit sensitive documents in this bucket, and use private storage for any content not intended for public viewing. Test that changing/deleting a profile does not leave unexpected orphaned public objects.

### P1 — Private document deletion and retention lifecycle is unclear
No driver delete policy was found for private document objects, and prior audits did not verify a documented retention schedule, account deletion workflow, or legal-hold process.

**Risk:** old identity documents may remain longer than necessary, while users and support staff lack a clear deletion/retention process. Deleting database metadata alone may leave Storage objects behind.

**Required control:** define retention periods for rejected, expired, withdrawn, and approved documents; document legal holds and access logs; implement an audited deletion/expiry workflow that removes both object bytes and related metadata only when permitted. Never delete evidence required for an active safety or legal review.

### P1 — Sensitive operational records need immutable audit and retention controls
Earlier audits identified cascade-delete risks for trip messages, reviews, reports, and notifications, and no complete immutable admin action log was verified.

**Required control:** preserve evidence through soft deletion or append-only audit records, define lawful retention and access review, record privileged admin actions, and prevent routine users or a single compromised account from erasing evidence.

### P1 — Storage object path policy must remain aligned with database identity
Current document and photo policies use the first folder segment as the authenticated user's ID. This is a useful ownership boundary, but every upload/update/delete route must preserve that path convention and must not permit arbitrary bucket/path changes through a trusted server function.

**Required control:** test cross-user path traversal, object replacement, duplicate filenames, content-type spoofing, and signed URL expiry with separate staging accounts.

## Required verification tests

1. Anonymous user cannot read private driver documents or private application records.
2. Customer A cannot read or modify customer B's booking, payment attempt, message, location, or notification.
3. Driver A cannot read Driver B's identity documents, vehicle records, or location.
4. Non-admin cannot read driver verification documents or safety reports belonging to others.
5. A normal authenticated user cannot TRUNCATE sensitive tables or execute privileged admin RPCs.
6. A driver cannot upload oversized, disallowed, spoofed, or malformed identity files.
7. A driver cannot upload into another user's folder or change another user's objects.
8. Public profile photos are visible as intended, while private documents remain inaccessible without authorization.
9. Signed document links expire and cannot be reused beyond their expiry.
10. A complete database and Storage backup restores successfully into an isolated environment.
11. Checksums match for exported and restored objects.
12. A migration failure can be recovered without losing existing accounts, bookings, messages, or verification records.
13. Retention and legal-hold workflows preserve safety evidence while removing expired personal data.
14. Privileged actions are attributable to a named admin and recorded in an append-only audit trail.

## Safe implementation order

1. Complete and test a full database plus Storage backup/restore before any destructive change.
2. Recover authoritative migration history and schema provenance.
3. Review/restrict client table, sequence, function and default privileges in staging.
4. Add driver-document size/type restrictions and server-side content validation.
5. Define privacy notice, retention periods, legal holds, and account deletion lifecycle.
6. Implement immutable admin/security audit events and evidence-preserving deletion.
7. Test RLS, Storage path isolation, signed URLs, and destructive privileges with separate test accounts.
8. Re-run the complete permission inventory after every migration.
9. Obtain explicit approval before production permission changes, schema migrations, or deployment.

## Explicit non-changes

- No user data, private documents, file bytes, GPS locations, passwords, tokens, or payment records were accessed.
- No table grants, default privileges, RLS policies, Storage settings, or SECURITY DEFINER functions were changed.
- No backup or restore was executed in this audit.
- No production deployment or launch occurred.

## Release gate

**Do not treat TIMOVO's data recovery as complete until an encrypted database-and-Storage backup has been restored successfully in isolation. Do not permit public-scale driver onboarding until document upload limits, least-privilege grants, evidence retention, and cross-account access tests have passed.**