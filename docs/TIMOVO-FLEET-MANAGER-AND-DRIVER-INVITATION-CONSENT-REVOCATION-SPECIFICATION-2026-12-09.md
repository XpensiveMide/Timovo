# TIMOVO Fleet Manager and Driver Invitation, Consent and Revocation Specification

**Date:** 2026-12-09  
**Branch:** `feature/timovo-live-trip-map`  
**Status:** Review-only workflow contract; no application or database changes  
**Compatibility:** Preserve existing customer, driver, vehicle and booking workflows.

## 1. Purpose

Define a secure invitation and consent lifecycle for:
- adding a fleet manager to an owner/provider account;
- delegating narrowly scoped fleet operations;
- requesting a verified driver to operate a specific vehicle;
- accepting, declining, expiring or revoking access;
- handling active trips safely when access is revoked.

An invitation is not access. A driver invitation is not driver verification. A manager role is not admin authority. A vehicle-access grant is not proof that the vehicle or driver is dispatch-eligible.

## 2. Identity and authority

All participants must authenticate with their own TIMOVO account. The server derives the caller from the authenticated session; client-supplied user IDs, email addresses, phone numbers, role labels or URL parameters are not authorization.

Authority boundaries:
- **Owner:** controls the fleet account and can invite/revoke managers and request driver access within their assets.
- **Fleet manager:** can perform only the explicitly delegated actions and asset scopes.
- **Driver:** can view and respond to requests addressed to their own account.
- **Reviewer/admin:** separate TIMOVO-controlled role; owner and manager cannot approve vehicle or driver verification.
- **Passenger:** no access to fleet membership or invitation administration.

No user may grant themselves a role, accept an invitation on behalf of another account, or elevate their own permissions.

## 3. Manager invitation lifecycle

State machine:

`draft → pending → accepted`

Terminal/alternate states: `declined`, `expired`, `revoked`, `cancelled`.

Sequence:
1. An active owner selects “Invite fleet manager”.
2. Owner enters the invitee's registered contact identifier and chooses a fleet account, asset scope, permissions and expiry.
3. Server resolves the invitee to a TIMOVO account without disclosing whether an arbitrary phone/email is registered to an outsider. Where no account exists, invitee is directed to register and then claim the invitation through an authenticated flow.
4. Server generates a cryptographically random, single-use invitation secret. Store only a secure hash; never store or log the raw secret.
5. Bind invitation to inviter, invitee account (once resolved), fleet account, permission set, asset scope, creation time and expiry.
6. Send notification through an approved channel. Notification failure does not create active membership.
7. Invitee signs in to their own account and sees the inviter, fleet name, scope and exact permissions. They must explicitly accept or decline.
8. On acceptance, server rechecks inviter's current authority, account status, invitation expiry, target identity, scope and permission policy. It atomically consumes the token and creates membership/delegation.
9. Repeated acceptance is idempotent and cannot create duplicate active grants.
10. Owner can cancel a pending invitation. Expired, cancelled or revoked tokens cannot be reused.

Avoid revealing personal data of the invitee to the owner beyond what is necessary to confirm the intended recipient.

## 4. Permission model

Do not use one broad “fleet manager” boolean. Use explicit capabilities, for example:

- `fleet.read_summary`
- `fleet.read_vehicle_details`
- `fleet.submit_vehicle_revision`
- `fleet.upload_vehicle_evidence`
- `fleet.read_vehicle_evidence`
- `fleet.invite_driver`
- `fleet.review_driver_access_request`
- `fleet.revoke_driver_access`
- `fleet.read_compliance_expiry`

Prohibited capabilities for a fleet manager by default:
- approve/suspend a vehicle or decide official verification;
- approve/suspend a TIMOVO driver;
- change reviewer or audit records;
- change fleet legal ownership or controlling owner;
- change payout destination or withdraw funds;
- read passenger phone, live location, private messages or unrelated trip data;
- grant themselves additional capabilities;
- transfer an invitation to another person.

Each capability must be paired with an asset/account scope and optional expiry. Server checks the requested operation against both capability and scope on every request. UI hiding is not authorization.

## 5. Driver-to-vehicle invitation lifecycle

State machine:

`draft → pending_driver_response → accepted`

Other outcomes: `declined`, `expired`, `revoked`, `cancelled`, `blocked_by_review`.

Sequence:
1. Owner or authorized manager chooses one specific canonical vehicle asset and one or more requested service types.
2. Server confirms that the asset belongs to the active fleet account and inviter has permission for that asset.
3. Server verifies the target driver account exists and is eligible to receive a request. Do not reveal sensitive verification reasons to the owner.
4. The invitation states vehicle make/model/type, approved exterior photo if available, masked plate where appropriate, requested service scope, operating area, expected dates, commercial terms link and responsibilities.
5. Driver reviews vehicle and terms, then explicitly accepts or declines from their own authenticated account.
6. Acceptance records the driver, exact asset, service scope, agreement version, consent timestamp, inviter and expiry.
7. Before activating access, server rechecks driver verification, licence/compliance status, vehicle approval, service eligibility, fleet status, geographic coverage and access dates.
8. If any prerequisite is pending or fails, request remains blocked/pending; do not label it active.
9. A driver can withdraw consent. Withdrawal prevents future assignments and triggers safe handling for active trips.
10. Access does not automatically set the driver online or available.

A driver must be able to see and correct vehicle identity concerns before accepting. If material vehicle identity changes after acceptance, suspend the authorization until the driver reconfirms the revised identity where policy requires.

## 6. Commercial terms and consent evidence

If the owner and driver have a rental, commission, shift or other commercial agreement, show its version and summary before consent. TIMOVO should not invent or silently impose a rate.

Store:
- agreement document/version reference;
- key terms summary shown;
- actor who accepted;
- timestamp;
- vehicle and service scope;
- effective date and expiry;
- withdrawal/revocation reason.

Do not store biometric data or unnecessary sensitive personal data as proof of consent. Consent evidence must be tamper-evident and append-only.

## 7. Revocation and expiry

Revocation sources:
- owner revokes manager membership;
- owner/authorized manager revokes driver access;
- manager delegation expires or is revoked;
- driver withdraws consent;
- driver verification or licence expires/suspends;
- vehicle or required service eligibility expires/suspends;
- fleet account is suspended or closed;
- security or safety review blocks access.

On revocation:
1. Mark the access record revoked with actor, timestamp and reason.
2. Append an immutable event in the same transaction.
3. Deny new invitations, offers, assignments and protected reads immediately.
4. Remove or invalidate relevant realtime subscriptions and clear cached UI.
5. Deny new signed URLs; allow already issued URLs only for their very short expiry unless incident response revokes object access.
6. Notify affected parties without disclosing confidential reviewer or safety information.
7. Preserve trip, payment, review and safety evidence under retention policy.
8. If a trip is active, do not abruptly terminate the passenger's trip. Block new assignments, retain the assigned driver/vehicle for safe completion or invoke a controlled support reassignment protocol. Record the action and notify support.

Expiry is enforced by server-side timestamp checks on every protected action, not only by a scheduled cleanup job.

## 8. Database model additions required

The current fleet draft's `fleet_account_members` table is insufficient for secure invitations and fine-grained delegation. Revise the model to include:

- invitation records with inviter, intended invitee, secure token hash, status, expiry, consumed timestamp and idempotency key;
- membership records with explicit role and active/revoked lifecycle;
- permission grants tied to account and optional asset scope;
- invitation permission snapshot so changes to policy cannot silently broaden an outstanding invite;
- driver access requests with exact vehicle, service scope, inviter, target driver and response state;
- consent records with terms version, consent actor, timestamp and withdrawal;
- immutable manager and driver-access event history;
- unique constraints preventing duplicate active grants and invitation replay;
- indexes for pending invitations, target user, fleet scope and expiry.

Use restrictive foreign keys for records needed for audit. Define retention and offboarding before any deletion policy. No automatic grants for existing legacy vehicles or drivers.

## 9. API/RPC contracts

Names below are proposed logical operations, not deployed functions.

| Operation | Actor | Server requirements |
|---|---|---|
| owner_create_manager_invitation | Active owner | Validate scope/capabilities, rate limit, store token hash |
| invitee_get_my_invitations | Authenticated invitee | Return only invitations addressed to caller |
| invitee_respond_manager_invitation | Invitee | Verify identity, token, expiry, inviter authority, single use |
| owner_cancel_manager_invitation | Owner | Own fleet scope, pending state |
| owner_revoke_manager_membership | Owner | Scope, active membership, active-trip/document safeguards |
| manager_get_my_scoped_permissions | Manager | Active delegation and unexpired scope |
| owner_request_driver_vehicle_access | Owner/scoped manager | Exact asset, services, verified target driver |
| driver_get_my_vehicle_access_requests | Driver | Own requests only |
| driver_respond_vehicle_access | Target driver | Explicit consent, current request, exact terms/version |
| owner_revoke_driver_vehicle_access | Owner/scoped manager | Scope, status, safe active-trip handling |
| driver_withdraw_vehicle_access | Driver | Own active grant, safe active-trip handling |

Every write must be transactional and idempotent where retries are possible. All operations derive identity from auth context, validate state transitions and write audit events atomically.

## 10. Notifications and communication

Use in-app notifications first where available; SMS/email/WhatsApp integrations require approved providers, consent and budget.

Notification content should:
- identify TIMOVO and the action requested;
- avoid including raw invitation tokens in logs or analytics;
- link to authenticated TIMOVO sign-in/acceptance;
- not expose vehicle documents, private contact data or sensitive verification reasons;
- provide a way to report an unexpected invitation.

Do not make notification delivery a dependency that can roll back a committed access decision. Use an outbox/retry design or equivalent; show delivery state separately from invitation state.

## 11. Abuse prevention

- Rate-limit invitation creation per owner, account, target and time window.
- Prevent invitation enumeration through generic responses.
- Add resend cooldown and maximum pending invites.
- Revoke compromised tokens and rotate secrets.
- Alert owners to new manager grants, permission changes and driver access changes.
- Require step-up authentication for sensitive ownership/financial changes if supported.
- Detect unusual invite volume and repeated declines/revocations.
- Provide a report/appeal route for unsolicited or coercive invitations.
- Never permit managers to invite other managers unless the owner explicitly grants that capability.

## 12. Required acceptance tests

1. Unauthenticated user cannot create, view or accept invitations.
2. Owner cannot invite a manager into another owner's account.
3. Invitee cannot accept an invitation addressed to another account.
4. Expired, cancelled, revoked or consumed token cannot be replayed.
5. Repeated acceptance is idempotent.
6. Manager cannot access an asset outside the grant scope.
7. Manager cannot exercise a capability not granted.
8. Manager cannot approve vehicles, drivers or their own permissions.
9. Owner cannot impersonate the driver to accept a vehicle request.
10. Driver cannot accept a request for another driver.
11. Driver sees exact vehicle/service/terms before consent.
12. Revoked access blocks new offers and assignments immediately.
13. Expired membership is denied even if cleanup jobs are delayed.
14. Revocation during an active trip follows safe completion/reassignment rules.
15. Account switch and sign-out clear cached fleet data and subscriptions.
16. Cross-account realtime and signed-URL access are denied.
17. Invitation enumeration and rate-limit tests pass.
18. Notification delivery failure does not roll back membership or audit state.
19. Existing customer, driver, admin, booking and payment workflows remain intact.
20. Audit events survive user offboarding and cannot be edited by client roles.

## 13. Rollout sequence

1. Complete full database/Auth/Storage backup and prove restore.
2. Use an explicitly approved disposable restored environment.
3. Finalize permission matrix and commercial agreement wording.
4. Add invitation, permission-grant, consent and audit schema.
5. Implement server-side invitation issue/claim/accept/revoke operations.
6. Implement notification outbox and retry.
7. Implement driver-to-vehicle consent and eligibility rechecks.
8. Integrate dispatch and active-trip revocation handling.
9. Build owner/manager/driver UI states.
10. Run all authorization, replay, concurrency, notification and regression tests.
11. Preview only after isolated tests pass; production remains separately gated.

## 14. Current status and explicit non-actions

**NO-GO for live invitations, manager access, driver-vehicle grants or production UI.**

The prior backup inventory found the Dropbox recovery folders empty; full database/Auth/Storage backup and successful restore have not been demonstrated. No approved isolated restored project exists. No schema, invitation API, notification provider or storage policy has been implemented.

This document is design-only. No SQL was executed, no database or Storage changes were made, no invitation was sent, no user permission was changed, no frontend code or deployment was changed. Existing customer, driver and booking records remain untouched.
