# TIMOVO — Storage Bucket and Vehicle-Photo Access-Control Review

**Date:** 2026-12-09  
**Repository:** `XpensiveMide/Timovo`  
**Supabase project:** `xgtqeoeuxlvqwyqyolki`  
**Scope:** Read-only inspection of Storage buckets and `storage.objects` policies.  
**Status:** Review only — no bucket, object, policy, or upload was changed.

## 1. Current buckets

The hosted project currently has two buckets:

| Bucket | Public | Size limit | MIME allow-list |
|---|---|---:|---|
| `driver-documents` | No | Not configured | Not configured |
| `profile-photos` | Yes | 5 MiB | JPEG, PNG, WebP |

There is no dedicated vehicle-photo bucket.

## 2. Current object policies

### `driver-documents`
- Driver INSERT is restricted to the `driver-documents` bucket and first path segment equal to `auth.uid()`.
- Driver SELECT is restricted to the driver's own folder.
- Admin SELECT is allowed through membership in `admin_users`.
- No driver DELETE or UPDATE policy was found in the inspected policies.
- Bucket-level file size and MIME restrictions are unset.

This is appropriate for private verification documents in principle, but the missing bucket upload restrictions should be addressed separately. Do not place passenger-visible vehicle photos in this bucket: passengers do not have a read policy for it.

### `profile-photos`
- Public SELECT is allowed for objects in this bucket.
- Authenticated users can INSERT, UPDATE and DELETE only within their own first-level UID folder.
- Bucket limit is 5 MiB and MIME types are JPEG, PNG and WebP.

This bucket is intended for public profile photos. Reusing it for vehicle photos would make those vehicle images publicly retrievable; that may be a deliberate product choice only after privacy and consent review.

## 3. Vehicle-photo design recommendation

Do not silently reuse `driver-documents` or `profile-photos`.

Choose one explicit design in the isolated migration:
1. **Private vehicle-photo bucket** with owner/admin upload and review, plus a narrowly scoped authenticated RPC that returns short-lived signed URLs only to the passenger and driver on the active booking; or
2. **Public exterior-only vehicle-photo bucket** containing only images that the driver has explicitly consented to show publicly, with strict MIME/size restrictions and no identity documents, insurance papers, VIN documents or personal background details.

The private option is safer as a default. The passenger identity RPC should return a signed display URL or controlled media reference, never a private document path or inspection evidence.

For either option:
- enforce image MIME types and conservative size limits at bucket level;
- validate file content server-side, not only by extension;
- constrain paths to the authenticated driver's UID;
- keep review status and approval fields server/admin-controlled;
- remove or invalidate stale images when the vehicle is replaced, suspended or removed;
- store inspection evidence separately from the passenger-visible exterior photo;
- log reviewer, decision and timestamp;
- ensure signed URLs expire and cannot be used as long-term public identifiers.

## 4. Vehicle workflow impact

The current passenger-facing driver-details RPC returns vehicle make/model/type/plate from the driver's latest vehicle record, but no photo or booking-bound vehicle. The new booking-bound vehicle design must add the photo reference only after a specific vehicle is assigned and must not expose private verification documents.

The existing private document bucket and public profile-photo bucket have different access contracts. Keep those boundaries explicit in the migration and frontend implementation.

## 5. Explicit non-actions

- No Storage object was read, uploaded, changed or deleted.
- No bucket was created or modified.
- No RLS policy or grant was changed.
- No vehicle photo was made public.
- No database migration or deployment occurred.
