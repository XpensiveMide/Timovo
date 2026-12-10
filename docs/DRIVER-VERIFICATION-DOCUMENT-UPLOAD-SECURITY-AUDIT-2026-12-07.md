# Driver Verification Document Upload Security Audit — 2026-12-07

## Scope

Read-only review of the live Supabase Storage bucket configuration, Storage object RLS policies, driver document table policies, and the current development-branch upload code in `index.html`.

No bucket settings, policies, code, or production data were changed.

## Live configuration

The `driver-documents` bucket is private, which is correct for identity, licence, registration, and insurance documents. However, its live bucket settings currently have:

- `file_size_limit = NULL` (no bucket-level size cap configured)
- `allowed_mime_types = NULL` (no bucket-level MIME allowlist configured)

The frontend checks for PDF, JPEG, and PNG and rejects files above 10 MiB. This is a browser-side check and can be bypassed by a modified client or direct Storage API request. It is not a server-side enforcement boundary.

The public `profile-photos` bucket has a 5 MiB cap and JPEG/PNG/WebP allowlist; this demonstrates that bucket-level enforcement is available and already configured for another bucket.

## Current access policies

For `storage.objects` in `driver-documents`:

- INSERT: authenticated users may upload only when the first folder segment equals their own `auth.uid()`.
- SELECT: drivers may read objects in their own first-level folder.
- SELECT: administrators may read objects in the bucket through membership in `admin_users`.
- No driver UPDATE or DELETE policy was found for this bucket in the inspected policy set.

For `public.driver_verification_documents`:

- Drivers may insert a record only for themselves, with pending review state and reviewer fields empty.
- Drivers may view their own document records.
- Administrators may view all document records and update review decisions under the admin/reviewer checks.

These controls provide useful ownership separation. The object path and row record must continue to be cross-checked so a driver cannot attach another user's object path to their own document record.

## Frontend upload behavior

The development-branch `index.html` currently:
1. Allows `application/pdf`, `image/jpeg`, and `image/png`.
2. Rejects a file over 10 MiB in JavaScript.
3. Builds an object path using the authenticated user's ID and a random UUID.
4. Uploads with `upsert:false`.
5. Inserts the metadata row after upload.
6. Attempts to remove the uploaded object if metadata insertion fails.

This is a reasonable user experience and ordering, but it is not enough to enforce file limits against an untrusted client. The code derives the extension from the original filename rather than mapping it from a validated MIME/container pair. Browser-provided MIME metadata can be inaccurate or forged.

## Risks and gaps

1. **No Storage-enforced size limit:** a caller can bypass the 10 MiB JavaScript check and attempt much larger uploads, subject to platform/request limits.
2. **No Storage-enforced MIME allowlist:** a caller can bypass the frontend allowlist and upload unexpected content types.
3. **No file-content validation:** MIME labels and filename extensions do not prove the bytes are a genuine PDF/JPEG/PNG. No server-side file signature or malware scanning was identified in this review.
4. **Potential orphan objects:** if upload succeeds but the metadata insert fails and the compensating remove also fails, an unreferenced private object can remain. The current UI does not report or queue a cleanup retry for that second failure.
5. **No confirmed automated retention/cleanup:** this review did not establish a scheduled cleanup process for orphaned or superseded verification documents.

## Recommended remediation — not applied

1. Configure the private `driver-documents` bucket with a 10 MiB maximum and an explicit allowlist of `application/pdf`, `image/jpeg`, and `image/png`. Confirm the exact Supabase bucket-setting semantics in current documentation before applying.
2. Keep the existing authenticated first-folder-segment ownership rule and admin-only review access. Do not make the bucket public.
3. Add server-side validation for file size and accepted content signatures before treating a document as eligible for review. If malware scanning is not available on the free tier, document that limitation and use conservative file handling.
4. Map validated MIME/container types to canonical extensions rather than trusting the original filename.
5. Make the upload workflow recoverable: if metadata insert fails, record cleanup failure visibly and provide a safe retry/cleanup path. Do not expose service-role credentials in the browser.
6. Add tests for oversized uploads, disallowed MIME, spoofed extension, wrong user folder, duplicate upload, failed metadata insert, failed cleanup, owner reads, admin reads, and unrelated-user denial.
7. Verify actual bucket settings and Storage RLS after any change, then re-run Security Advisor.

## Status

**AUDIT ONLY — NOT FIXED.** The live bucket remains private, but has no bucket-level file-size or MIME restrictions. The 10 MiB/PDF-JPEG-PNG restriction currently exists only in frontend JavaScript. Do not treat driver document upload as fully hardened until server-side limits and validation are verified.


## Second live verification — 2026-12-07

A fresh read-only query reconfirmed the live bucket row:

- `driver-documents` is private (`public = false`).
- `file_size_limit` is NULL.
- `allowed_mime_types` is NULL.

The live Storage object policies were also re-read:

- Authenticated driver INSERT is constrained to the caller's first-level UUID folder.
- Driver SELECT is constrained to the caller's first-level UUID folder.
- Administrator SELECT is gated by membership in `admin_users`.
- No `driver-documents` UPDATE or DELETE object policy was present in the returned policy set.

The live `driver_verification_documents` table policies were re-read:

- Driver INSERT requires `driver_id = auth.uid()`, `review_status = 'pending'`, and null reviewer, review timestamp, and review note.
- Driver SELECT is restricted to the caller's own rows.
- Administrator SELECT is gated by `admin_users` membership.
- Administrator UPDATE requires admin membership and a self-attributed reviewer ID, non-null review timestamp, and status of approved or rejected.

### Additional data-integrity note

The INSERT policy does not itself prove that `object_path` begins with the same `driver_id` folder. Storage INSERT prevents a driver from creating a new object in another driver's folder, but a row-level path-to-owner consistency constraint or trusted server-side check would make the relationship explicit and prevent malformed or cross-linked metadata rows. This is a data-integrity hardening item, not evidence that the driver can read another driver's private object.

These checks were read-only. No policy, bucket setting, database row, or application code was modified.
