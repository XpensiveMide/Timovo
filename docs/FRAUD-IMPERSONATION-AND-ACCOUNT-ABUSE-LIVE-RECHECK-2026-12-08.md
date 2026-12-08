# TIMOVO — fraud, impersonation and account-abuse live recheck

**Date:** 8 December 2026  
**Scope:** Read-only recheck of the live Supabase public schema, selected RLS policies, triggers and functions, and the existing feature-branch frontend. This is an addendum to the prior account-registration, abuse-prevention, driver/vehicle-verification and account-restriction audits, not a replacement for them.  
**Branch:** `feature/timovo-live-trip-map`  
**Production safety:** No account identifiers, phone numbers, identity-document contents, credentials, IP addresses or device identifiers were queried. No accounts, records, Auth settings, policies, functions, Storage objects, secrets or deployments were changed.

## Executive result

TIMOVO has meaningful baseline protections: a new profile defaults to the customer role; driver registration is pending and offline; driver approval is admin-only; driver offers are validated against the authenticated driver, approval, availability, operating area and booking state; phone and non-null vehicle plate values have uniqueness constraints.

Those protections do **not** yet establish a complete fraud-resistant identity or vehicle trust system. In particular, a vehicle is not separately approved, the driver can update their own vehicle row, a phone field is not proof of phone ownership, and no general risk-event/device/session or account-restriction framework was found in the inspected public schema. Previously documented lack of server-side abuse throttling and unverified Auth CAPTCHA/rate-limit/MFA settings remain open.

**Release decision: NO-GO for public driver dispatch until the vehicle-binding, account-trust, abuse-throttling and administrator-protection gates in the existing roadmap are implemented and tested.**

## Live controls re-confirmed

1. `profiles.role` defaults to `customer` and is constrained to `customer` or `driver`. The profile role-protection trigger rejects a user changing their own role.
2. `drivers` registration is constrained by RLS to the caller's own ID, `verification_status='pending'` and `is_available=false`. Driver-sensitive-field triggers protect approval status, identity key and creation timestamp from ordinary authenticated updates.
3. Driver approval is performed through `admin_set_driver_verification`, a SECURITY DEFINER function with an empty search path and an `admin_users` membership check. Approval requires approved identity, licence, vehicle-registration and insurance document records, plus at least one vehicle record.
4. `validate_driver_offer` derives the caller from `auth.uid()`, locks the booking and driver, and checks driver approval, availability, operating state/city, pending booking status, non-self booking and active service area.
5. A unique constraint exists on `profiles.phone`; a unique constraint exists on `vehicles.plate_number`. Both columns are nullable, and uniqueness does not establish that a person controls a phone number or owns/has authority to use a vehicle.
6. Driver verification-document metadata has an ownership-path check requiring the first object-path segment to equal the driver UUID. This is a useful additional consistency control, but does not independently prove that the document is authentic.
7. The inspected public schema includes no dedicated tables with names/columns indicating device trust, login-risk events, fraud cases, account takeover events, or account appeals. This is a bounded schema inspection, not proof that no external monitoring exists.

## Important live gaps

### F1 — Vehicle records are not individually approved

The live `vehicles` table contains driver ID, vehicle type, make, model, plate number and creation time. It has no per-vehicle verification status, reviewer, review timestamp, rejection reason, expiry, colour, VIN/chassis or vehicle-document linkage. The driver approval function checks that at least one vehicle exists; it does not require that the particular vehicle has been approved.

### F2 — Drivers can update their own vehicle records

RLS permits a driver to update their own vehicle row. The current vehicle schema has no separate protected approval state or immutable audit record. Consequently, the current model does not reliably prevent an approved driver from changing vehicle details after approval or from using another unreviewed vehicle record. This finding is consistent with the earlier exact-vehicle approval and booking-identity design; it is not a new authorization to modify production.

**Required:** approve each vehicle independently, bind an approved vehicle ID to each offer/accepted booking, snapshot the exact identity for the passenger, and prevent edits/substitution while a trip is active. Partner/rental authorization must be recorded and verified. Keep old booking snapshots immutable.

### F3 — Phone uniqueness is not phone verification

The phone column is nullable and unique, but the reviewed profile schema has no verified-phone timestamp/state. A stored phone value must not be treated as OTP-verified. Do not auto-merge accounts or block identities based only on names, IP addresses, device fingerprints or unverified phone strings.

**Required:** verify control of a phone using a server-validated OTP flow before relying on it for high-risk identity or recovery decisions. Preserve an assisted recovery process and avoid exposing account-existence information.

### F4 — Account eligibility and fraud response remain incomplete

The inspected profile/driver schema has no unified account safety state, restriction scope, effective/expiry/review time, enforcement event history or appeal state. Driver verification status is not a substitute for a misconduct/fraud restriction. The earlier account-restrictions audit already found that booking, offer and availability paths lack a unified restriction gate.

**Required:** build the previously designed auditable account-safety model and enforce it server-side on booking creation, driver availability, offer creation/acceptance and abuse-sensitive communication. A report must not automatically be treated as proof of guilt.

### F5 — Rate limiting and Auth protections remain release gates

The prior abuse-prevention audit found no general server-enforced throttling for booking creation, driver offers, chat or safety reports. Frontend button disabling is bypassable. CAPTCHA, Auth rate limits, email-confirmation enforcement, redirect allowlists, and administrator MFA were not independently verified in this recheck. Do not claim they are enabled based on frontend behavior.

**Required:** atomic server-side limits with safe exceptions for urgent reports; verify available Auth dashboard settings; require strong administrator MFA and test recovery/session revocation. Respect the project's free-tier constraint and do not add paid services without approval.

## Aggregate live snapshot

At the time of this read-only check, aggregate counts were:
- profiles: 2
- driver rows: 1
- vehicle rows: 1
- driver verification document metadata rows: 0
- driver offers: 0
- bookings: 1
- admin membership rows: 1

These counts are only a point-in-time snapshot. No personal identifiers or document contents were read. The zero document-metadata count means the live data snapshot does not demonstrate a completed driver-document review path; it is not evidence about any person's identity or eligibility.

## Safe remediation order

1. Complete the previously required database and Storage backup, recover exact migration provenance, and prove an isolated restore before any production DDL or policy changes.
2. Implement individual vehicle review and approved-vehicle-to-booking binding, including immutable passenger-visible vehicle identity and partner/rental authorization.
3. Implement verified phone ownership without unsafe account auto-merging.
4. Implement the server-authoritative account safety/restriction/appeal model with proportionate human review and audit history.
5. Add atomic server-side abuse throttles for bookings, offers, chat, reports and checkout; verify Auth dashboard protections and administrator MFA.
6. Test direct API attempts, role tampering, duplicate identity/vehicle attempts, vehicle substitution, concurrent offer acceptance, account restriction races, account recovery and cross-account data isolation in staging and on real devices.
7. Re-run the complete release checklist. Do not merge to `main`, deploy or enable public dispatch/payment as part of this audit.

## Limitations

This was not a penetration test, identity-document authenticity check, device-risk assessment, CAPTCHA test, Auth dashboard configuration review, load test or real-device runtime test. External fraud-monitoring systems, if any, were not assessed. The public-schema inventory is limited to the connected Supabase project. Existing audit documents remain authoritative for their broader findings.

**Final status: documentation-only recheck; production unchanged; public dispatch remains NO-GO.**
