# TIMOVO Data Privacy and Information Protection Review

**Date:** 7 December 2026  
**Scope:** Read-only review of production Supabase schema, RLS and Storage policies, location-cleanup functions, and feature-branch frontend.  
**Branch:** `feature/timovo-live-trip-map`  
**Production changes:** None. No records, policies, bucket settings, functions, or deployments were modified.

## Executive summary

The database applies useful access controls to private profile data, driver identity documents, trip messages, and live driver location. Live location writes are checked against an approved driver and an active assigned trip, and a booking-status trigger deletes the location row when the trip leaves its active states.

Important privacy work remains before launch: the private driver-document bucket has no server-side size or MIME restrictions; location cleanup should be tested for every terminal and exceptional path; the product needs an explicit retention/deletion policy for messages, reports, documents and account data; and the public profile-photo bucket must be treated as intentionally public.

## Controls confirmed

### Profiles and phone numbers
- The `profiles` table has owner-only SELECT and UPDATE policies in the inspected policy set.
- The frontend profile editor reads and updates the signed-in user's own profile.
- The public profile-photo bucket is separate from private profile fields. The inspected frontend obtains a public URL for uploaded profile photos; anyone with the URL can view them by design.
- Driver phone information is fetched through the assigned-driver details workflow and displayed to the passenger for the assigned trip. Do not treat profile phone numbers as public directory data.

### Driver identity documents
- `driver-documents` is a private Storage bucket.
- Driver upload and read policies restrict object paths to the authenticated driver's UUID folder.
- Admin read access is controlled by membership in `admin_users`.
- Verification metadata has owner-only read and admin review policies.
- The frontend requests a signed URL for 300 seconds when an authorized reviewer views a document.

### Live location
- The `driver_locations` RLS policies restrict reads to the driver themselves and the passenger assigned to the matching active trip.
- The write trigger verifies that the caller is the driver, the driver is approved, and the booking is assigned to that driver in accepted, arrived, or in-progress state.
- Drivers can delete their own location row.
- The booking status trigger deletes the location row whenever a booking changes to a state outside accepted, arrived, or in-progress.
- The feature-branch app uses browser geolocation while the trip interface is active. It is not background tracking when the browser is closed or the phone is locked.

### Trip chat and safety reports
- Trip chat reads are limited to booking participants; inserts require the authenticated participant and an active trip.
- Safety reports are visible to the reporter and administrators in the inspected policies; the reported person does not receive direct access to the confidential report through the inspected SELECT policies.
- Chat content and report descriptions are user-provided sensitive information and should not be displayed publicly.

## Findings requiring remediation or verification

### 1. Driver document bucket lacks server-side upload limits — high priority
The private `driver-documents` bucket currently has `file_size_limit = null` and `allowed_mime_types = null`. Frontend file validation can be bypassed by direct Storage API calls. Configure a conservative maximum size and an explicit allowlist matching the accepted identity/licence/vehicle document formats. Verify legitimate PDF/JPEG/PNG submissions before changing production settings. Also test object cleanup when metadata insertion fails; the current frontend attempts to remove the object, but the bucket policy set inspected did not include a driver DELETE policy.

### 2. Public profile photos are genuinely public
The `profile-photos` bucket has public read access. This is acceptable only for profile images users knowingly choose to publish. Explain this in the UI, prevent users from uploading identity documents or sensitive images as avatars, and do not store private documents in this bucket. If private profile imagery is later required, create a separate private bucket rather than weakening the current document protections.

### 3. Location cleanup needs lifecycle testing
The database trigger deletes location rows when booking status becomes completed or cancelled. This is a strong safeguard. However, verify all cancellation, completion, admin intervention, abandoned-trip and exceptional-error paths. Add a scheduled stale-location cleanup as a backstop only after defining an appropriate timeout and confirming it cannot delete a currently active trip's fresh location. Do not retain precise trip coordinates indefinitely.

### 4. Retention and account deletion policy is not defined in schema
The inspected tables do not expose a general retention/expiry framework for trip messages, safety reports, driver documents, or account data. This does not prove there is no operational backup retention, but the application-level retention schedule was not established. Define purpose-based retention periods, legal/dispute holds, access logging, secure deletion, and a documented account-closure workflow. Preserve payment, safety and dispute evidence only for a defined lawful purpose and period; do not silently erase records needed for active disputes.

### 5. Sensitive information in admin workflows
Admin views include identity-document access and confidential safety reports, which is necessary for review but high impact. Require MFA for administrators where supported, minimize the number of admins, log access and review actions, avoid exporting documents to personal devices, and define incident handling for accidental disclosure.

### 6. Trip message and report content require bounded retention and access
RLS currently restricts access, but access control alone does not define retention. Decide how long chat messages and safety reports are retained, whether completed-trip participants can continue reading old messages, how legal holds work, and who can export evidence. Keep message and report content out of public profiles, analytics exports and ordinary logs.

### 7. Phone number and identity verification are distinct
A phone number stored in a profile is not proof of phone ownership or legal identity. Do not label a passenger or driver as identity-verified based only on a populated phone field. Document which checks have actually been completed and who can see the result.

## Recommended order

1. Configure and test server-side file size/MIME restrictions for the private driver-document bucket.
2. Test signed document access, expiry, cross-account denial, upload limits, and failed-upload cleanup.
3. Run location RLS and cleanup tests for passenger, assigned driver, unrelated account, completed trip, cancelled trip, stale location and reconnect scenarios.
4. Adopt and publish a plain-language privacy notice describing location sharing, public profile photos, phone-number visibility, chat, documents, reports, and retention.
5. Establish retention schedules and account closure/deletion workflow with dispute/legal holds.
6. Add admin access logging and enforce MFA for privileged accounts where available.
7. Review data exports, logs, analytics and backups to ensure they do not expose unnecessary personal data.

## Limitations

This was a configuration/source review, not a penetration test, legal compliance certification, real-device GPS test, Storage upload test, or data-subject deletion test. Bucket settings were read but not changed. The live-location feature on the feature branch has not been verified on real devices. No claim is made that TIMOVO is fully privacy-compliant or launch-ready.
