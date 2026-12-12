# TIMOVO privacy data inventory — engineering review

Status: internal working inventory, not a customer privacy notice.
Reviewed: 12 December 2026 against the hosted Supabase schema and storage bucket configuration.
Scope: current database/storage structures only. This does not prove that every external provider log, backup, email/SMS record or browser-side event has been inventoried.

## Data categories evidenced in the current schema

| Category | Current fields / records | Purpose and sensitivity notes |
|---|---|---|
| Account and profile | Auth account identifier; profile full name, phone, role, avatar URL, created/updated timestamps | Account access, contact, role and profile. Auth credential handling is provider-managed; do not describe raw passwords as stored in the application tables. |
| Consent and communication | Terms/Privacy version, age confirmation, marketing opt-in and acceptance timestamps; email/SMS/push marketing preferences | Evidence of acceptance and optional marketing choices. |
| Bookings and journeys | Customer/driver/vehicle IDs, service type, pickup, destination, city/state, scheduled time, fare, currency, status, cancellation reason and lifecycle timestamps | Booking, dispatch, support, disputes and payments. Pickup/destination can reveal sensitive movement patterns. |
| Driver and vehicle onboarding | Driver availability/status, operating city/state, vehicle arrangement; vehicle make/model/type/color/plate and verification status | Eligibility, safety and dispatch. Vehicle plates and partner-owner contact details are personal information. |
| Identity and vehicle documents | Document type, private object path, review status/notes, submitted/reviewed timestamps, validity date | Driver/vehicle verification. Actual files are held in private storage buckets; access and retention require strict controls. |
| Location | Driver latitude/longitude, accuracy, heading, speed, booking association and update timestamp | Live trip coordination and safety. Precise location is high-risk and should be collected only while necessary, with clear user controls. |
| Communications and safety | Trip message body/sender/time; safety report category, description, reporter/reported user, review status and admin notes | Trip coordination, abuse reporting, incident response and dispute handling. Free-text may contain unexpected sensitive information. |
| Payments and reviews | Provider references, idempotency keys, amount/currency/status/refund totals/timestamps and checkout URL; trip ratings/comments | Payment reconciliation and service quality. Do not expose provider secrets or raw financial credentials in client data. |
| Operational records | Notifications, trip status updates, driver recruitment follow-ups, service-area directory and admin membership | Service operation, customer updates, recruitment and access governance. |

## Current storage configuration observed

- `driver-documents`: private; PDF/JPEG/PNG; 10 MiB configured file limit.
- `vehicle-documents`: private; PDF/JPEG/PNG; 10 MiB configured file limit.
- `profile-photos`: public; JPEG/PNG/WebP; 5 MiB configured file limit.

The public profile-photo bucket means anyone with an object URL may be able to view that image. Do not place identity documents or other confidential images in it. Confirm whether public profile images are intended and explain that visibility in the final privacy notice.

## Privacy controls evidenced in the application/database

- User-facing data export currently queries profile, bookings, notifications, consent, communication preferences, privacy requests, reviews, safety reports, driver/vehicle records and document metadata. It reports limits (including 1,000 bookings, 2,000 notifications and up to 500 safety reports); it is not yet proven to be a complete export of every provider, storage object, log or backup.
- Users can submit privacy requests for data access, profile correction and account deletion. The existence of a request form does not itself prove that requests are fulfilled within legal deadlines.
- Marketing preferences are stored separately from essential service notifications.
- Current RLS policy names show owner/participant access patterns for trip messages, driver locations, verification documents and privacy requests, with MFA-gated administrator review policies. These require continuing role-based tests; policy names alone are not proof of their predicates.
- Driver and vehicle verification documents are stored in private buckets. Profile photos are stored in a public bucket.

## Retention register — unresolved; do not invent periods

The current schema includes timestamps but does not establish approved retention schedules. Before publishing the Privacy Policy, the operator must approve a retention schedule for each of:
1. Account/profile data after account closure.
2. Booking, fare, trip and cancellation records.
3. Precise and approximate location records, including backups and provider logs.
4. Trip messages, safety reports, complaints and incident evidence.
5. Driver identity/licence and vehicle documents, including rejected/expired applications.
6. Payment references, accounting records, refunds and disputes.
7. Consent evidence, marketing preferences and unsubscribe records.
8. Notifications, technical/security logs, exports and backups.

For each category, record: purpose, lawful basis, normal retention period, legal hold exceptions, deletion/anonymisation method, backup expiry, responsible owner and vendor deletion process. Finance, safety, employment/driver screening and legal claims may require different periods; obtain qualified Nigeria privacy/legal review rather than applying one blanket period.

## Processor and transfer register — must be verified

The current technical implementation references Supabase (authentication/database/storage), Cloudflare (site hosting and edge infrastructure), Paystack (payment processing) and messaging/AI capabilities. Confirm the exact contracting entities, enabled features, subprocessors, data regions, support access, international transfers, contractual terms and deletion controls from account settings and provider agreements. Do not infer a complete vendor list from source code alone.

## Launch blockers

- Confirm the legal operator/controller's full registered name, address and privacy/support contact.
- Verify all data fields, provider flows and enabled AI/communications features against production configuration.
- Approve the category-by-category retention schedule and backup deletion rules.
- Decide whether profile photos should remain public and document that choice.
- Confirm location collection purpose, timing, visibility, retention and stop-sharing behaviour.
- Confirm privacy-request identity verification, ownership, deadlines, escalation and completion process.
- Review Nigeria Data Protection Act 2023 obligations, NDPC guidance, any DPIA/high-risk processing requirements, children's access, cross-border transfer safeguards and driver-screening rules with qualified counsel/privacy support.
- Keep registration disabled and draft policy pages unpublished as final terms until these items are resolved.

No production schema, user record, storage object, policy setting or deployment was changed while preparing this inventory.


## Account deletion request workflow safeguard

The customer-facing form correctly explains that an account-deletion request is reviewed and does not instantly erase data. A code review found that the administrator interface previously allowed an account-deletion request to be marked `completed` by changing only its status, without performing deletion. That could mislead the requester.

The feature branch now:
- removes the `Completed` choice for account-deletion requests in the admin review interface;
- displays a warning that the deletion workflow is separate and must include applicable retention exceptions and private storage objects; and
- adds a database check constraint preventing an account-deletion request from being marked `completed` by a direct table update.

A disposable PostgreSQL CI fixture/test checks that the database rejects premature completion. This guard is not yet applied to production. It does not implement automatic deletion; an approved, audited deletion workflow is still required. Existing account deletion remains a manual review process, and no user data has been deleted.


## Additional personal-data export coverage

A code review of the export function found that trip chat messages and payer-owned payment-attempt records were not included. The feature branch export now also requests:
- Trip messages associated with the signed-in user's bookings (subject to the existing participant-only RLS policy).
- Payment attempt metadata where the signed-in user is the payer. Checkout URLs and idempotency keys are deliberately excluded.
- The signed-in driver's own location records, where available, under the existing driver-self SELECT policy.

The export fails closed rather than producing a partial file if any required query fails. Existing per-category query limits remain in place; the export is not a complete copy of all provider-held records, private document file contents, backups or security logs. The UI now explicitly reminds users of those limits. This remains a client-side export, not a verified statutory response workflow or a complete account-deletion implementation.
