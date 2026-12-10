# TIMOVO Platform Trust, Fraud Prevention and Identity Protection Specification

Date: 2026-12-09  
Repository: `XpensiveMide/Timovo`  
Branch: `feature/timovo-live-trip-map`  
Status: Product, security and operations specification — proposed, not implemented  
Scope: Passenger, driver, fleet, company and administrator trust controls; identity verification; account abuse; booking and payment fraud; evidence handling; fair enforcement and appeals.

## 1. Purpose and trust principles

TIMOVO must make it difficult to impersonate another person, misuse an account, manipulate a booking, steal a payment or abuse another platform participant. At the same time, fraud controls must not punish honest users simply because they have a new phone, weak network, unusual travel pattern or limited documentation.

The operating principles are:

1. **Verify proportionately:** request only the evidence needed for the service and risk level.
2. **Protect accounts:** authentication, session security and recovery are the foundation of trust.
3. **Verify people and vehicles separately:** a verified driver is not automatically proof that every vehicle they use is approved.
4. **Authoritative decisions:** server-side checks, not browser UI or AI scores, control identity, booking, payment and access decisions.
5. **Least privilege:** staff and administrators see only the information required for their assigned task.
6. **Evidence, not suspicion:** risk signals trigger proportionate review, not automatic guilt.
7. **Fair treatment:** explain consequential decisions where safe and lawful, allow correction and appeal, and protect reporters from retaliation.
8. **Preserve records:** do not destroy bookings, payment evidence, safety reports or verification history as a shortcut to account cleanup.
9. **Honest capability:** never claim an identity, document, payment, background check, emergency response or fraud-detection capability that has not actually been implemented and tested.

This specification does not mean TIMOVO currently has automated fraud detection, biometric verification, document authenticity services, device fingerprinting, sanctions screening or a staffed fraud team.

## 2. Threat model and abuse scenarios

Design controls against realistic scenarios, including:

- Account creation using false or stolen identity information.
- Password reuse, phishing, credential stuffing and account takeover.
- SIM swap or loss of access to a registered email/phone.
- Fake driver, passenger, company or fleet profiles.
- Reuse or alteration of another person's identity or licence documents.
- A verified driver using an unapproved or substituted vehicle.
- Stolen, cloned or misleading vehicle registration details.
- Fake bookings intended to locate, harass or waste a driver's time.
- Fare manipulation, off-platform payment pressure and false fare disputes.
- Duplicate checkout attempts, payment-reference reuse and chargeback abuse.
- Fake proof of delivery, recipient impersonation or parcel diversion.
- Referral, coupon, rating or review manipulation.
- Staff misuse of identity documents, trip data or admin privileges.
- Malicious attachments, phishing links and social engineering through chat.
- Coordinated harassment, discriminatory abuse, false reports or retaliation.

Threat controls must be reviewed for both passenger and driver risks. Drivers can be victims of fraud, threats, false claims and payment abuse; passengers can be victims of impersonation, unsafe vehicles, harassment and theft.

## 3. Account identity and authentication

### Required baseline
- Unique account per person; prohibit shared driver/admin logins.
- Email confirmation and secure password-reset flows.
- Rate limits and abuse protection for sign-up, sign-in, reset, confirmation resend and sensitive account changes.
- Generic responses where revealing account existence would create an enumeration risk.
- Strong password policy enforced by the authentication service, not just browser validation.
- Session revocation and recovery guidance for lost or stolen devices.
- Secure redirect allow-list for authentication and recovery links.
- MFA required for administrators and staff before privileged operations are enabled.
- Step-up authentication for high-risk changes such as changing account email, payout destination or recovery factors.
- Notify users of important security changes through a verified channel when supported.

The prior authentication review confirmed useful role protections and recovery flows, but dashboard-level settings such as MFA enforcement, rate limits, CAPTCHA, SMTP, session lifetime, redirect allow-list and password policy were not verifiable through the available project metadata. Verify these before launch. Do not assume a client-side password length check is a security boundary.

### Account recovery
- Do not let support staff change an account's email or phone solely because a caller knows public profile details.
- Use the identity provider's verified recovery process and additional checks proportionate to the risk.
- Provide a lost-device/session-revocation path.
- Record security-sensitive recovery events with restricted access.
- Do not disclose whether a target account exists to an unauthenticated requester.
- Escalate suspected account takeover and temporarily restrict sensitive actions where necessary, with a clear recovery route.

## 4. Driver, vehicle, fleet and company verification

### Driver verification
The existing workflow reviews four document categories: identity, driver's licence, vehicle registration and insurance, with at least one vehicle record required for approval. Preserve this gate and improve it carefully.

Proposed improvements:
- Verify identity-document ownership and validity through an authorised process or vetted provider where available.
- Check name consistency and document expiry; handle legitimate name changes through a controlled correction process.
- Confirm the driver's licence is appropriate for the service and vehicle class.
- Record reviewer, decision, reason, timestamps and document version in an append-only review history.
- Provide clear rejection reasons and a safe resubmission route.
- Recheck expired or materially changed documents before the driver can accept relevant trips.
- Do not describe a document as independently authenticated if it was only visually reviewed by staff.

### Vehicle verification
- Verify each vehicle individually, separately from the driver.
- Capture make, model, colour, plate, vehicle class and current photographs as appropriate.
- Check ownership or documented authority to operate the vehicle.
- Review registration, insurance, roadworthiness and any service-specific requirements.
- Record inspection date, reviewer, evidence, expiry and restrictions.
- Bind the exact approved vehicle to each booking and require passenger confirmation before pickup.
- A substitution must create a new proposal and require passenger reconfirmation.
- Do not allow a driver approval badge to imply that every vehicle they might use is approved.

### Fleet and corporate accounts
- Verify the organisation and the authority of the person creating its workspace.
- Distinguish company owner, administrator, travel coordinator, employee and finance roles.
- Use individual user accounts, invitations and offboarding; no shared credentials.
- Confirm a fleet owner's authority over each vehicle and the driver-vehicle agreement.
- Keep company billing access separate from access to employee trip details.
- Do not grant company admins access to personal passenger conversations or continuous live location.

## 5. Passenger and booking integrity

- Require authenticated users for booking creation and sensitive changes.
- Validate pickup, destination, service type and exact active city/state/country pair on the server.
- Confirm the requested service is actually operational in that area; a city directory flag alone is not coverage.
- Apply request throttles and duplicate-submission protection.
- Use idempotency keys bound to user, action and request intent; do not rely on a newly generated browser key for each click.
- Prevent unauthorised booking edits, reassignment, fare changes and status transitions.
- Keep an auditable lifecycle for creation, offer, acceptance, cancellation, assignment and completion.
- Detect repeated fake requests as a signal for review, not automatic permanent suspension.
- Provide cancellation rules before confirmation and apply them consistently to both parties.
- Do not reveal a driver's precise location to unrelated users or before a legitimate assignment.

## 6. Fare and payment fraud prevention

### Fare integrity
- Driver proposes the fare through the existing offer model; the passenger or authorised company user explicitly accepts.
- Server loads and validates the offer and accepted amount; never trust a client-submitted fare.
- Display the agreed fare and any lawful, disclosed additional charges before payment.
- Keep an immutable future fare-event history for offers, acceptance, adjustments and refunds.
- Require a new explicit acceptance for material fare or destination changes.
- Do not permit staff to silently rewrite a completed fare.

### Payment integrity
- Verify checkout ownership, booking state, driver assignment, agreed fare and currency on the server.
- Verify provider signatures and independently verify transaction details with the payment provider.
- Use a durable idempotency model and database-enforced protection against concurrent duplicate checkout attempts.
- Reconcile late provider success, cancellation and refund states; never mark a refund complete before provider confirmation.
- Prevent a second successful charge for the same booking unless a clearly defined additional-payment flow exists.
- Reconcile provider settlements and internal payment records.
- Restrict payment metadata and audit access; never store raw card numbers or CVV.
- Give users a durable receipt and payment status.

**Known launch blockers from the prior Paystack review:** a successful attempt does not currently block another checkout for the same booking; concurrent checkout calls can create separate attempts; stale pending attempts may be marked failed before a late provider success; webhook conditional updates may not verify affected-row count; and a successful payment after cancellation is not automatically reconciled/refunded. These must be fixed and tested before real-money scale or corporate billing. No payment was initiated in this review.

## 7. Parcel and delivery trust

For parcel and logistics services:
- Capture a structured description, quantity, dimensions/weight where relevant, packaging and handling needs.
- Prohibit unlawful, dangerous, regulated or otherwise unsupported cargo under a reviewed policy.
- Require sender and recipient contact/identity checks proportionate to parcel value and risk.
- Use a one-time delivery code or other secure recipient confirmation where appropriate; do not expose the code to unrelated users.
- Record collection and delivery evidence with timestamps and authorised access.
- Use proof of custody for handovers or multi-leg delivery.
- Define lost, damaged, refused, undeliverable and return-to-sender workflows.
- Do not treat a driver-uploaded photograph alone as conclusive proof that the correct recipient received the parcel.
- Define declared-value, insurance and liability terms before accepting higher-value goods.
- Do not promise parcel insurance unless a valid policy actually covers the shipment.

## 8. Risk signals and proportionate response

Possible signals for review include:
- Repeated failed authentication or recovery attempts.
- Sudden changes to verified contact or payout details.
- Repeated duplicate booking/payment attempts.
- Many accounts using the same suspicious contact or payment instrument.
- Unusual booking cancellation patterns.
- Repeated reports supported by consistent evidence.
- Repeated vehicle identity mismatches.
- Provider-confirmed payment disputes or chargebacks.
- Unusual staff access to sensitive records.

Controls:
- Combine signals with context; avoid single-signal automatic sanctions.
- Use graduated responses: additional verification, temporary limits, manual review, restricted feature access, temporary suspension, or removal for substantiated serious abuse.
- Give the user a way to correct inaccurate information.
- Keep emergency and safety guidance available even when an account is restricted.
- Do not reveal detection thresholds or sensitive anti-abuse logic in a way that enables evasion.
- Review false-positive rates and disparate impact across device types, connectivity conditions and user groups.
- Never use race, ethnicity, religion, disability, sex, political belief or other sensitive traits as fraud proxies.

## 9. AI boundaries

AI may assist with:
- Extracting candidate fields from a document for human verification, where lawful and consented.
- Translating a support report.
- Grouping duplicate reports for human review.
- Highlighting inconsistencies for a trained reviewer.
- Drafting a user-facing explanation.

AI must not:
- Decide identity authenticity or driver eligibility without a validated process and accountable human review.
- Approve a driver, vehicle, payment, refund, company account or insurance claim on its own.
- Permanently suspend an account solely from a model score.
- Infer criminality or intent from location, language, accent, identity or travel patterns.
- Generate or invent verification evidence.
- Expose private identity documents or chats to an unrestricted model.
- Automatically accuse a passenger or driver of fraud.

All AI-assisted outputs must be labelled internally, traceable to the evidence used, reviewable and correctable. Human reviewers own consequential decisions.

## 10. Administrator, staff and insider controls

- Require MFA for all privileged accounts.
- Use named individual admin accounts and role-based access.
- Separate driver verification, payment operations, safety investigations and platform configuration where staffing permits.
- Use narrow server-side RPCs for sensitive decisions; do not allow broad direct table updates where a narrow action is sufficient.
- Log who accessed or changed sensitive verification, payment and safety records, and why.
- Use append-only decision events for approvals, rejections, sanctions and appeals.
- Restrict document downloads and prevent public links.
- Revoke staff access promptly when roles change or employment ends.
- Require dual review for high-impact actions such as changing payout destinations, overriding verification or issuing exceptional refunds.
- Periodically review admin membership and unusual access.
- Never use a shared “super admin” login.

The prior admin review found that privileged RPCs check membership against the admin allow-list, but document review uses a broad update policy that could allow unrelated metadata fields to be altered. Prefer a narrow review RPC and append-only review event. Existing safeguards should be preserved, not bypassed.

## 11. Evidence, retention and privacy

- Collect only evidence relevant to the specific verification, payment, safety or fraud case.
- Keep identity documents in private storage; never put them in the public profile-photo bucket.
- Apply server-side file size and MIME restrictions, malware checks where supported and authorised upload/download paths.
- Avoid collecting full payment credentials, contact lists, call logs or continuous location for fraud analytics.
- Separate operational fraud evidence from general product analytics.
- Restrict access to case evidence and log staff access.
- Define retention periods, legal holds, deletion and user-rights processes with legal advice.
- Preserve records required for an active dispute or legal obligation; do not retain everything indefinitely by default.
- Ensure account closure does not silently destroy evidence needed for a live payment or safety case.
- Publish a privacy notice that accurately describes verification, fraud review, providers, data sharing and user rights.

The existing privacy and storage reviews identified missing visible privacy/terms entry points, no clearly identified consent-recording flow by public schema name scan, public profile-photo URLs, and missing server-side upload restrictions on the private driver-document bucket. Resolve these foundations before expanding identity or fraud data collection.

## 12. User reporting, decisions and appeals

Users should be able to report:
- Suspected account takeover or impersonation.
- Fake driver, passenger, vehicle or company identity.
- Payment or fare manipulation.
- Parcel theft, diversion or false delivery evidence.
- Harassment, threats, discrimination or retaliation.
- Staff misconduct or privacy misuse.

Every accepted report should receive a durable case reference and retrievable status. Do not claim a case has been reviewed because a notification was created.

For consequential decisions:
- Preserve relevant evidence and the decision history.
- Explain the material reason to the affected user where safe and lawful.
- Provide a correction or appeal path.
- Use a reviewer who was not solely responsible for the original decision where feasible.
- Apply proportionate restrictions and time limits.
- Do not disclose reporter identity or sensitive evidence unnecessarily.
- Protect good-faith reports from retaliation.

The existing support specification notes that a staffed 24/7 response capability has not been demonstrated. Publish only contact channels and hours that are actually staffed.

## 13. Monitoring and operational metrics

Track privacy-preserving aggregate measures:
- Account takeover reports and confirmed recoveries.
- Verification completion, rejection reasons and appeal outcomes.
- Vehicle mismatch incidents.
- Duplicate payment attempts and provider reconciliation exceptions.
- Chargebacks, refunds and unresolved payment cases.
- Fake booking patterns and false-positive review outcomes.
- Parcel delivery disputes and proof-of-delivery exceptions.
- Admin access reviews and overdue privileged accounts.
- Time to acknowledge and resolve cases, only where a real support rota exists.

Metrics must not become incentives to reject more users, suppress reports or over-collect identity data. Review fairness and false positives alongside fraud loss.

## 14. Implementation sequence

### Phase 0 — security and recovery foundations
- Complete a verified backup/restore process before high-risk schema changes.
- Confirm Supabase Auth settings and enforce administrator MFA.
- Review redirect allow-list, rate limits, session controls and account recovery.
- Add privacy notice, terms and consent/version records after legal review.
- Fix private document upload limits and orphan-file cleanup safely.
- Narrow privileged document-review operations and add audit history.

### Phase 1 — identity and vehicle assurance
- Strengthen human document-review procedures.
- Add vehicle-level inspection and booking-bound vehicle confirmation.
- Define re-verification and expiry handling.
- Test account recovery and suspected takeover flows.

### Phase 2 — booking and payment integrity
- Fix checkout idempotency and concurrent-attempt races.
- Reconcile late payment success, cancellation and refunds.
- Add booking lifecycle and fare-event audit history.
- Test duplicate booking and payment scenarios with provider test mode only.

### Phase 3 — trust operations
- Establish a real case-review rota, escalation ownership and appeals.
- Add restricted case evidence access and staff audit.
- Pilot proportionate risk signals with manual review.
- Measure false positives and user harm.

### Phase 4 — carefully governed automation
- Consider provider-backed document checks or AI-assisted review only after cost, privacy, accuracy and legal assessment.
- Keep human approval for consequential decisions.
- Expand only when local operations and support are demonstrably ready.

## 15. Release acceptance checklist

- [ ] Auth settings and recovery controls are verified in the actual project configuration.
- [ ] Administrator/staff MFA is enforced and tested.
- [ ] Account takeover and lost-device recovery scenarios pass.
- [ ] Driver identity and each vehicle are reviewed separately.
- [ ] Vehicle is bound to the booking and passenger approval is required.
- [ ] Exact service-area and driver eligibility are checked server-side.
- [ ] Duplicate booking and payment races are prevented.
- [ ] Late payment, cancellation and refund reconciliation are tested.
- [ ] Sensitive documents are private, size/MIME restricted and access logged.
- [ ] Staff access is least-privilege, named and audited.
- [ ] Risk signals do not cause automatic irreversible punishment.
- [ ] Users can challenge incorrect verification or fraud decisions.
- [ ] Privacy notice, consent, retention and account-closure rules are reviewed and implemented.
- [ ] Support channels and response promises match real staffing.
- [ ] Existing accounts, bookings, messages, verification and safety evidence are preserved.
- [ ] Pilot rollback and incident-response procedures are rehearsed.

## 16. Current-state and change boundary

Prior read-only reviews found useful baseline controls: Supabase Auth registration/sign-in/recovery flows, database-protected role assignment, admin allow-list checks, private driver-document storage and server-side Paystack signature/provider verification. They also identified unverified Auth dashboard settings, missing visible privacy/consent foundations, incomplete document upload restrictions and cleanup, broad document-review update permissions, and payment idempotency/reconciliation gaps.

This document is a proposed specification only. No code, database schema, account, identity document, payment, secret, admin permission, provider integration, production configuration or deployment was changed.
