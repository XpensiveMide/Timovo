# TIMOVO Fraud Prevention, Identity Verification and Account Security Programme

**Date:** 8 December 2026  
**Repository:** `XpensiveMide/Timovo`  
**Development branch:** `feature/timovo-live-trip-map`  
**Status:** Read-only audit and proposed security programme — not implemented  
**Scope:** Nigeria-first pilot, designed for jurisdiction-specific expansion  
**Change boundary:** Documentation only. No account, authentication setting, identity document, driver, vehicle, booking, payment, notification, database, code, storage or deployment was changed.

## 1. Executive commitment

TIMOVO must be a platform where a genuine passenger can book confidently, a genuine driver can earn without impersonation or fraud, and the company can detect abuse without treating every user as suspicious.

This programme addresses:
- Fake driver accounts and identity substitution.
- Stolen accounts, password reuse and account takeover.
- Fake or altered verification documents.
- Vehicle impersonation and unauthorized vehicle substitution.
- Passenger account abuse and fraudulent bookings.
- Fare manipulation, payment scams and refund fraud.
- Social engineering, OTP theft and fake TIMOVO support agents.
- Referral, incentive, cancellation and rating manipulation.
- Insider misuse of privileged access.
- Automated bots, spam and denial-of-service abuse.
- Data theft, privacy abuse and suspicious account access.

**Principle:** verify what matters, protect accounts proportionately, detect suspicious patterns, give users a way to recover and appeal, and never confuse a risk signal with proof of wrongdoing.

## 2. Current verified technical foundation

Read-only review covered the feature-branch frontend, relevant Supabase schema, RLS policies, selected function inventory and existing driver-verification/security documentation. No personal account records or private identity documents were inspected.

### 2.1 Authentication in the current frontend
The current frontend uses Supabase Auth:
- Email/password sign-up through `signUp`.
- Email/password login through `signInWithPassword`.
- Email confirmation handling and resend confirmation.
- Password reset email through `resetPasswordForEmail`.
- Password update through `updateUser`.
- Client-side password minimum currently checks eight characters.

Important limitations:
- The eight-character check in the browser is not a complete server-side password policy.
- The frontend flow reviewed does not demonstrate a complete multi-factor authentication enrolment and enforcement journey.
- The UI does not prove that compromised-password protection is enabled. The earlier Supabase security review recorded this protection as disabled.
- No dedicated user-facing active-session/device management or security-event history was demonstrated in the reviewed frontend.
- Email confirmation is present, but it does not by itself prove that a phone number, driver identity or payment method belongs to the account holder.

### 2.2 Profiles and role protection
The `profiles` table contains user ID, name, phone, role, avatar URL and timestamps. RLS allows users to view and update their own profile. Database triggers named `protect_profile_role` and `protect_profile_system_fields` exist to protect selected fields. Do not assume a client-side role selector is authoritative; role changes must remain server-controlled and tested.

### 2.3 Driver verification
The current driver model includes:
- `drivers`: verification status, availability, vehicle arrangement and operating city/state.
- `driver_verification_documents`: document type, private object path, review status, reviewer and timestamps.
- `vehicles`: driver ID, type, make/model and plate number.
- `admin_users`: allow-listed admin membership.

The documented approval path requires four driver-level document categories—identity, licence, vehicle registration and insurance—and at least one vehicle record. Availability is gated by approved driver status, eligible vehicle arrangement and active service city.

The current document upload UI checks file type and size in the browser, but browser checks can be bypassed. Storage policy, server-side content validation and reviewer process must be the actual controls.

### 2.4 Database authorization foundation
The inspected RLS policies include:
- A user can read their own profile.
- A user can update their own profile, with triggers protecting selected system fields.
- Drivers can submit and read their own verification documents.
- Admins can review driver verification documents.
- Drivers can view/update their own driver row, subject to protective database triggers.
- Driver vehicle records are scoped to the owning driver for current direct table operations.
- Booking visibility is scoped to booking participants or eligible local drivers.
- Payment attempts are visible to the payer.
- Admin membership is checked against `admin_users`.

The RPC inventory includes `admin_set_driver_verification`, `admin_review_trip_safety_report`, `driver_set_availability`, `driver_set_service_area`, `driver_set_vehicle_arrangement`, `customer_accept_driver_offer` and booking lifecycle functions. Several are SECURITY DEFINER. Their internal authorization and narrow execution grants are critical and must be reviewed before changes.

### 2.5 Payment attempts
The `trip_payment_attempts` table includes booking, payer, provider, provider reference, idempotency key, amount, currency, status, refunded amount, failure code and timestamps. This is a useful payment-attempt record.

It does not, by itself, prove that:
- A live payment provider is configured and enabled.
- Provider webhooks are verified and replay-protected.
- Payment settlement and bank reconciliation are complete.
- Refunds are fully authorized and reconciled.
- There is a complete immutable financial ledger.

Do not enable or advertise payments on the strength of a table existing.

## 3. Threat model

| Threat | Potential harm | Primary controls |
|---|---|---|
| Fake driver identity | Passenger safety risk, fraud | Identity checks, liveness where lawful, human review, vehicle binding |
| Stolen account | Unauthorized bookings, profile/data abuse | MFA, session controls, risk alerts, recovery |
| Forged documents | Unqualified or unauthorized driver | Authenticity checks, expiry tracking, reviewer audit |
| Vehicle substitution | Passenger enters wrong vehicle | Per-vehicle approval and booking snapshot |
| Fake support agent | OTP theft, payment fraud | In-app verified support identity, anti-phishing education |
| Payment manipulation | Loss, double charge, false refund | Provider verification, idempotency, ledger and reconciliation |
| Fake booking/bot | Driver time loss, platform load | Rate limits, abuse scoring, challenge escalation |
| Referral/reward abuse | Financial leakage | Eligibility rules, event ledger, anomaly review |
| Insider misuse | Identity/data exposure, unfair decisions | Least privilege, audit logs, dual control |
| SIM swap/phone takeover | Account takeover | MFA options, recovery safeguards, change notifications |
| Rating/cancellation collusion | Unfair marketplace behavior | Pattern detection, fair review, appeals |
| Malicious file upload | Malware, data exposure | Server-side file validation, scanning, private storage |

Threats must be prioritized by likelihood, impact, detectability and ability to recover. Do not build invasive surveillance simply because a risk is technically possible.

## 4. Identity assurance: different levels for different actions

A single “verified” badge must not imply that every possible identity, vehicle, payment or background check has been completed.

Proposed assurance levels:

### Level 0 — Account created
- Auth account exists.
- Email confirmation completed where required.
- User has accepted current terms and privacy notice.
- No driver eligibility is implied.

### Level 1 — Contact verified
- Email verified.
- Phone verified through a provider-backed one-time code if phone verification is introduced.
- Phone change requires re-verification and notification to existing trusted channels.
- Do not treat possession of a SIM as proof of legal identity.

### Level 2 — Driver identity reviewed
- Required identity document submitted through private upload.
- Human reviewer checks legibility, consistency, expiry and authenticity using lawful sources/processes.
- Where appropriate and lawful, liveness/selfie comparison with a clear notice and alternative route for accessibility or technical failure.
- Record reviewer, date, method, result and reason code—not unnecessary document copies or free-form sensitive notes.
- Failed automated checks go to human review, not automatic rejection.

### Level 3 — Driver and vehicle approved
- Driving licence and required local operating documents reviewed.
- Insurance and vehicle registration checked for validity.
- Each individual vehicle separately approved.
- Vehicle owner/partner permission verified where applicable.
- Vehicle colour, make/model, plate, photos and required identifiers bound to the approved record.
- Expiry and re-verification schedule active.
- Passenger sees the exact approved vehicle assigned to the booking.

### Level 4 — Ongoing eligibility
- Driver remains eligible for the relevant city/service category.
- Expired or revoked documents trigger a fair review and, where legally required, pause dispatch until resolved.
- Periodic checks and incident-triggered review follow published rules.
- No hidden guarantee of safety or endorsement beyond checks actually performed.

Passengers should face proportionate account verification. Do not demand driver-level identity documents from every passenger unless a lawful, risk-based use case requires it.

## 5. Driver onboarding and document fraud prevention

### 5.1 Document submission
- Use private storage with least-privilege access.
- Generate storage paths server-side or enforce ownership and path constraints.
- Verify MIME type and actual file signature server-side.
- Set strict file size and page limits.
- Scan uploads for malware where practical.
- Reject executable or unsupported formats.
- Do not expose raw object paths or permanent public URLs.
- Use short-lived signed links for authorized review.
- Log privileged document access.

### 5.2 Human review
Reviewer checklist:
1. Document type matches the requested category.
2. Name and other required fields are consistent with the applicant.
3. Document appears authentic and legible.
4. Expiry date and jurisdiction are valid.
5. Required vehicle and insurance details match the actual vehicle.
6. Duplicate or suspicious submissions are checked without assuming guilt.
7. Decision and reason code are recorded.
8. Applicant can correct an upload or appeal a decision.

### 5.3 Document authenticity
Where lawful and accessible, use issuing-authority verification or approved verification partners. Do not claim that a document is verified merely because a reviewer can read it. Distinguish:
- Uploaded.
- Reviewed for completeness.
- Authenticity checked.
- Issuer confirmed.
- Approved for a specific purpose.

Never purchase or collect unnecessary sensitive data. Do not retain identity documents indefinitely without a lawful retention basis.

## 6. Vehicle and driver impersonation controls

This is a major passenger safety boundary.

Required before dispatch:
- Approved driver account.
- Approved individual vehicle.
- Valid vehicle registration and insurance as required locally.
- Owner/partner permission where driver does not own the vehicle.
- Exact make, model, type, colour and plate.
- Current vehicle photo where justified.
- Booking-bound immutable driver and vehicle snapshot.
- Reassignment workflow that forces fresh passenger confirmation.

A driver being approved does not mean every vehicle they add is approved. A vehicle being registered is not the same as being inspected or verified.

Do not allow an unapproved vehicle to become dispatch-eligible through a browser-only status change.

## 7. Account security for passengers and drivers

### 7.1 Authentication
Recommended phased controls:
- Keep email confirmation.
- Enforce a robust password policy server-side; encourage unique passwords and password managers.
- Enable compromised-password protection after compatibility testing.
- Offer MFA, with stronger MFA required for administrators and privileged staff.
- Support passkeys where the auth platform and devices reliably support them.
- Rate-limit login, signup, password reset and confirmation resend.
- Use generic recovery responses that do not reveal whether an email/phone has an account.
- Protect against credential stuffing and automated login attempts.
- Do not make SMS the only MFA/recovery option.

### 7.2 Session and device management
Provide:
- View of active sessions/devices where supported.
- Approximate last-used time and device/browser details, avoiding invasive fingerprinting.
- Sign out one session or all other sessions.
- Re-authentication for sensitive actions.
- Notification of new sign-in or credential changes through verified channels.
- Shorter sessions or stronger re-authentication for privileged admin roles.
- Server-side revocation after password reset, account recovery or suspected compromise.

Do not claim a device is uniquely identified based only on a browser user-agent string.

### 7.3 Sensitive actions
Require recent authentication or additional verification before:
- Changing email or phone.
- Changing password or MFA settings.
- Adding/changing payout destination once payouts exist.
- Requesting high-value refunds.
- Changing driver identity or vehicle ownership.
- Exporting sensitive personal information.
- Administering account restrictions or verification approvals.

Notify the account owner through a previously verified channel after sensitive changes.

## 8. Account recovery and takeover response

A safe recovery flow must not let an attacker use a newly changed phone number to take over the account.

Recommended flow:
1. User initiates recovery using an existing verified method.
2. Rate limits and risk checks are applied.
3. If a contact method was recently changed, require additional verification or a cooling-off period for high-risk actions.
4. Notify prior verified channels of the recovery request/change where lawful and safe.
5. Revoke or rotate active sessions and refresh tokens after confirmed compromise.
6. Freeze sensitive changes temporarily if risk warrants it, while preserving safe access to urgent support.
7. Provide a human recovery appeal path.
8. Record the case and actions in a restricted security event log.

Do not ask a user to send their password, OTP, recovery code, card PIN or full card details to support.

## 9. Anti-phishing and fake support prevention

TIMOVO must teach users one simple rule: **TIMOVO staff will never ask for your password, OTP, card PIN or recovery code.**

Controls:
- In-app support identity and verified case references.
- Official support domains and contact channels published in the app/site.
- No staff request for payment to a personal account.
- No WhatsApp/DM account treated as official merely because it uses the TIMOVO logo.
- Warnings before opening external payment links.
- Clear payment provider name and amount before authorization.
- Easy report path for fake accounts and suspicious messages.
- Public anti-scam page with examples of legitimate versus illegitimate contact.
- Staff training and internal policy against credential collection.

If WhatsApp or phone support is later introduced, verify it through an in-app directory and publish official numbers. Do not invent or expose personal staff phone numbers.

## 10. Booking, fare and marketplace abuse

Protect the open marketplace model without making legitimate booking difficult.

### 10.1 Fake bookings and spam
- Rate-limit booking creation by account, device/session and network risk signals.
- Use progressive friction: silent risk scoring, temporary cooldown or challenge only when warranted.
- Detect repeated no-shows, duplicate requests and rapid create/cancel patterns.
- Avoid hard blocks based solely on shared IP addresses, public Wi-Fi or device model.
- Preserve a human appeal for users incorrectly flagged.

### 10.2 Fare manipulation
- Server validates numeric amount, currency, service category and permitted fare bounds.
- Passenger sees full agreed fare before acceptance.
- Driver cannot silently alter accepted fare.
- Fare changes require explicit passenger consent and auditable reason.
- No hidden fees or off-app coercion.
- Repeated abusive offer patterns can be reviewed, but driver pricing autonomy must be respected.

### 10.3 Cancellation abuse
- Distinguish legitimate safety cancellations from opportunistic abuse.
- Do not penalize a user for refusing a mismatched driver or vehicle.
- Detect coordinated cancellation patterns with context.
- Publish any cancellation fee before confirmation and only charge where legally and operationally supported.
- Provide appeal for disputed penalties.

### 10.4 Referral and reward abuse
Before incentives launch:
- Define who qualifies and when a reward becomes earned.
- Use completed, legitimate trips—not signup alone—as the basis for high-value rewards.
- Detect self-referrals, linked-account farms and circular trips proportionately.
- Use an append-only reward ledger.
- Require dual approval for manual financial adjustments.
- Provide a review and appeal path.
- Do not claw back earned value without clear rules and evidence.

## 11. Payment and refund fraud controls

Payment attempts already have fields for provider reference and idempotency key. This is a foundation, not proof of a complete payment system.

Before accepting live money:
- Select a regulated, supported payment provider for each jurisdiction.
- Create payment intent server-side.
- Verify webhook signatures and provider event authenticity.
- Reject replayed events and process idempotently.
- Reconcile provider event, payment attempt, booking and internal ledger.
- Never trust client-reported “success”.
- Do not store card numbers, CVV, PIN or OTP.
- Keep payment and refund permissions separate from general support.
- Require dual control for exceptional manual refunds.
- Maintain immutable transaction and refund events.
- Provide a clear receipt and dispute process.
- Monitor unusual payment velocity, repeated failures and refund patterns.

Never ask users to pay into a driver's or staff member's personal account as a workaround for a failed in-app payment.

Cash journeys, if supported, still require clear fare agreement, receipt/status recording and fraud controls. Do not represent cash as escrow or platform-guaranteed payment.

## 12. Abuse detection: proportionate and explainable

Risk signals may include:
- Repeated failed logins or password resets.
- Unusual account recovery shortly before a high-value action.
- Repeated document resubmission with conflicting details.
- Multiple accounts sharing a high-risk verified payment instrument, where lawful.
- Unusual booking/cancellation velocity.
- Repeated location or trip patterns inconsistent with a claimed booking.
- Duplicate device/session patterns combined with other evidence.
- Repeated referral loops or reward anomalies.
- Confirmed provider fraud signals.

Rules:
- One signal rarely proves fraud.
- Shared devices, families, cybercafés, public Wi-Fi and low-cost phones are common and must not automatically cause rejection.
- Do not infer sensitive characteristics.
- Do not use protected traits or proxies as a fraud shortcut.
- Explain account restrictions in plain language where safe and lawful.
- Provide a route to correct false positives.
- Review detection quality across cities, devices, network quality and user groups.

Start with transparent rules and human review. Add machine-learning risk scoring only when sufficient quality data, governance, explainability, monitoring and appeal mechanisms exist.

## 13. Administrator and insider security

Administrator accounts have high impact. Controls:
- MFA required.
- Separate named staff accounts; no shared admin login.
- Least-privilege roles: document reviewer, safety handler, support agent, finance reviewer, city operator, security administrator and super-admin.
- Dual approval for high-impact actions such as payout destination changes, exceptional refunds, permanent bans and bulk data exports.
- Audit log for reads of sensitive documents and changes to verification/status.
- Re-authentication for privileged actions.
- Alert on unusual access, bulk exports or repeated failed admin sign-ins.
- Periodic access review and immediate revocation when staff leave.
- No production secrets in browser code or shared documents.
- Break-glass access is time-limited, reason-coded and reviewed after use.

Admin membership in `admin_users` should not automatically grant every staff member unrestricted access to every sensitive table.

## 14. Data protection and privacy

- Collect only information needed for the stated service and lawful checks.
- Publish purpose, retention and sharing information before collection.
- Restrict identity documents and evidence to authorized roles.
- Avoid raw document links in notifications or analytics.
- Encrypt sensitive data in transit and at rest.
- Use short-lived signed URLs for private objects.
- Keep access logs for sensitive records.
- Define retention/deletion schedules by data class and jurisdiction.
- Provide a process for access, correction and deletion requests, subject to lawful retention.
- Never sell identity documents, precise trip locations or security signals.
- Do not use location for unrelated ad targeting.
- Conduct a privacy impact assessment before liveness, biometrics, device risk or large-scale fraud analytics.

Biometric checks are sensitive and should not be introduced merely because they are fashionable. Assess necessity, proportionality, alternatives, bias, retention and local law first.

## 15. Technical controls and proposed additive architecture

Logical proposal only. No schema changes authorized.

Potential entities:
- `security_events`: account, event type, timestamp, source and minimal risk metadata.
- `user_sessions`: session reference, device label, created/last-used/revoked timestamps where supported by auth provider.
- `account_recovery_cases`: requester, verification state, owner, status and audit references.
- `identity_verification_cases`: subject, level, provider/reference, reviewer, decision, reason code and expiry.
- `identity_document_versions`: private object reference, type, version, validation result and retention.
- `vehicle_verification_cases`: vehicle ID, required checks, reviewer, status, expiry and audit history.
- `risk_events`: typed risk signals with source, confidence and expiry.
- `risk_reviews`: human reviewer, evidence references, decision and appeal status.
- `account_restrictions`: scope, reason code, start/end, reviewer, appeal and restoration state.
- `payment_ledger_entries`: append-only provider-backed financial movements once a full ledger is designed.
- `admin_audit_events`: privileged read/change, actor, target, reason and timestamp.
- `verification_provider_events`: signed provider response references and idempotency data.

Do not create all tables immediately. Map each requirement to existing auth, driver, document, vehicle, booking, payment and safety records first. Preserve existing account IDs and history. Use additive migrations only after backup/restore and migration provenance are established.

### 15.1 Authorization requirements
- Server-side authorization for every privileged operation.
- RLS on user-accessible tables.
- Narrow RPC execution grants.
- Explicit caller, ownership, role and state checks in SECURITY DEFINER functions.
- Fixed safe search_path for SECURITY DEFINER functions.
- No client-supplied user ID treated as proof of identity.
- No client ability to set role, verification, payment status, risk score or restriction state.
- No broad authenticated DELETE/TRUNCATE on sensitive tables.
- No service-role key in frontend.
- Audit sensitive reads and writes.
- Test anonymous, unrelated passenger, unrelated driver, normal authenticated and admin roles separately.

### 15.2 Upload security
- Private bucket.
- Server-enforced owner path.
- File signature/MIME validation.
- Malware scanning where feasible.
- Size/page limits.
- Signed short-lived review access.
- Quarantine until checks pass.
- Retention and secure deletion.
- No public listing or bucket enumeration.

## 16. Security testing plan

Use isolated test accounts and test environment. Do not attack real users or production services.

Authentication:
1. Repeated invalid login triggers safe rate limiting.
2. Password reset does not disclose account existence.
3. Old session is revoked after confirmed account takeover.
4. MFA recovery cannot be bypassed by changing phone number alone.
5. Email/phone change notifies the prior verified channel.
6. Admin without MFA cannot perform privileged actions if policy requires MFA.

Identity:
7. Applicant submits wrong document type.
8. Upload exceeds size or uses disguised file extension.
9. Duplicate document is detected for review.
10. Expired licence cannot qualify for active dispatch.
11. Driver adds an unapproved vehicle.
12. Vehicle is substituted after passenger confirmation.
13. Admin attempts to approve own or unauthorized record.

Marketplace:
14. Bot creates repeated bookings.
15. Passenger retries booking after network timeout.
16. Driver submits invalid or extreme fare.
17. Coordinated cancellation pattern is reviewed fairly.
18. Referral loop does not issue duplicate reward.

Payments:
19. Forged client-side success state is rejected.
20. Duplicate webhook is idempotently ignored.
21. Invalid webhook signature is rejected.
22. Refund amount cannot exceed refundable amount.
23. Support agent cannot approve own exceptional refund.

Insider/privacy:
24. Ordinary support agent cannot view identity documents.
25. Driver cannot view another driver's documents.
26. Unrelated passenger cannot view a trip's payment attempt or location.
27. Bulk export is restricted and audited.
28. Former staff access is revoked.

Appeals:
29. Legitimate user incorrectly flagged can recover account.
30. Restriction expires or is overturned and access is restored correctly.

## 17. Rollout phases

### Phase 0 — Recoverability and baseline
- Recover migration provenance.
- Complete full database and Storage backup.
- Prove isolated restore.
- Inventory Auth settings, redirect URLs, email templates and provider configuration.
- Review security advisories and privileged function ACLs.

### Phase 1 — Authentication hardening
- Enable compromised-password protection after testing.
- Server-side password policy.
- Rate limits and abuse protections.
- Admin MFA and session revocation.
- Secure recovery and contact-change notifications.

### Phase 2 — Driver identity and vehicle assurance
- Improve document validation and reviewer workflow.
- Individual vehicle approval.
- Expiry tracking.
- Booking-bound vehicle snapshot.
- Human review and appeal.

### Phase 3 — Fraud operations
- Security event log and case review.
- Support anti-phishing policy.
- Proportionate risk rules and false-positive appeals.
- Admin audit and separation of duties.

### Phase 4 — Payments and incentives
- Provider-backed payment lifecycle and ledger.
- Webhook verification and reconciliation.
- Refund controls.
- Reward ledger and referral abuse prevention.

### Phase 5 — Pilot and continuous review
- Closed pilot with test cohort.
- Monitor false positives, recovery failures and fraud losses.
- Review fairness across cities and devices.
- Expand only after evidence and sign-off.

## 18. Metrics

Measure:
- Account takeover reports and confirmed cases.
- Recovery success and time.
- MFA adoption among privileged roles.
- Login abuse rate and false-positive lockouts.
- Driver verification turnaround and appeal reversal rate.
- Document rejection reasons and resubmission success.
- Vehicle mismatch incidents.
- Fraud loss per completed trip, where measurable.
- Duplicate payment/refund rate.
- Webhook signature/replay rejection.
- Referral abuse prevented and false-positive rate.
- Unauthorized sensitive-data access.
- Admin privilege review completion.
- Security incident containment and user notification time.

Do not celebrate high rejection counts. A system that blocks genuine users is not secure in a useful way.

## 19. Launch blockers

Public launch must remain blocked if any of these are unresolved:
- Compromised-password protection and privileged account MFA are not addressed.
- No proven backup and restore.
- Driver identity/vehicle approval cannot be tied to the exact booking.
- Sensitive document storage or RLS is not tested.
- Critical SECURITY DEFINER authorization paths are not reviewed.
- Account recovery can be taken over through an unverified channel.
- There is no process for suspected account compromise.
- Payment is represented as secure without verified provider/webhook/ledger evidence.
- Admin actions cannot be attributed and reviewed.
- False-positive restrictions have no meaningful appeal.
- Fraud support impersonation is not addressed.

## 20. Decisions required

1. Which contact methods will be verified for passengers and drivers in the first pilot?
2. Will admin MFA be mandatory before any privileged dashboard is used? Recommended: yes.
3. Which identity checks are legally required for each driver/service category?
4. Which trusted verification providers, if any, are affordable and available in Nigeria?
5. What identity/document retention schedule is lawful and necessary?
6. What account recovery path works for users who lose access to both email and phone?
7. Which actions require dual approval?
8. Which payment provider and webhook model will be used before accepting live money?
9. Who owns security incident response and user communication?
10. What appeal process handles a genuine user incorrectly flagged by fraud controls?

## 21. Explicit non-implementation statement

This document is a read-only audit and proposed programme:
- No MFA setting or password policy was changed.
- No user or driver was verified, rejected, restricted or suspended.
- No identity document was opened or modified.
- No session was revoked.
- No payment, refund or booking was initiated.
- No fraud score or risk flag was created.
- No code, database schema, RLS policy, RPC, storage object, provider or deployment was changed.

**Final standard:** TIMOVO should make fraud expensive and genuine participation easy. We will use strong server-side controls, careful human verification, privacy protection, clear recovery and fair appeals—not fear, arbitrary bans or unnecessary collection of personal information.
