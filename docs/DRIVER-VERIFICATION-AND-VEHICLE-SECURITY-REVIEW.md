# TIMOVO Driver Verification and Vehicle Security Review

Review date: 2026-12-07

Scope: read-only review of deployed Supabase RLS, storage bucket configuration, table constraints, functions, and feature-branch driver UI. No production data, bucket settings, policies, functions, or deployments were changed.

## Confirmed protections

- New driver registrations are constrained to the signed-in user's own ID, pending verification, and unavailable status.
- Driver verification status changes are restricted to administrators by database triggers.
- Drivers can submit and view their own verification-document records.
- Only administrators can view all verification-document records and approve/reject document records.
- Document metadata has checks for document types: identity, drivers_license, vehicle_registration, insurance.
- Document object paths must begin with the matching driver's UUID.
- The `driver-documents` bucket is private.
- Storage upload and read policies restrict driver access to their own UUID folder. Admins can view documents.
- Driver availability RPC checks approved driver status, an allowed vehicle arrangement, at least one registered vehicle, and an active service city.
- Driver offer validation independently checks approved status, online availability, matching operating city/state, active service city, and pending booking state.

## Critical gap: vehicle registration is not vehicle verification

The `vehicles` table currently has no approval/review status, no registration-document reference, and no insurance verification field. Drivers can insert their own vehicle rows. The availability RPC treats the existence of any vehicle row as sufficient.

Consequently, an approved driver may be able to register arbitrary vehicle details and satisfy the database's vehicle-existence check without an administrator confirming that the vehicle is genuine, roadworthy, insured, or actually available to that driver. The UI's wording says the vehicle is registered, but this is not the same as a verified vehicle.

Recommended future hardening:
- Add a pending/approved/rejected vehicle review lifecycle.
- Require required vehicle registration and insurance documents where applicable.
- Let only administrators approve vehicle records.
- Make the online-availability and offer-validation functions require at least one approved vehicle, not merely any vehicle row.
- Preserve existing vehicle records and design a safe backfill/review process before enforcement.

## Critical storage configuration gap

The private `driver-documents` bucket currently has:
- `file_size_limit = null`
- `allowed_mime_types = null`

The frontend checks PDF/JPG/PNG and a 10 MB maximum, but browser-side checks can be bypassed. The Storage bucket itself therefore does not enforce these limits. A malicious or modified client could attempt much larger uploads or unsupported file types.

Recommended future hardening:
- Enforce a sensible server-side bucket size limit and allow-list MIME types (PDF, JPEG, PNG) at the bucket level.
- Consider file signature/content inspection before administrators open uploaded files; MIME headers alone are not proof of content.
- Keep the bucket private and continue using short-lived signed URLs.
- Test uploads and reads with driver A, driver B, and an administrator before and after policy changes.

The upload UI tries to remove the uploaded object if saving its metadata row fails. The current storage policies do not show a driver delete policy for this private bucket, so this cleanup attempt may fail and leave an orphaned private object. Add a carefully scoped cleanup path or an admin cleanup process after testing.

## Additional observations

- The driver UI validates PDF/JPG/PNG and 10 MB, but this is frontend-only.
- Vehicle plate numbers are unique and vehicle types are constrained to car, motorcycle, van, and truck.
- Vehicle rows do not expose an authenticated DELETE grant; authenticated users can insert/select their own rows, and the RLS policy permits own-row updates. Review field mutability and vehicle replacement/deactivation lifecycle before release.
- The vehicle-arrangement RPC accepts own_vehicle, partner_vehicle, rented_leased, and no_vehicle. Selecting no_vehicle forces the driver offline. Partner/rental claims are not independently evidenced by the current RPC.
- Profile photos are public by design, limited to 5 MB and JPEG/PNG/WebP; users can manage only their own folder.

## Required tests before release

1. Driver A cannot read or download Driver B's private documents.
2. A normal driver cannot list or download another driver's files by guessing object paths.
3. An administrator can review documents using authorized access.
4. Uploads larger than the configured limit and unsupported types are rejected by Storage, not merely the UI.
5. Failed metadata insertion does not leave untracked objects.
6. A driver cannot alter their verification status or review fields.
7. A driver cannot become available without a verified/approved vehicle and active service area.
8. Partner/rental vehicle arrangements require valid permission/agreement evidence.
9. Existing driver/vehicle records are preserved during any migration and reviewed before enforcing new requirements.

## Release decision

Driver identity approval and private document access have meaningful server-side protections. However, vehicle existence is currently treated as vehicle eligibility without a distinct vehicle approval lifecycle, and the private document bucket has no server-side size or MIME restrictions. **Do not open public driver onboarding or launch rides until these gaps are addressed and tested.**

## Change record

Read-only review only. No production database, storage bucket, policy, driver record, vehicle record, or deployed function was modified.
