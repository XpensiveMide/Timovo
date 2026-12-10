# TIMOVO — Storage Bucket, Upload and Document Privacy Review

**Date:** 7 December 2026  
**Project:** `xgtqeoeuxlvqwyqyolki`  
**Scope:** Read-only inspection of Storage bucket metadata, `storage.objects` RLS policies, bucket object counts and Supabase Storage documentation.  
**Change status:** No files, bucket settings, policies or database records were changed.

## Executive summary

The sensitive driver-document bucket is private and has appropriately scoped basic access policies. However, it has no per-bucket upload size limit or allowed MIME-type list. The current bucket inventory reports zero stored objects, so a real-file authorization test could not be performed.

The profile-photo bucket is public and has a 5 MB limit and an allow-list of JPEG, PNG and WebP. Public visibility is appropriate only for photos intentionally published to user profiles; anyone possessing a public object URL can retrieve the image.

## 1. Bucket inventory

| Bucket | Public? | Per-bucket size limit | Allowed MIME types | Object count |
|---|---:|---:|---|---:|
| `driver-documents` | No | Not set | Not set | 0 |
| `profile-photos` | Yes | 5 MB | JPEG, PNG, WebP | 1 |

The object inventory was aggregated without returning object paths, filenames or personal document contents. One profile-photo object was present (about 624 KB). No driver-document objects were present at the time of inspection.

## 2. Driver-document policies

The private `driver-documents` bucket has these policies on `storage.objects`:

- **Drivers upload own documents** — authenticated INSERT only, requiring bucket ID `driver-documents` and first folder segment equal to the caller's auth UID.
- **Drivers view own documents** — authenticated SELECT only, with the same caller-folder check.
- **Admins can view driver documents** — authenticated SELECT only, requiring a matching `admin_users` row.

No driver-document UPDATE or DELETE policy was present in the inspected policy set. This is a useful safeguard against ordinary users silently replacing or deleting submitted evidence. Any replacement workflow should use a new immutable object path/version and an audited review process rather than broad overwrite rights.

The private bucket's download behavior is subject to Storage RLS. A private bucket does not make a file public merely because a URL is known; downloads require an authorized user JWT or a time-limited signed URL.

## 3. Profile-photo policies

The `profile-photos` bucket is public. Its policy set allows:
- Public SELECT for objects in that bucket.
- Authenticated users to upload, update and delete objects only when the first path folder matches their auth UID.

A public bucket bypasses RLS for retrieval/download. Profile photos should therefore be treated as public media. Never store identity documents, private contact information or sensitive images in this bucket.

## 4. Confirmed gaps and qualifications

### P1 — Driver document upload restrictions missing
The driver-document bucket has no per-bucket file-size limit and no allowed MIME-type list. The current global Storage file-size limit was not established by this read-only bucket query. Browser-side validation alone is not sufficient.

**Recommended repair:** set a sensible per-bucket maximum based on the actual document upload UX and permit only required document formats (for example PDF, JPEG and PNG; add WebP only if the application truly needs it). Confirm the project's global limit is compatible. Test that oversized and disallowed uploads are rejected by Storage itself.

### P1 — No real driver-document objects to validate
The bucket currently contains zero objects. This is not evidence of a policy failure; it means cross-user isolation and admin retrieval cannot yet be validated against actual stored documents.

**Recommended repair:** in an isolated test environment, create synthetic driver A and driver B, upload harmless test files, verify each driver can read only their own files, verify a non-admin cannot read either driver's files, verify an authorized admin can read them, and verify unauthorized update/delete attempts fail. Do not use real identity documents for the test.

### P1 — Signed URL handling must remain narrow
Private document access should issue short-lived signed URLs only after an authenticated server-side check that the requester is an authorized reviewer or the document owner. Do not log signed URLs, store them permanently in profiles, or expose service-role credentials to the browser.

### P2 — Object content validation and lifecycle
MIME metadata and filename extensions are not proof of file content. Validate file signatures/content where feasible, use random or immutable object names, prevent path traversal and overwrite races, and define retention/deletion/legal-hold behavior for verification and incident evidence.

### P2 — Public profile-photo privacy
Explain during upload that profile photos are public. Consider user controls for removing or replacing a photo and ensure private or sensitive images are never placed in this bucket.

## 5. Storage table grants and RLS interpretation

The Storage schema exposes table privileges to the API roles, while object operations are additionally constrained by policies on `storage.objects`. The inspected driver-document policies are scoped to the intended bucket and caller folder. Do not attempt a blanket revoke of Storage table privileges without checking the supported Storage API workflow and RLS policy behavior.

Supabase documentation distinguishes private buckets (downloads are subject to RLS) from public buckets (retrieval bypasses access control). It also supports bucket-level size and MIME restrictions that are enforced on upload requests.

References:
- [Supabase Storage bucket access model](https://supabase.com/docs/guides/storage/buckets/fundamentals)
- [Supabase bucket upload restrictions](https://supabase.com/docs/guides/storage/buckets/creating-buckets)
- [Supabase file size limits](https://supabase.com/docs/guides/storage/uploads/file-limits)

## 6. Required safe implementation sequence

1. Complete the Phase 0 full database and Storage backup and isolated restore first.
2. Inspect the exact driver-document upload UI and determine necessary formats and maximum document size.
3. Prepare a reviewed, additive bucket-configuration migration or controlled dashboard change in an isolated environment.
4. Test upload/download/update/delete permissions with synthetic driver and admin accounts.
5. Verify signed URL expiry and ensure URLs are never written to logs or public profile fields.
6. Verify application behavior for document resubmission, rejection, replacement, expiry and admin review.
7. Recheck policies and bucket settings after implementation; retain before/after evidence.

## Stop gates

- No Storage object was downloaded, changed or deleted.
- No bucket setting or RLS policy was changed.
- No real identity documents were accessed.
- Do not apply the driver-document bucket restrictions to production until Phase 0 backup and restore are complete and the required file formats/limits are confirmed.
- Do not describe the Storage system as fully tested: the driver-document bucket is empty and no cross-user live file-access test was performed.

## Conclusion

**Status: Basic privacy foundation present; upload hardening and end-to-end tests outstanding.** The private driver-document bucket and caller-folder/admin SELECT policies are positive. Add server-enforced upload limits and file-type restrictions, then verify isolation using synthetic test users before public driver onboarding.
