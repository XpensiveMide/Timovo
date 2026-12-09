# TIMOVO Privacy Notice, Consent and User-Control Implementation Gap Review

Date: 2026-12-09  
Branch: `feature/timovo-live-trip-map`  
Scope: Focused read-only recheck of public-facing privacy/consent entry points, location-sharing UX and privacy-related database objects. This report complements the existing privacy and location audits; it does not replace them.

## Executive summary

TIMOVO has useful access controls for several sensitive records, and its driver location-sharing action is optional and trip-specific in the current interface. However, the reviewed public app page does not expose a privacy notice, terms link, or just-in-time privacy explanation alongside account creation, booking, profile-photo upload, driver-document upload, or live-location sharing.

A read-only source search found no privacy/consent language or consent-recording flow in the current `index.html`. A catalog query found no public-schema base table whose name indicates consent, privacy, retention, deletion, or data-rights requests. This does not prove that no legal documents or records exist elsewhere, but the current reviewed application does not demonstrate an auditable consent and privacy-notice experience.

**Release assessment:** Do not invite public users until TIMOVO has an accurate, reviewed privacy notice and clear notices at the points where sensitive information is collected or disclosed. Do not claim legal compliance from this technical review.

## Evidence and observations

### 1. No visible privacy/terms entry point in the reviewed app page

The current page footer contains the copyright, slogan and nationwide location-directory/service-activation wording. The reviewed HTML search found no privacy policy, terms-of-service or data-rights link. No privacy/consent text was found in the page source search.

**Risk:** Users may be asked to provide account details, phone numbers, profile photos, trip details or driver documents without an immediately accessible explanation of data use, disclosure, retention and rights.

**Recommendation:** Add clearly visible Privacy Notice and Terms links before registration and in the signed-in account/help area. Publish accessible, versioned documents. Make the notice readable on a phone and provide a support contact that is actually monitored.

### 2. No auditable privacy-consent record was identified in the public schema name scan

A read-only query of public base-table names returned no table with a name matching consent, privacy, retention, deletion or data-rights requests. This is a name-based inventory check only; it does not rule out a differently named table, external consent platform, Auth metadata, or records outside the public schema.

**Risk:** TIMOVO may be unable to demonstrate which notice version a user saw, when they accepted required terms, or whether optional data sharing was separately enabled.

**Recommendation:** Design an auditable, versioned acknowledgement model only after legal review. Keep acceptance of necessary service terms separate from optional permissions (for example, optional live-location sharing). Record notice version, user, timestamp, purpose and the action taken. Do not treat a generic checkbox as consent for every processing purpose. Avoid storing unnecessary device fingerprints or excessive metadata.

### 3. Driver live-location sharing is optional in the UI, but the privacy explanation is incomplete

The driver dashboard describes sharing as optional, trip-specific and visible to the passenger on the active trip. The driver explicitly taps a control to start sharing and can stop sharing. However, the current notice does not explain the external map disclosure, the exact fields stored, the retention/deletion process, or what happens when the browser is suspended or the network fails.

The passenger map embeds an external OpenStreetMap page using a URL containing the driver's precise coordinates. Loading that map therefore discloses the coordinate to the external map service.

**Recommendation:** Before enabling sharing, explain what location fields are collected, who can see them, that an external map provider receives the coordinates when the map is loaded, the expected end of sharing, and the limitations of background/browser tracking. Make the sharing state and last successful update visible to the driver and passenger. Expire/hide stale locations server-side; do not represent a stale point as live.

### 4. Profile photos are public objects

The current profile-photo upload flow stores a public URL from the `profile-photos` bucket. A public object URL can be accessed by anyone who obtains it, even though profile-row reads are owner-scoped.

**Recommendation:** Explain the public visibility before upload and allow users to proceed without a photo. Do not ask users to upload identity documents or sensitive images into this bucket. If profile photos are intended to be trip-participant-only, design and test a private-bucket/signed-URL migration before changing the bucket; a direct privacy flip could break existing images.

### 5. Driver phone disclosure needs a just-in-time explanation

The assigned-passenger flow exposes the driver's phone number during an active assigned trip through a guarded database function and a direct call link. This may be operationally justified, but the driver should be told during onboarding that the assigned passenger can see/call their number and that the recipient could retain it outside TIMOVO.

**Recommendation:** Add clear onboarding disclosure and test that the function remains limited to the correct passenger and active assigned trip. Do not promise masked calling until a functioning relay is implemented and tested.

### 6. Retention and user-rights pathways remain unresolved

Earlier reviews found no complete self-service account-closure flow or comprehensive retention schedule. Chat history remains available to trip participants after completion; location, notifications, profile photos and driver documents have separate storage/database lifecycle paths. Deleting a database row does not necessarily delete the corresponding Storage object.

**Recommendation:** Create a data inventory with purpose, lawful basis, access, retention period, deletion mechanism and legal-hold exception for every data category. Provide a real user request route for access, correction, deletion and complaints. Make deletion jobs observable and retryable, including Storage objects. Preserve safety, payment and dispute records only for a justified, documented period.

## Minimum privacy UX before a public pilot

1. A reviewed, versioned Privacy Notice and Terms page linked before registration and in the account area.
2. A concise collection notice beside phone, profile photo and driver-document fields.
3. A separate, just-in-time live-location explanation for drivers and a passenger explanation before the live map is shown.
4. Explicit explanation that the external map provider receives precise coordinates when the embedded map loads.
5. Clear disclosure of public profile-photo URLs before upload.
6. Driver disclosure that an assigned passenger can access the driver's phone number during an active trip.
7. A working contact route and process for privacy questions, access/correction/deletion requests and complaints.
8. A documented retention/deletion schedule, including location, chat, notifications, public photos, private documents, backups and legal holds.
9. A versioned, auditable record for required terms acknowledgement and any genuinely optional consent, without bundling unrelated purposes.
10. A tested process for withdrawing optional location sharing and confirming when the server-side location record has expired or been removed.

## Safety and privacy design principles

- Do not collect passenger device location by default. If introduced later, request it only when needed and explain the purpose first.
- Do not track drivers outside an active assigned trip.
- Do not send precise location to third parties without a clear notice and a documented necessity.
- Do not describe browser geolocation as continuous background tracking or an emergency-response service.
- Do not expose personal data to local drivers merely because they are eligible to view a pending booking; retain the previously recommended minimal dispatch projection.
- Do not make privacy promises that the current code, database and operational team cannot fulfil.

## Limitations

This is a static source and database-catalog review, not a legal opinion, data-protection impact assessment, penetration test, or proof of every processing activity. No user records, precise coordinates, messages, documents, object bytes, credentials or payment data were accessed. No consent was requested, no test account was created, and no code, database, storage configuration or deployment was changed. A name-based schema scan cannot prove that no consent record exists elsewhere or under another name.
