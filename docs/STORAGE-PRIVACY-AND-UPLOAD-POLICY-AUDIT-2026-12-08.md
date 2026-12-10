# TIMOVO — Storage privacy and upload-policy audit

**Date:** 8 December 2026  
**Project:** `xgtqeoeuxlvqwyqyolki`  
**Repository:** `XpensiveMide/Timovo`  
**Branch inspected:** `feature/timovo-live-trip-map`  
**Scope:** Read-only review of live Storage bucket configuration, `storage.objects` RLS policies, relevant driver-document table policies, and frontend upload behavior.  
**Change status:** No Storage objects, buckets, policies, database rows, settings or deployments were changed.

## Executive summary

The main privacy boundary is correctly present: `driver-documents` is a private bucket, and the live object policies allow a driver to upload/read within their own user-ID folder and allow an authenticated admin to read driver documents. Profile photos are intentionally public.

However, the driver-document bucket has no server-enforced file-size limit or MIME allow-list. The frontend checks PDF/JPEG/PNG and 10 MB, but a browser-side check is not a security boundary. There is also a cleanup mismatch: the frontend tries to remove an uploaded file if inserting its metadata row fails, but the live Storage policies provide no driver-document DELETE policy. That cleanup attempt is therefore not authorized for an ordinary driver and may leave an orphaned private file.

**Status: privacy boundary is broadly sound, but upload hardening and orphan cleanup need repair before public driver onboarding.** No policy was changed during this audit.

## 1. Live buckets and object inventory

| Bucket | Public? | Object count at audit | Size limit | MIME allow-list |
|---|---:|---:|---:|---|
| `driver-documents` | No | 0 | None | None |
| `profile-photos` | Yes | 1 | 5 MiB | JPEG, PNG, WebP |

The object count is a read-only catalogue count, not a byte-level backup. No object contents were opened or downloaded.

## 2. Driver-document Storage policies

Live `storage.objects` RLS is enabled (not forced). The observed policies are:

- **INSERT:** authenticated driver can upload only when bucket is `driver-documents` and the first path segment equals their `auth.uid()`.
- **SELECT:** driver can read objects in their own first-level user-ID folder.
- **SELECT:** authenticated admin can read objects in `driver-documents`, based on membership in `admin_users`.
- **No UPDATE policy** was found for this bucket.
- **No DELETE policy** was found for this bucket.

No anonymous SELECT policy exists for driver documents. The private bucket setting plus these object policies prevents ordinary public access. Admin access is scoped to the admin allow-list.

### Findings

**Positive:** a driver cannot use the observed policy to list/read another driver's folder. Admin document access is restricted to authenticated admin membership. No public access was found for this bucket.

**P1 — missing server-side upload constraints:** the bucket currently has no maximum file size and no MIME allow-list. The frontend accepts only `application/pdf`, `image/jpeg`, and `image/png` up to 10 MiB, but a caller can bypass frontend validation and use the Storage API directly. Configure the bucket with an appropriate maximum and allowed MIME types after confirming actual accepted documents and migration/backup readiness.

**P1 — failed metadata insert can leave an orphan:** after upload, the frontend inserts a row into `driver_verification_documents`. If that insert fails, it calls Storage `remove([path])`. The current driver-document object policies have no DELETE permission, so this cleanup is not authorized for the driver. The frontend ignores the cleanup error. A private orphan can remain in Storage without a corresponding verification record.

**P2 — path/record consistency:** Storage upload policy checks that the first path segment is the caller's user ID. The separate `driver_verification_documents` INSERT policy checks `driver_id = auth.uid()` and pending review fields. The reviewed policy does not itself prove that the inserted row's `object_path` first segment matches `driver_id`. Add a database-side consistency check or a narrow upload-registration RPC that verifies the exact object path and caller before recording metadata.

**P2 — no driver deletion workflow:** absence of a DELETE policy is a useful default for preserving evidence, but it means users cannot remove mistakenly uploaded sensitive files themselves. Do not add broad driver delete access. Provide a controlled correction/replacement process with audit history and a narrowly scoped server-side cleanup path for unreferenced uploads.

## 3. Driver verification metadata table

Observed RLS policies on `public.driver_verification_documents`:

- Drivers INSERT only their own pending records, with reviewer fields unset.
- Drivers SELECT only their own records.
- Admins SELECT all records.
- Admin UPDATE requires admin membership and requires reviewer identity/time and approved/rejected status.

This supports the intended review boundary. However, the path-to-owner consistency gap described above remains, and the existing admin review model should be supplemented by append-only review history in a future repair.

## 4. Profile-photo Storage policies

The `profile-photos` bucket is public by configuration and has a public SELECT policy scoped to that bucket. Authenticated users can INSERT, UPDATE and DELETE only under their own first-level user-ID folder.

The frontend also checks JPEG/PNG/WebP and a 5 MiB limit. The bucket enforces the same maximum and MIME allow-list, which is good.

Because the bucket is public, uploaded images and their public URLs should be treated as public content. Do not put identity documents, vehicle papers, phone screenshots or other private material in this bucket.

Potential operational issue: the frontend creates a new UUID filename on each upload. Old profile-photo objects may accumulate unless the application explicitly removes/retires them after a successful profile update. Do not automatically delete old objects until the currently referenced profile URL and historical references have been checked.

## 5. Storage table grants

The catalogue reports table-level grants for `anon` and `authenticated` on `storage.objects`, while row-level policies constrain ordinary access. The existence of broad table grants does not by itself bypass RLS. Continue to review grants and policies together; do not disable RLS or rely on frontend restrictions.

The `service_role` has privileged access and must remain server-side. Never place its key in `index.html`, browser storage or a public repository.

## 6. Recommended repair order

1. Preserve and verify the database/Storage backup and restore path first; Phase 0 remains blocked.
2. Set a server-enforced driver-document maximum file size and MIME allow-list matching approved document formats.
3. Implement an upload-registration flow that verifies caller, object path, MIME/size metadata, document type and ownership before creating the verification row.
4. Handle upload-then-registration failure with a trusted cleanup operation that can delete only the exact unreferenced object created by that request. Log cleanup failures for admin review; do not grant broad driver DELETE.
5. Add database-side path/driver consistency enforcement and tests for cross-user path substitution.
6. Add append-only document review history and a safe correction/replacement workflow.
7. Test with two synthetic driver accounts and one admin: cross-folder read denied, anonymous read denied, own upload allowed only within size/MIME rules, admin read allowed, failed registration does not leave an orphan, and one driver cannot register another driver's object path.
8. Verify public profile photos remain limited to intended image formats and size; ensure old photo cleanup cannot remove the currently referenced image.

## Release gate

**NO-GO for unrestricted public driver onboarding** until server-side document upload constraints and upload-registration/cleanup consistency are fixed and tested. Existing private document access policies are materially better than public exposure and should be preserved.

No user records or document bytes were inspected. No production data, Storage objects, bucket configuration, policies, Edge Functions or deployments were changed.
