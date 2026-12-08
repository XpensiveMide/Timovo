# TIMOVO Privacy, Data Protection and Digital Rights Programme

**Date:** 8 December 2026  
**Repository:** `XpensiveMide/Timovo`  
**Development branch:** `feature/timovo-live-trip-map`  
**Status:** Read-only audit and proposed privacy programme — not implemented  
**Scope:** Nigeria-first pilot, designed for localization in every future market  
**Change boundary:** Documentation only. No user records, location data, messages, documents, payments, storage objects, database schema, application code, privacy settings or deployments were changed.

## 1. Our privacy promise

TIMOVO should collect only information needed to provide, protect and improve the service. People should understand what is collected, why it is needed, who can see it, when it is shared, how long it is retained and how to exercise their rights.

Privacy must protect both sides of the marketplace:
- Passengers should not have their home, workplace, phone number, trip history or payment details exposed unnecessarily.
- Drivers should not be tracked outside the trips and purposes they have clearly agreed to.
- Staff should see only the information required for their role and current task.
- Business partners should receive only the data necessary to perform their contracted service.
- TIMOVO should not sell personal data or use precise trip location for unrelated advertising.

**Core standard:** privacy by design, data minimization, purpose limitation, security, transparency, fair treatment, retention limits and meaningful user control.

This document is a programme proposal, not a legal opinion or proof of compliance. Before operating in any country, TIMOVO must map the law, regulator requirements, cross-border transfer rules, consumer obligations, employment/driver rules and emergency disclosure standards for that jurisdiction.

## 2. Current verified privacy-related foundation

A read-only inspection covered the feature-branch frontend, relevant public table columns, RLS policies, storage buckets and storage-object policies. No personal rows, private documents, message contents, or individual location records were opened.

### 2.1 Profile information
The current `profiles` table contains:
- User ID.
- Full name.
- Phone.
- Role.
- Avatar URL.
- Created and updated timestamps.

The frontend allows a signed-in user to view and update their own name, phone and avatar URL. A database trigger protects selected role/system fields. The profile photo upload uses a public `profile-photos` bucket and the frontend obtains a public URL. The bucket currently allows JPEG, PNG and WEBP, with a 5 MB limit.

**Privacy implication:** profile photos are intentionally public to anyone who can access the public object URL. Users must be told this clearly. A public avatar must not be used for identity documents or sensitive photos. If users expect profile photos to be private, the storage design must change before that promise is made.

### 2.2 Driver identity documents
The `driver_verification_documents` table stores driver ID, document type, private object path, review status, review note, submission timestamp and reviewer metadata.

The `driver-documents` bucket is private. Storage policies allow:
- A driver to upload into their own user-ID folder.
- A driver to view their own documents.
- An admin member to view driver documents.

The current bucket metadata did not show a storage-level file size or MIME allowlist. The browser checks file types and size, but client-side checks can be bypassed. The bucket being private is a useful protection, but does not by itself prove that every privileged read, signed URL, retention or deletion path is safe.

### 2.3 Trip location
The `driver_locations` table stores driver ID, booking ID, latitude, longitude, accuracy, heading, speed and update timestamp.

Current policy behavior:
- Driver can publish/update/delete their own location row.
- The assigned passenger can read the location for their booking while the booking is accepted, arrived or in progress.
- The frontend asks the driver's browser/device for location permission and writes updates while sharing is active.
- The frontend describes location sharing as trip-specific and provides a stop-sharing action.
- A database trigger was previously verified to remove the location row when a booking enters a terminal state.

Important limitations:
- A stale marker can remain visible after the UI labels the location delayed.
- The frontend map embeds OpenStreetMap and sends the map bounding box and exact marker coordinates to that third-party website.
- The public map link also includes exact coordinates.
- The app's browser map integration therefore discloses precise trip coordinates to an external map provider when rendered/opened.
- No full location-retention schedule, privacy notice consent record or continuous background-location guarantee was verified.
- Browser geolocation and an active screen are not proof of reliable background tracking or rescue capability.

### 2.4 Trip messages and notifications
The current `trip_messages` table stores booking ID, sender ID, message body and creation timestamp.

RLS allows:
- The booking passenger and assigned driver to read messages for their booking.
- An authenticated booking participant to send messages while the trip is accepted, arrived or in progress.
- The frontend loads up to 50 messages and subscribes to new messages for that booking.

The reviewed table does not show an expiry or retention column. A participant's read access is not automatically removed when the trip ends; the current SELECT policy is booking-participant scoped without a terminal-state restriction.

The `notifications` table stores recipient user ID, optional booking ID, type, title, body, read timestamp and created timestamp. Users can read and mark their own notifications as read. The schema reviewed does not show an expiry policy.

### 2.5 Bookings and payment metadata
Booking records include pickup, destination, city/state, service type, fare, currency, status, passenger and driver IDs, and lifecycle timestamps. This information can reveal travel patterns, home/work locations and routines.

Payment attempt records include payer, booking, provider, provider reference, idempotency key, amount, currency, status, refund amount, failure code and timestamps. A provider reference is not necessarily a card number, but it can still be linkable financial metadata and must be protected.

### 2.6 Safety reports and reviews
Safety reports store booking, reporter, reported user, category, description, status and latest review metadata. Trip reviews store reviewer/reviewee, booking, rating, comment and timestamp.

Safety reports and free-text comments may contain sensitive allegations or personal details. Access should be tightly controlled, and retention should account for safety investigation, dispute, legal preservation and appeal requirements.

### 2.7 Database access baseline
The reviewed public RLS policies generally scope profile, message, notification, location, payment, review and safety-report reads to the relevant owner, booking participant or administrator.

However, the inspected table grants include broad authenticated privileges such as DELETE and TRUNCATE on several sensitive tables (including location, documents, notifications, messages, reviews and safety reports). RLS does not protect against TRUNCATE. This is a database hardening issue and must be resolved through a carefully tested privilege plan, not by blindly revoking access that the current app still relies on.

No public views were returned by the inspected public-view inventory. That does not prove there are no other data exposure paths through functions, Storage, logs, provider integrations or frontend code.

## 3. Data inventory and classification

Every data field must have an owner, purpose, sensitivity class, access rule, retention rule and deletion/exception path.

| Data class | Examples | Sensitivity | Default access |
|---|---|---|---|
| Account identifiers | Auth user ID, email, phone | High | Account owner; limited support/security roles |
| Profile | Name, avatar, role | Medium–high | Owner; minimum public fields only |
| Driver identity | Licence, identity document, insurance | Very high | Authorized verification reviewers only |
| Vehicle | Plate, photos, registration, insurance | High | Driver, assigned passenger as needed, authorized operations |
| Trip | Pickup, destination, route, timestamps | Very high | Booking participants during service; restricted support access |
| Precise location | GPS, speed, heading, accuracy | Very high | Driver and assigned passenger during permitted trip window |
| Messages | Trip chat content | High | Booking participants; restricted safety/legal access when justified |
| Safety cases | Allegations, evidence, notes | Very high | Assigned safety handlers and authorized reviewers |
| Payment | Amount, provider reference, refund status | High | Payer, finance role and provider as necessary |
| Device/security | Session and risk events | High | Security team; limited retention |
| Analytics | Aggregated usage and service quality | Low–medium if truly de-identified | Approved analytics users |

Never place raw identity documents, OTPs, passwords, full payment card data, private phone numbers or precise location in general analytics, error logs, URLs, push-notification previews or public support channels.

## 4. Purpose limitation: why TIMOVO needs each data type

| Information | Legitimate purpose | Not permitted by default |
|---|---|---|
| Email | Account creation, security and essential notices | Unrelated marketing without appropriate choice |
| Phone | Trip coordination, verification and urgent contact where needed | Public display or unrelated sharing |
| Name/avatar | Account recognition and trip trust | Identity verification claim without actual checks |
| Driver documents | Eligibility and lawful safety checks | Public profile, advertising or unrelated profiling |
| Vehicle details | Identify the exact assigned vehicle | Unrelated tracking or public owner disclosure |
| Pickup/destination | Complete the requested journey | Advertising or unrelated location profiling |
| Live GPS | Trip progress, coordination and safety | Tracking drivers off duty or after trip |
| Messages | Trip coordination and safety/dispute handling | General employee browsing or ad targeting |
| Payment metadata | Process and reconcile a payment | Sale or unrelated credit profiling |
| Safety reports | Investigate and respond to a reported concern | Public shaming or automatic guilt determination |
| Device/security signals | Protect accounts and platform integrity | Sensitive-trait inference or secret behavioral advertising |

Any new purpose requires a documented necessity assessment, privacy review, clear notice and lawful basis before collection or reuse.

## 5. Data minimization

Before adding a field, ask:
1. What exact user or platform purpose requires it?
2. Is there a less sensitive alternative?
3. Can the purpose be achieved without retaining it?
4. Which roles truly need access?
5. How long must it exist?
6. What happens if the user declines?
7. Does collection create a new risk or legal obligation?

Examples:
- Do not collect passenger identity documents by default for ordinary low-risk trips.
- Do not request continuous driver location when the driver is offline or not on an active assigned trip.
- Do not store contact lists, call logs, microphone audio or camera video as a default.
- Do not collect date of birth unless a legal or safety requirement makes it necessary.
- Do not retain raw GPS trails when a short-lived trip coordinate or aggregated metric is sufficient.
- Do not copy identity documents into chat, support tickets or general-purpose file storage.
- Do not use public profile photos as proof of verified identity.

## 6. Location privacy: a strict TIMOVO rule

Precise location is among the most sensitive information TIMOVO handles.

### 6.1 Driver controls
- Explain exactly when location is requested and why.
- Ask for operating-system permission at the relevant moment.
- Make the trip-sharing state visible.
- Share only with the passenger assigned to that booking and authorized safety staff where necessary.
- Stop collection when the trip is no longer active or the driver stops sharing, subject to a clearly disclosed safety/legal exception.
- Do not track an offline driver.
- Do not represent browser location as guaranteed background tracking.
- Provide a manual fallback when location permission or connectivity fails.

### 6.2 Passenger visibility
- Show when the driver's location was last updated.
- Display accuracy/uncertainty where available.
- Clearly label stale or unavailable data; never leave a stale marker looking live.
- Avoid exposing precise location before a driver is assigned and the trip is active.
- Do not provide a public, guessable location URL.
- Do not reveal a driver's home or off-duty movements.

### 6.3 Third-party maps
The current frontend embeds OpenStreetMap with exact coordinates in the map URL. Before wider launch:
- Assess the provider's privacy policy, hosting, telemetry, retention and cross-border processing.
- Explain that coordinates are sent to the map provider when the map is loaded.
- Consider a privacy-preserving proxy or map configuration that minimizes third-party exposure.
- Do not send names, phone numbers, booking IDs or account IDs to the map provider.
- Avoid putting exact coordinates in analytics or referrer-bearing links.
- Ensure external map links open only after the user chooses them.

A map provider is a separate recipient of information. TIMOVO must not imply that location remains exclusively inside TIMOVO if it is sent externally.

## 7. Messages, calls and safety evidence

- Trip chat must remain scoped to the relevant booking participants.
- Explain whether chat history remains available after the trip and for how long.
- Do not allow staff to browse private conversations without a defined support, safety, legal or security reason.
- Log privileged access to message content.
- Restrict search/export of messages to authorized cases.
- Provide reporting/blocking routes for threats, harassment, scams and abuse.
- Avoid putting sensitive content in push-notification previews by default.
- Do not record calls, video, microphone or camera by default.
- If a future recording feature is proposed, require a separate necessity, consent, legal, storage, access and retention review. No secret recording.
- Preserve relevant evidence under a documented legal/safety hold when justified, then release the hold and delete when the basis ends.

## 8. Identity document privacy

Driver documents require stronger protection than ordinary profile data.

Required controls:
- Private bucket, strict owner and reviewer authorization.
- Server-side MIME/signature and size validation.
- Malware scanning/quarantine where feasible.
- Short-lived signed review links.
- No permanent public URLs.
- No document content in logs, analytics, notifications or ordinary support tickets.
- Access logging for staff and reviewers.
- No downloading or copying to personal devices unless a documented process requires it.
- Mask/redact fields not needed for a particular reviewer.
- Retention schedule based on legal eligibility checks, dispute windows and safety needs.
- Secure deletion when no longer needed, with documented legal-hold exception.
- Notify the user if a material data breach affects their documents, in accordance with applicable law.

A private bucket is not sufficient on its own. Privileged database grants, service-role access, signed URL issuance and staff behavior must also be governed.

## 9. Public profile and photo choices

Current profile photos are stored in a public bucket. This means the public object can be viewed without an account-specific authorization check if someone has or discovers its URL.

Proposed user-facing controls:
- Explain public visibility before upload.
- Allow photo replacement and deletion.
- Do not store identity documents or sensitive images in this bucket.
- Use non-guessable object names, while recognizing that UUID paths are not access control.
- Avoid exposing private profile fields through public profile pages.
- If a public seller/driver profile is introduced, publish a separate explicit list of fields visible to everyone.
- Keep phone number, email, home address, legal name where not necessary, and private verification status details hidden by default.
- Distinguish a public profile photo from a verified identity badge.

If the business later chooses private avatars, move to private storage with signed access and test every UI path before changing the current behavior.

## 10. User privacy rights and account controls

Subject to applicable law and lawful exceptions, users should have a clear in-app privacy centre that supports:

### 10.1 Access
- See core profile/account information.
- Request a copy of personal data held by TIMOVO.
- Understand categories of data, purposes, recipients and retention.

### 10.2 Correction
- Update inaccurate profile details.
- Request correction of identity/verification metadata.
- See when a document or verification record is pending, approved or rejected and the reason where safe to disclose.

### 10.3 Deletion and account closure
- Request account closure and deletion.
- Explain what is deleted, anonymized or retained and why.
- Preserve only information required by law, fraud prevention, safety investigation, payment reconciliation or active dispute.
- Keep retained data restricted and delete it when the lawful retention period ends.
- Do not promise immediate total deletion if legally required records must remain.
- Provide status and completion notice.

### 10.4 Consent and choices
- Separate essential service processing from optional analytics, marketing and personalization.
- Make optional choices genuinely optional.
- Allow withdrawal as easily as consent was given.
- Do not bundle marketing consent with account creation.
- Record consent version, purpose, timestamp and withdrawal.
- Do not use a consent checkbox as a substitute for a lawful basis where consent is not appropriate.

### 10.5 Portability and objection
Where applicable, provide portable data in a commonly used format and a way to object to eligible processing. Explain limitations clearly and offer human assistance.

### 10.6 Complaints
Publish the privacy contact and regulator escalation route applicable to the user's country. Do not invent a regulator contact or claim a complaint has been filed when it has not.

## 11. Retention and deletion schedule

A formal schedule must be approved by jurisdiction and legal counsel before public launch. The following are proposed design defaults, not current database behavior or legal advice.

| Data | Proposed default | Exceptions |
|---|---|---|
| Live driver GPS | Active trip only; clear on terminal trip state | Short incident preservation hold |
| Raw location diagnostics | Minimum practical period, then delete/aggregate | Security investigation or legal hold |
| Trip chat | Defined support/dispute window; then delete or minimize | Safety/legal hold |
| Notifications | Short operational period; user-visible expiry | Required security/financial notice |
| Profile | While account active; deletion workflow on closure | Legal obligations and active disputes |
| Driver identity documents | Only while needed for eligibility and legally required period | Regulatory or incident hold |
| Vehicle verification evidence | While vehicle is eligible plus justified dispute/record period | Insurance/regulatory requirements |
| Booking records | Applicable transport, consumer and accounting period | Active dispute or safety investigation |
| Payment records | Applicable financial/accounting retention | Fraud, chargeback and legal hold |
| Safety reports | Defined safety case and limitation period | Active investigation or legal hold |
| Security logs | Short, risk-based period with restricted access | Active security incident |
| Backups | Defined rotation and expiry; deletion propagates at backup expiry | Disaster recovery and legal hold |

Every retention category must specify:
- Data owner.
- Purpose.
- Start event.
- Retention duration and legal source.
- Deletion/anonymization method.
- Backup expiry.
- Legal-hold process.
- Evidence of deletion.

Do not invent a single universal retention period for all countries and all record types.

## 12. Data sharing and processors

Maintain a public and internal register of data recipients.

Potential recipient categories:
- Cloud hosting and database provider.
- Authentication/email provider.
- Payment provider.
- Map and geocoding provider.
- SMS/OTP provider.
- Customer support provider.
- Identity verification provider, if introduced.
- Analytics/crash reporting provider, if introduced.
- Emergency services or lawful authorities when necessary and permitted.

For each recipient record:
- Exact company and service.
- Data fields disclosed.
- Purpose and lawful basis.
- Processing location and transfer mechanism.
- Retention and deletion commitments.
- Security controls and breach notification obligations.
- Subprocessors.
- Contract and review date.

Do not claim TIMOVO has no third-party data sharing. The current map embed is already a third-party disclosure path for coordinates. The authentication, hosting and payment architecture also relies on external service providers.

No partner receives all user data by default. Use purpose-specific access, minimum fields and time limits.

## 13. Cross-border processing and global expansion

TIMOVO's global ambition requires a country-by-country privacy plan:
- Identify where users, drivers, servers and processors are located.
- Map international data transfers.
- Determine local data residency and transfer restrictions.
- Use appropriate contractual and technical safeguards.
- Localize privacy notices and rights workflows.
- Assess local rules for location tracking, biometrics, identity checks, marketing, employment/contractor data, payment records and emergency disclosure.
- Appoint local privacy contacts or representatives where required.
- Keep a register of regulator obligations and filing deadlines.
- Avoid moving data between regions simply for convenience.

The current Supabase project is hosted in eu-west-1. That fact alone does not establish compliance for Nigeria or any other market. Hosting region, transfer mechanism, processor contract and local law must be assessed together.

## 14. Privacy incident and breach response

A privacy incident includes unauthorized access, disclosure, loss, alteration or unavailability of personal data.

Response plan:
1. Detect and report internally through a verified channel.
2. Contain access without destroying evidence.
3. Identify affected systems, data categories, users, countries and time window.
4. Preserve audit evidence and establish an incident owner.
5. Assess likely harm and legal notification requirements.
6. Notify affected users and regulators within applicable deadlines where required.
7. Provide practical steps users can take to protect themselves.
8. Rotate credentials, revoke sessions or keys where appropriate.
9. Recover securely and validate that exposure is closed.
10. Complete a post-incident review and track corrective actions.

Do not conceal incidents, speculate publicly or claim no data was affected before investigation. Keep incident communications factual, timely and empathetic.

## 15. Privacy governance and accountability

Assign named accountable owners before launch:
- Privacy lead / Data Protection Officer where required.
- Security lead.
- Product owner.
- Database/platform owner.
- Driver operations lead.
- Passenger support lead.
- Finance/payment lead.
- Legal/privacy counsel for each operating jurisdiction.

Maintain:
- Data inventory and processing register.
- Privacy notices and consent records.
- Data protection impact assessments for high-risk processing.
- Processor/vendor register and contracts.
- Access reviews.
- Retention and deletion schedule.
- Data subject request log.
- Incident/breach register.
- Staff training and confidentiality obligations.
- Periodic privacy and security audits.

Founder access is not unlimited access. Emergency access must be reason-coded, time-limited and reviewed.

## 16. Privacy impact assessments required before new features

Complete an assessment before:
- Continuous or background location.
- Trip sharing with family or trusted contacts.
- Audio/video calling or recording.
- Liveness or biometric identity verification.
- Device fingerprinting or automated fraud scoring.
- Public driver/passenger profiles.
- AI analysis of messages, voice, photos or trip patterns.
- Marketing personalization based on location or behavior.
- New analytics or advertising SDKs.
- Cross-border data replication.
- New identity, payment or support vendors.

Assess necessity, proportionality, affected users, alternatives, data fields, access, retention, bias, user expectations, security, third-party disclosure and rights.

## 17. Technical implementation principles

No schema or code change is authorized by this document. Future implementation should be additive and preserve existing accounts, bookings, messages, verification history and payment references.

### 17.1 Database
- RLS on every exposed table.
- Least-privilege grants; remove broad DELETE/TRUNCATE only after all application dependencies are mapped and tested.
- SECURITY DEFINER functions must have strict caller authorization, safe search_path and narrow execution grants.
- Never authorize using user-editable metadata.
- Restrict privileged functions and service-role access.
- Audit sensitive reads and writes.
- Do not create public views that bypass intended RLS protections.
- Separate public profile data from private account data.
- Minimize free-text personal data.

### 17.2 Storage
- Private buckets for identity and sensitive evidence.
- Public bucket only for information users knowingly choose to publish.
- Server-side file validation and malware scanning where practical.
- Short-lived signed URLs for private files.
- No raw private object paths in public API responses.
- Access logs and retention/deletion controls.
- Verify storage object policies separately from database RLS.

### 17.3 Logs and analytics
- Redact email, phone, access tokens, OTPs, exact coordinates, identity-document paths and message bodies.
- Avoid query strings containing personal data.
- Aggregate or coarsen location where precise coordinates are unnecessary.
- Set log retention and restricted access.
- Do not send private trip content to analytics or crash reporting.
- Disable session replay on screens containing identity, payment, message or location data unless a specific privacy-reviewed redaction design is proven.

### 17.4 Notifications
- Use minimal lock-screen previews.
- Avoid showing pickup/destination, phone numbers, identity details or sensitive report content in notification text.
- Let users control optional promotional notifications separately from essential trip/security notices.
- Do not treat a notification row as proof that a human saw a message.

## 18. User-facing privacy centre

Proposed sections:
1. What TIMOVO collects.
2. Why each category is needed.
3. Who can see it.
4. Location sharing controls and current status.
5. Public profile/photo visibility.
6. Marketing and optional analytics choices.
7. Download my data.
8. Correct my information.
9. Close my account and request deletion.
10. Privacy questions and complaints.
11. Third-party service providers.
12. Current privacy notice version and last updated date.

The interface should use plain language, accessible design, low-bandwidth support and no dark patterns.

## 19. Verification and test plan

Use synthetic test accounts and a test environment. Do not inspect real users' private data.

1. Passenger A cannot read Passenger B's profile or trip messages.
2. Driver A cannot read Driver B's private verification documents.
3. Unassigned drivers cannot read a passenger's precise trip location.
4. Assigned passenger cannot read driver location after trip terminal state.
5. Stale location is clearly marked and never represented as current.
6. Public profile-photo URLs behave exactly as the notice describes.
7. Private document URLs expire and cannot be used by unrelated users.
8. Staff without verification role cannot open identity documents.
9. Notifications do not expose sensitive fields in previews.
10. Trip chat retention/deletion works after its published window.
11. Data export contains only the requesting user's permitted information.
12. Account closure removes or anonymizes eligible data and records lawful exceptions.
13. Legal hold preserves only the scoped evidence and has an expiry/review.
14. Deletion propagates through backups according to the published schedule.
15. Third-party map requests disclose only the documented fields.
16. Analytics and logs contain no secrets or precise coordinates unless explicitly justified.
17. A user can withdraw optional consent and the system stops the corresponding optional processing.
18. Privacy incident tabletop exercise validates ownership and notification workflow.

## 20. Launch gates

Do not publicly launch until:
- Privacy notice matches actual data flows.
- Public profile-photo visibility is clearly disclosed or redesigned.
- Exact coordinate disclosure to the map provider is assessed and explained.
- Location sharing is trip-scoped, visible, stoppable and reliably cleared.
- Stale location behavior is fixed and tested.
- Private document storage and staff access are reviewed.
- Sensitive table grants, including TRUNCATE, are hardened safely.
- Message, notification, location and document retention schedules are approved.
- Data access/correction/deletion request workflow exists.
- Processor and cross-border transfer register is complete.
- Incident/breach response and privacy ownership are assigned.
- High-risk features have documented impact assessments.
- Backup/restore and deletion propagation are proven.

## 21. Explicit non-implementation statement

This document is a read-only audit and proposed programme:
- No personal data was read from user rows.
- No identity document, message body or precise location record was opened.
- No user consent, privacy setting or account was changed.
- No data was exported, deleted, anonymized or moved.
- No storage object or bucket policy was changed.
- No database schema, RLS policy, grant or RPC was changed.
- No map provider or third-party integration was changed.
- No code or deployment was changed.

**Final standard:** TIMOVO should earn trust by collecting less, protecting more, explaining clearly and respecting people's choices. Global growth must never come at the cost of treating people's personal information as company property without limits.
