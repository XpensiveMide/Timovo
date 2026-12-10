# TIMOVO Storage, Private Document and Profile Photo Security Review — 2026-12-09

## Executive summary
Read-only inspection of Storage bucket configuration, `storage.objects` RLS policies, driver verification-document table policies and constraints, and the current feature-branch `index.html` upload/review flows.

Confirmed:
- `driver-documents` is private.
- Drivers can upload and read only objects whose first folder segment equals their authenticated user ID.
- Admins can read driver documents only when their user ID exists in `public.admin_users`.
- Admin UI requests a 300-second signed URL to open a private document.
- Driver verification metadata is restricted to the driver's own submissions; admin review requires admin membership and records reviewer/time/status.
- `profile-photos` is public, restricted to JPEG/PNG/WebP and 5 MiB at the bucket level; users can upload/update/delete only under their own user-ID folder.
- The website additionally checks profile photo type and size and uses random UUID object names.

Issues:
- `driver-documents` has no bucket-level file-size limit or MIME-type allow-list. The 10 MiB/PDF/JPEG/PNG checks exist only in browser JavaScript and can be bypassed by a direct Storage API request.
- No DELETE policy exists for `driver-documents`. The current upload flow attempts to remove an uploaded object if the metadata insert fails; that cleanup request is likely denied by Storage RLS, leaving an orphaned private file. This was inferred from the policy set; no upload was attempted.
- The UI currently has no driver self-service replace/delete path for an incorrect or superseded verification document. This may be intentional evidence retention, but needs an explicit product and retention policy.
- Public profile photos are publicly retrievable by anyone with the object URL. This is expected for a public avatar bucket, but users must be told not to upload identity documents or sensitive images there.

No Storage objects or user records were listed or downloaded.

## 1. Bucket configuration

### `driver-documents`
- Private bucket.
- No bucket-level file-size limit.
- No bucket-level MIME-type allow-list.
- Created 2026-11-24.
- Intended for identity, driver's licence, vehicle registration and insurance evidence.

### `profile-photos`
- Public bucket.
- 5 MiB maximum file size.
- Allowed MIME types: `image/jpeg`, `image/png`, `image/webp`.
- Public retrieval is enabled by design.

Supabase's current Storage documentation explains that private buckets enforce RLS for downloads and other object operations. Public buckets bypass access control for retrieval, although upload/update/delete still require appropriate policies.

## 2. Storage RLS policies

### Private driver documents
- INSERT: authenticated user may upload only when `bucket_id = 'driver-documents'` and the first folder segment equals `auth.uid()`.
- SELECT: driver may read own folder.
- SELECT: administrator may read the bucket when their ID is present in `admin_users`.
- No UPDATE policy found.
- No DELETE policy found.
- No anonymous policy found.

This is a good owner-folder boundary for ordinary API access. The admin read policy is tied to the same admin allow-list used elsewhere in TIMOVO.

### Public profile photos
- SELECT: public access to objects in `profile-photos`.
- INSERT: authenticated user only under their own user-ID folder.
- UPDATE: authenticated user can update only their own folder and the resulting object must remain in that folder.
- DELETE: authenticated user can delete only their own folder.

The public bucket is suitable only for photos intended to be public. It must never contain driver's licences, identity documents, private contact evidence or other sensitive material.

## 3. Current frontend upload and review behavior

Feature-branch `index.html` inspection:

### Profile photo
- Browser accepts JPEG, PNG or WebP.
- Browser rejects files over 5 MiB.
- Upload path is `<auth-user-id>/<random-uuid>.<extension>`.
- Upload uses `upsert:false`.
- App stores a public URL in the profile for display.

Bucket-level restrictions mirror the browser checks, which is good defense-in-depth. The public URL is intentionally not private.

### Driver verification document
- Browser accepts PDF, JPEG or PNG.
- Browser rejects files over 10 MiB.
- Upload path is `<auth-user-id>/<random-uuid>.<filename-extension>`.
- Upload sends the browser-provided MIME type and `upsert:false`.
- After upload, the app inserts a row into `driver_verification_documents`.
- If the metadata insert fails, the app attempts to remove the uploaded object.
- Admin UI creates a signed URL for 300 seconds (five minutes) to view a document.

The browser-side 10 MiB/MIME check is not an enforceable security boundary. A caller can invoke the Storage API directly, so equivalent limits should be enforced at the bucket level. The extension is taken from the supplied filename; it should be normalized from the validated MIME type rather than trusted as supplied.

## 4. Driver verification metadata table

Inspected constraints:
- `document_type` limited to identity, drivers_license, vehicle_registration, insurance.
- `review_status` limited to pending, approved, rejected.
- `object_path` must begin with the driver's own UUID folder.
- `object_path` is unique.
- `driver_id` references `drivers(id)`.
- `reviewed_by` references `auth.users(id)`.

RLS:
- Driver INSERT only for their own `driver_id`, with pending status and null review metadata.
- Driver SELECT only own records.
- Admin SELECT all records.
- Admin UPDATE only; updated row must record current admin, a review timestamp and approved/rejected status.
- No direct driver UPDATE or DELETE policy found.

These checks provide useful separation between driver submission and administrator review.

## 5. Prioritized remediation proposal — do not apply to production yet

1. Complete full database, Auth and Storage backups and verify an isolated restore.
2. In an isolated project, set bucket-level restrictions for `driver-documents`: maximum size 10 MiB and allowed MIME types PDF, JPEG and PNG. Confirm the existing file types and all current uploads before enforcing.
3. Keep the bucket private and retain owner-folder and admin allow-list policies.
4. Normalize the stored file extension from the validated MIME type, not from an arbitrary filename suffix.
5. Resolve failed metadata insert cleanup safely. Options include a narrowly scoped server-side cleanup operation or a carefully constrained driver-owned DELETE policy for only unreferenced pending uploads. Do not add broad DELETE access.
6. Define whether drivers may replace rejected documents. If yes, implement a controlled replacement flow that preserves review history and avoids deleting evidence under active review.
7. Define retention/deletion policy for rejected, expired and superseded identity documents, including access logs and staff access rules.
8. Keep profile photos public only if that is the intended product behavior; clearly label them as public and never reuse that bucket for verification evidence.
9. Test with synthetic accounts: own-folder upload/download, cross-user upload/read denial, non-admin read denial, admin signed URL, expired URL, disallowed MIME, oversize file, path traversal attempts, duplicate path, metadata insert failure cleanup and public-avatar retrieval.
10. Apply changes only after isolated test evidence, backup/restore proof, rollback plan and explicit owner approval.

## 6. Limits of this review
- No object names, object metadata, file bytes, driver documents, profile photos or personal records were enumerated or downloaded.
- No Storage upload, download, signed URL, delete or cross-user access attempt was made.
- RLS metadata and bucket settings were inspected read-only.
- The frontend review used the feature branch source, not a live browser session.
- The inferred orphan-cleanup failure follows from the absence of a driver-document DELETE policy; it was not tested.

## No-change statement
No bucket settings, object records, RLS policies, table rows, accounts, secrets, Edge Functions, deployments, infrastructure or application code were changed. No backup or restore was executed.
