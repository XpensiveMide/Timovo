# TIMOVO shared AI vision, role-scoped assistants and governance

## One TIMOVO intelligence, three full workspace assistants

TIMOVO should use one shared AI foundation with a common, maintained knowledge base containing the complete TIMOVO vision, product roadmap, services, operating rules, safety policies, service-city coverage, support guidance and feature documentation. All three assistants must understand the whole platform; they must not be reduced to three unrelated or artificially narrow chatbots.

Each workspace gets its own assistant experience and its own permission boundary:

### Passenger AI
- Help the passenger with everything legitimately available in the passenger journey: understand services, choose ride or delivery options, plan a journey, create and edit booking details, explain fare/driver offers, understand trip status, use pickup PINs, share a trip, contact support, report an issue, understand receipts/refunds and manage passenger profile/settings.
- Where connected, it may read or change only that passenger's own records and perform passenger-authorised actions.
- Explain driver-facing and admin-facing TIMOVO features at a general level, but never reveal another person's private records, driver documents, admin tools, internal risk signals or Control Tower data.

### Driver AI
- Help the driver with everything legitimately available in the driver journey: application and verification steps, profile and vehicle details, documents, availability, service areas, driver-set route fares, trip acceptance and fulfilment, navigation and pickup guidance, trip status, earnings and payout information when integrated, cancellations, safety, support, reports and account settings.
- Where connected, it may read or change only that driver's own records and perform driver-authorised actions.
- Explain passenger-facing and admin-facing TIMOVO features at a general level, but never reveal passenger private records, other drivers' private records, confidential verification material or admin controls.

### Admin AI / Control Tower intelligence
- Help authorised administrators operate TIMOVO across the platform: review accounts, driver applications, vehicle and identity documents, service areas, trips, complaints, reports, safety incidents, platform settings, fraud alerts, support queues and operational performance.
- When authorised tools are implemented, retrieve the relevant record, compare submitted details against the account/application and available trusted verification sources, inspect document quality and consistency, identify suspicious alterations or mismatches, explain the evidence, assign a risk/confidence level and recommend the next review step.
- Assist with document review, but do not claim that an AI visual inspection proves a document is genuine. Use trusted issuer/verification integrations where available. Treat OCR, image manipulation indicators, metadata and cross-record mismatches as signals, not conclusive proof. Low-confidence or high-impact cases go to a human reviewer.
- Admin AI may perform permitted operational actions through narrowly scoped, server-authorised and audited tools. It must not gain unrestricted database or secret access merely because it is an AI assistant.
- Require explicit administrator confirmation for high-impact or irreversible actions such as account suspension/ban, driver approval or rejection, refunds, payout changes, deletion, role changes, or material policy changes. Routine low-risk read-only checks and summaries may be automated under the administrator's configured policy.
- Every action must record the authenticated admin, requested action, target, reason, timestamp, tool result and before/after state where applicable. Never expose service-role keys, payment secrets, credentials or private documents to the model unnecessarily.

## Continuous 24/7 safety and fraud monitoring

The goal is continuous platform monitoring, not a chat window that must be left open. Implement this as a separate background monitoring service that processes relevant events and scheduled checks around the clock:
- New driver applications and document submissions.
- Account/profile/vehicle changes and unusual verification patterns.
- Booking, trip, cancellation, pickup and delivery anomalies.
- Reports, complaints, suspicious repeated activity and payment/webhook exceptions.
- Operational health, service availability and unusual access patterns.

The monitoring service should create prioritised alerts and evidence summaries for the Admin Control Tower, retain an auditable trail, deduplicate repeated alerts, apply rate limits and escalation policies, and notify the authorised on-call administrator for urgent cases. It must not autonomously punish, permanently ban, reject identity documents or move money solely on an AI suspicion. Human review and explicit approval remain required for consequential decisions.

The monitoring process needs reliable scheduled/event triggers, retries, dead-letter handling, health checks, alert delivery and cost controls. It must continue independently of whether an administrator has the dashboard open. Do not describe this 24/7 capability as live until the background infrastructure, alerting, audit trail and failure recovery have been deployed and tested.

## Strict role and data boundaries

- Passenger accounts have passenger access only.
- Approved driver accounts have driver access only.
- Administrator accounts are separate and require the existing administrator allow-list and AAL2/MFA gate.
- Passenger AI cannot access driver or admin private data or tools.
- Driver AI cannot access passenger or admin private data or tools.
- Admin AI can access platform records only through explicitly authorised admin tools and audited scopes.
- The UI separation is not the security boundary. The server must independently verify the signed-in user's role and permissions on every request and every tool action.
- Shared platform knowledge is not shared private data. Redact or omit private information that the current workspace is not authorised to see.

## One AI model/service, distinct assistant contexts

The three assistants can share the same underlying model, platform knowledge and safe common capabilities. Each request must carry a server-validated role, a role-specific system policy, and only the minimum data required for that task. The model must never choose its own permissions based on user prompts. Tool permissions are enforced by server-side authorization, not by instructions in the prompt.

## Public website

The public site contains a concise brand introduction and two primary actions: **Book a ride** and **Apply to become a driver**. A discreet Sign in link remains for returning users. There is no public AI assistant, AI chat, AI prompt or AI widget.

## Additional-role requests

- A passenger can apply to become a driver. Pending applications do not grant driver workspace access; after admin approval, the account becomes driver-only.
- A driver who wants passenger access submits a separate request from the authenticated account. A pending request grants no passenger access.
- The MFA-protected Control Tower lists requests with the driver's application status and stated reason. An administrator must explicitly approve or reject with a recorded decision note.
- Approval creates a separate passenger workspace grant. It does not delete, suspend or downgrade the driver's record, approve the driver, or make the driver dispatch-ready.
- The existing workspace switcher appears only when the server confirms both role grants. The selected workspace is a preference only; every refresh, AI request, booking insert and passenger RPC rechecks server-side access.
- A driver cannot leave the driver workspace while an active trip exists. Driver presence must be safely cleared before switching away. Passenger and driver private panels are cleared and reloaded for the selected workspace.
- Passenger booking insertion and passenger-only booking actions accept an existing driver only when an explicit passenger workspace grant exists. The underlying driver record and driver-only controls remain separately authorised.
- The staged migration adds request, grant and audit tables with no direct client table grants, authenticated request/status RPCs, MFA-checked administrator queue/decision RPCs, and a server-side passenger-workspace helper. It also updates the passenger booking-insert policy and seven passenger RPC guards without changing their booking ownership checks.

## Release and data safety

This document describes the target product capability, not a claim that all integrations are already live. Implement in stages, preserve existing accounts and records, test against isolated data first, and do not enable autonomous high-impact decisions. No production migration, deployment or account-role change is authorised by this specification alone.


## Shared AI knowledge foundation
The shared assistant prompt establishes common TIMOVO product knowledge across passenger, driver and admin modes: mission, service catalogue, roadmap principles, driver-set fares, passenger acceptance, vehicle transparency, safety, and honest service-availability claims. Each mode then receives a workspace-specific responsibility and privacy boundary. Admin mode can draft Growth AI campaign material and partnership outreach, but must distinguish drafts from sent/published actions. It must not claim document authenticity from visual appearance alone or perform high-impact actions without authorised tools, explicit confirmation and audit logging. Prompt guidance is not a substitute for server-side tool permissions.


## Implementation status — feature branch draft
The driver-to-passenger additional-workspace request, MFA-protected admin review, audited grant, server-confirmed switcher, passenger AI access check, passenger booking/offer/payment/refund privacy guards, and regression assertions are implemented in the feature branch. The database migration `20261218050000_add_approved_passenger_workspace_access.sql` is staged only. It has not been applied to production or replayed on an isolated Supabase database. The feature is not live until migration replay, security review, backup/restore validation, and a verified release are complete. Existing production accounts and roles have not been changed.


### Workspace permission audit viewer
- The protected Control Tower includes a read-only, newest-first history for additional workspace requests and decisions. It shows the target account, acting administrator, event, status transition, timestamp, request reference and recorded note; it does not expose email addresses, phone numbers or document contents.
- The history is returned by `admin_list_workspace_role_audit`, which requires administrator MFA and membership on every call, and is capped at 200 rows (the UI requests 100). Direct client access to the audit table remains revoked.
- Audit history is cleared from the page when administrator access is revoked or MFA is no longer current. This is an in-app review tool, not an immutable external compliance archive; production retention, backup and tamper-evidence still require separate operational controls.
- The audit viewer and RPC are staged in PR #33 and are not live until the database migration is tested and released.


### Profile system-field protection
- Production inspection confirmed the existing `protect_profile_role` and `protect_profile_system_fields` triggers reject client attempts to change the account role or account creation metadata. The profile UPDATE RLS policy also restricts writes to the signed-in user's own row; the `updated_at` trigger assigns timestamps server-side.
- Defense in depth is staged in PR #33: revoke client UPDATE privileges for `profiles.id`, `profiles.role`, `profiles.created_at` and `profiles.updated_at`. The profile editor now submits only editable fields (name, phone and avatar); database triggers maintain timestamps. The existing profile save/refresh workflow is retained.
- This permission tightening is not yet applied to production. The migration remains part of the release-gated PR and must be tested before rollout.


### Account-wide session revocation
- Account settings now include an explicit **Sign out all devices** action. It requires a confirmation, calls Supabase Auth `signOut({ scope: "global" })`, clears the current browser's account-scoped workspace and admin panels, and requires the user to sign in again on devices they continue using.
- This action is user-initiated; it is not automatic on ordinary password changes and is not presented as a device/session inventory. Supabase's Auth session-lifetime and inactivity controls still need to be reviewed in project settings.
- The control is staged in PR #33 and disabled in development preview; it has not been deployed to production.


### Password recovery session invalidation
- TIMOVO already requires an active Supabase password-recovery session before accepting a new password and enforces a 12-character mixed-character password rule.
- After a successful password change through the recovery flow, the client now calls Supabase Auth `signOut({ scope: "global" })` to revoke all sessions, including the recovery browser. The user must sign in again with the new password.
- If the password update succeeds but global revocation returns an error, the interface explicitly reports that revocation could not be confirmed and directs the user to the existing account-wide session control. It does not claim every session was revoked.
- Regression validation checks the password-update/revocation order and production reset redirect. This remains staged in PR #33; it has not been deployed.


### Administrator MFA challenge reliability
- Hardened the existing administrator TOTP challenge flow: the verify action is disabled before asynchronous factor lookup, duplicate submissions are prevented, and factor lookup, challenge creation, and code verification failures are caught without unlocking administrator tools.
- Stale operations are ignored after an account/MFA state change, and the control is re-enabled only while the same MFA operation remains current. Failed checks keep the Control Tower locked and show a safe retry message.
- Added regression assertions for the guarded async flow. This is still feature-branch code; administrator MFA was not changed for any live account.


### Administrator authentication activity feed
- Read-only admin feed for Supabase Auth audit events from the last 30 days, exposed through `admin_list_auth_security_events(p_limit)`.
- The RPC calls the existing `assert_admin_mfa()` guard and independently checks the admin allow-list. It returns only a friendly event type, timestamp and review/informational classification, with a hard maximum of 100 rows.
- The RPC deliberately excludes IP addresses, actor IDs/names, email addresses, tokens and raw audit payloads. It is not a full security information and event management (SIEM) system and does not claim to detect every attack or application-level event.
- The Control Tower loads the feed only after admin MFA is verified, clears rendered events when admin access is locked, and provides a manual refresh. No automated alerting, blocking or account action is performed.
- Migration `20261218070000_add_admin_auth_security_event_feed.sql` is staged only. It has not been applied to production or replayed on an isolated database. Database migration validation and restore/backup gate remain mandatory before release.


### Application security event monitoring
- Staged migration `20261218080000_add_application_security_event_monitoring.sql` adds a private event table with no application-role update/delete access and database triggers for booking cancellations, driver-offer creation, refund requests and vehicle verification decisions.
- The triggers store only event category, actor UUID (private, for future controlled investigation), actor role, target UUID and timestamp/severity. They do not copy trip addresses, passenger reasons, admin notes, plate numbers, contact details, IP addresses or raw application payloads.
- Repeated activity thresholds are conservative review signals only: four cancellations by one actor within 15 minutes, ten driver offers within five minutes, or three refund requests within 24 hours. These are not proof of abuse and do not block, suspend, reject, or otherwise restrict any account.
- The MFA-protected `admin_list_application_security_events(p_limit)` RPC returns only event time, event type, actor role and severity. It never returns actor or target IDs. The Control Tower panel is read-only, manually refreshable, and cleared on admin lockout.
- This is selected-event monitoring, not complete fraud detection or 24/7 alerting. No automatic enforcement, notifications or external SIEM integration is included.
- Migration is staged only, not applied to production or replayed on an isolated database. Validate trigger compatibility, schema permissions, backup/restore and thresholds in an isolated environment before release.


### Driver and vehicle document decision history
- Staged migration `20261218090000_add_driver_document_review_audit.sql` records every driver/vehicle verification document status transition to approved or rejected, including document scope/type, previous and new status, document/driver/vehicle references, administrator reference, timestamp and the administrator's decision note.
- The audit is stored in the private schema with RLS enabled and no direct public/anon/authenticated table privileges. Its trigger independently requires administrator MFA and an allow-listed admin before recording a decision. The admin list RPC also requires MFA and the admin allow-list.
- The Control Tower provides a read-only newest-first history and clears it when administrator access is locked. No file contents, storage paths, document images, IP addresses or contact fields are copied into the audit.
- This history records application decisions; it does not prove that an identity card, licence, registration or insurance document is genuine. Human review and trusted issuer verification remain necessary. AI may flag inconsistencies but must not make final approval/rejection decisions.
- Migration is staged only and has not been applied to production or replayed on an isolated database. Test trigger permissions, admin MFA, rollback/restore and historical coverage before release. Earlier decisions cannot be reconstructed retroactively; the history starts after this migration is installed.


### Document metadata review flags
- The Control Tower now flags missing private file paths, missing required expiry dates (driver licences, vehicle insurance and roadworthiness), expired/expiry-today documents, vehicle/document driver-owner mismatches, and multiple pending versions of the same document type.
- Blocking metadata flags disable the Approve Document control; administrators can still reject or request a corrected upload. Database review RPCs remain the final enforcement layer for expiry, ownership and latest-version checks.
- Multiple pending versions are a comparison warning, not a fraud conclusion. No automated facial matching, OCR authenticity score, issuer verification or AI-based fraud verdict is claimed or implemented by this change.


### Server-side private document object integrity
- Staged migration `20261218090100_enforce_private_document_object_integrity.sql` strengthens the existing MFA-protected driver/vehicle document review RPCs and vehicle readiness checker.
- Before a driver document can be reviewed, the RPC now requires a non-empty object path under that driver's UUID prefix and a live object in the private `driver-documents` bucket. Vehicle documents must be under the exact driver UUID / vehicle UUID prefix and exist in the private `vehicle-documents` bucket.
- Vehicle readiness now checks the latest approved registration, insurance and (when submitted) roadworthiness object still exists in private storage, has the correct driver/vehicle path, and meets existing expiry rules. Missing/deleted files cannot satisfy readiness.
- This prevents approval/readiness based only on a database row or an unrelated file path. It does not authenticate the document issuer, prove the document is genuine, or perform OCR/facial/plate matching. Human review remains mandatory.
- The app's existing upload paths were checked: driver documents use `auth-user-id/random-uuid.ext`; vehicle documents use `auth-user-id/vehicle-id/random-uuid.ext`. The private buckets are configured with a 10 MB limit and accepted PDF/JPEG/PNG/HEIC/HEIF MIME types.
- Migration is staged only and has not been applied to production or replayed in an isolated database. Validate storage metadata behaviour, function privileges, backups and rollback before release.

### Preview-only AI environment gate
- The AI endpoint accepts the production hostname `timovo.pages.dev` as before.
- Exactly one non-production preview hostname ending in `.timovo.pages.dev` is accepted, and only when it exactly matches `TIMOVO_AI_PREVIEW_HOST` in the Preview environment.
- The production hostname does not depend on this preview setting. Do not add `TIMOVO_AI_PREVIEW_HOST` to the Production environment; configure it only for a dedicated Preview deployment when an authorised preview test is planned. Use the exact hostname, without `https://` or a trailing slash.
- Other hostnames remain blocked, and the request Origin must still match the request URL origin. Existing Supabase session validation, passenger/driver workspace checks, admin allow-list and admin AAL2 checks remain mandatory.
- This is a host-level preview gate, not a substitute for role authorization or rate limiting. The current in-memory request limiter is best-effort per worker isolate and is not a global abuse-control system.
- The Preview hostname setting has not been configured in Cloudflare. No preview deployment has been made available for this feature. Test only after confirming the Preview/Production variable scopes in Cloudflare; never change Production as part of preview testing.

