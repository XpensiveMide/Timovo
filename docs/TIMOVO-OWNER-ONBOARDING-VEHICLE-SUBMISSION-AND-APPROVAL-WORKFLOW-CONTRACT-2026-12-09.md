# TIMOVO Owner Onboarding, Vehicle Submission and Approval Workflow Contract

**Date:** 2026-12-09  
**Branch:** `feature/timovo-live-trip-map`  
**Status:** Design contract only — not implemented  
**Compatibility rule:** Upgrade, not destroy. Preserve existing customer, driver, vehicle and booking records.

## 1. Purpose

Define the end-to-end workflow for an individual vehicle owner or fleet business to join TIMOVO, register physical vehicles, submit evidence for review, delegate limited fleet-management access and authorize verified drivers to use specific vehicles.

A registration, upload, invitation or owner grant is never equivalent to TIMOVO approval.

## 2. Actors and authority

- **Applicant:** authenticated user creating an owner/provider application.
- **Owner:** verified controlling person for an active fleet account.
- **Fleet manager:** user invited by an owner and limited to explicitly delegated assets and actions.
- **Driver:** separately verified TIMOVO driver.
- **Reviewer:** authorized TIMOVO staff member who makes owner, vehicle and service-eligibility decisions.
- **System:** server-side workflow enforcing status transitions, authorization, expiry, audit and dispatch eligibility.

Owner membership does not confer admin or reviewer authority. Fleet ownership does not confer driver approval. Driver approval does not confer ownership.

## 3. Owner onboarding state machine

Allowed account states:

`draft → submitted → under_review → active`

Additional outcomes: `changes_requested`, `rejected`, `suspended`, `closed`.

Rules:
1. Applicant must be authenticated; no anonymous owner creation.
2. Create the account and initial owner membership atomically, with the applicant as the proposed owner. The account remains non-operational pending review.
3. Collect account type (individual/business), legal name, display name, registration country, contact channel and required evidence metadata.
4. Business applicants may be asked for registration evidence and authority to represent the business. Individual applicants must provide identity/ownership evidence appropriate to the vehicle and jurisdiction.
5. Do not collect more personal data than the review requires. Never store raw identity documents in public buckets.
6. Reviewer decisions require an authorized reviewer identity, reason code, timestamp and evidence reference.
7. Only an explicit reviewer decision activates the owner account. Rejection or suspension blocks new vehicle submissions and new access grants; existing active trips follow a safe operational handling process.
8. Owner changes to legal identity or controlling ownership trigger re-review rather than silently overwriting approved details.

## 4. Vehicle submission workflow

Vehicle lifecycle:

`draft → pending_review → approved`

Alternative outcomes: `changes_requested`, `rejected`, `suspended`, `expired`, `retired`.

Submission sequence:
1. Owner selects an active fleet account they are authorized to manage.
2. Enter registration country, plate number, vehicle type, make, model, exterior colour, model year, passenger/cargo capacity and service categories requested.
3. Normalize registration details server-side using country-specific rules. Do not rely on client normalization or a single global plate-format assumption.
4. Check for an existing canonical vehicle/plate match. A duplicate is a review signal; do not automatically merge records or disclose another owner's details.
5. Upload required evidence to a private, access-controlled storage location. Validate MIME type, file size, ownership path and document category server-side.
6. Submit creates a reviewable revision. The submitted identity fields become immutable for that revision.
7. Reviewer checks vehicle identity, registration/ownership or lawful-use evidence, roadworthiness and service-specific requirements.
8. Reviewer approves the vehicle and each requested service category separately, or requests changes/rejects with reason.
9. A change to plate, vehicle type, make/model, colour or other material identity field creates a new revision and suspends dispatch eligibility until re-review. Do not allow a driver to edit approved identity fields directly.
10. Expired documents or inspections automatically make the affected eligibility status non-current; the vehicle must not remain dispatch-eligible merely because its top-level status says approved.

The existing legacy `vehicles` rows must not be auto-converted into approved fleet assets. Mapping requires a verified owner, duplicate review and explicit migration record.

## 5. Evidence and document controls

The fleet foundation schema draft does not yet include a dedicated vehicle-document metadata table or document-review history. Add these to the next schema revision before implementing uploads.

Required design:
- private bucket for vehicle evidence, separate from driver identity documents and public profile photos;
- metadata row with asset ID, revision, document type, storage object key, uploader, upload time, expiry date, review status and reviewer decision;
- object access through server-authorized short-lived signed URLs;
- no public listing of document paths or raw evidence;
- replacement creates a new evidence record; it does not erase prior review history;
- deletion/retention rules must preserve evidence needed for disputes, safety, legal obligations and audit, subject to approved retention policy;
- validate file type and size at storage and server layers; client-side checks alone are insufficient.

Vehicle exterior photos may be displayed to a passenger only after approval and privacy review. Identity documents, registration documents and owner contact information must never be exposed to passengers.

## 6. Fleet manager delegation

An owner may invite a manager only after the owner account is active.

Invitation states: `pending`, `accepted`, `expired`, `revoked`.

Every delegation must define:
- invited authenticated user;
- fleet account and optional asset scope;
- allowed actions (view assets, submit vehicle updates, manage driver access, view compliance expiry);
- prohibited actions (approve vehicles, approve drivers, alter review history, view passenger private data, change payout destination unless separately authorized);
- start and expiry timestamps;
- granting owner and audit reason.

The invitee must authenticate and explicitly accept. The server rechecks owner authority, invitation expiry and scope on acceptance and on every later request. Revocation takes effect immediately for reads, writes, realtime subscriptions and signed URLs. Do not trust a role label stored in editable profile metadata.

The current draft's `fleet_account_members` table has only owner/fleet_manager roles and no explicit permission scope or invitation token lifecycle. Extend the design before implementation; do not pretend the draft alone implements secure invitations.

## 7. Driver-to-vehicle access

Access lifecycle: `pending → active`, with `revoked` or `expired` outcomes.

1. Driver must already have a valid TIMOVO driver identity and required driver verification.
2. Owner or authorized manager requests access to a specific approved vehicle and service scope.
3. Driver receives a request and explicitly accepts the terms and vehicle assignment.
4. Server validates active owner account, current vehicle approval, requested service eligibility, driver approval, geographic/service area, access dates and any applicable licence/insurance/inspection requirements.
5. A successful grant creates an auditable access record. It does not make the driver online or automatically available.
6. Revocation prevents new offers and dispatches. If the driver is on an active trip, follow the defined safe trip-completion/transfer process; never silently strand a passenger.
7. A physical vehicle may have multiple authorized drivers over time, but conflicting active trip assignments must be prevented transactionally.
8. Driver access must not expose unrelated fleet assets or other drivers' private details.

## 8. Authoritative dispatch eligibility

A vehicle may be offered for a booking only when all conditions are true at the moment the offer is created and rechecked when the offer is accepted:

- driver account is active and approved;
- driver is online and eligible for the booking's service area;
- canonical vehicle is approved and not suspended, expired or retired;
- required service-specific vehicle eligibility is approved and current;
- driver has active, in-date authorization for that exact vehicle;
- required documents/inspection/insurance are current;
- vehicle identity revision has not changed since approval;
- no conflicting active vehicle assignment exists;
- booking service and vehicle capacity/type are compatible.

The checks belong in trusted database transactions/RPCs, not only in the web interface. Lock rows in a consistent order to avoid concurrent assignment races. Existing driver availability, offer validation, offer acceptance and trip-start transitions must be updated together in a tested migration before this workflow is enabled.

## 9. Audit and status integrity

Every owner decision, vehicle submission, revision, reviewer decision, manager invitation/acceptance/revocation and driver access transition must produce append-only audit evidence.

- Client users cannot insert, update or delete reviewer events.
- Review events capture actor, action, reason, timestamp, subject and revision.
- Status changes and audit events occur in the same transaction.
- Audit rows must not cascade-delete when a user, driver or vehicle is deactivated.
- Admin corrections are new events, not edits to old events.
- Log sensitive access without storing secrets, document contents or unnecessary personal data.

## 10. Proposed API operations

Names below are logical contracts, not existing deployed RPCs:

| Operation | Authorized actor | Required result |
|---|---|---|
| create_owner_application | Authenticated applicant | Pending account and proposed owner membership |
| submit_owner_application | Proposed owner | Immutable submitted application |
| owner_get_my_accounts | Authenticated member | Only active memberships and scoped status |
| owner_update_draft_vehicle | Owner / scoped manager | Draft revision only |
| owner_submit_vehicle | Owner / scoped manager | Pending review revision |
| reviewer_decide_owner | Authorized reviewer | Atomic status + audit event |
| reviewer_decide_vehicle | Authorized reviewer | Atomic asset/service decision + audit |
| owner_invite_manager | Owner | Scoped, expiring invitation |
| manager_accept_invitation | Invited authenticated user | Active scoped membership |
| owner_revoke_manager | Owner | Immediate revocation + audit |
| owner_request_driver_access | Owner / scoped manager | Pending vehicle-specific request |
| driver_respond_vehicle_access | Authenticated driver | Accept/decline own request |
| owner_revoke_driver_access | Owner / scoped manager | Revocation + safe active-trip handling |

Every operation must derive the caller from the authenticated session, enforce row-level ownership and scope, validate state transitions and return only minimum necessary data. No client-supplied user ID, account ID or vehicle ID is authority by itself.

## 11. Required database additions before implementation

Revise the eight-table draft to include:
1. vehicle document metadata and review records;
2. immutable vehicle revision snapshots or equivalent versioned identity history;
3. scoped fleet-manager invitation/delegation model;
4. explicit manager permission scope and expiry;
5. driver access request/response/consent history;
6. service-specific eligibility evidence and expiry rules;
7. reviewer authorization source and audit policy;
8. uniqueness/concurrency strategy for active access and active trip assignment;
9. indexes for account membership, asset review queue, document expiry, access expiry and dispatch eligibility;
10. RLS policies, column-level privileges, storage policies and narrowly scoped RPCs.

Before testing, reconcile these additions with the current schema, migration history, default ACLs and existing frontend callers. No direct write access to approval or audit fields.

## 12. Acceptance gates

- Customer cannot create or read an owner account without membership.
- Applicant cannot activate their own account.
- Owner A cannot access Owner B's assets or documents by changing IDs.
- Manager cannot exceed delegated asset/action scope.
- Expired/revoked invitation cannot be accepted.
- Manager cannot approve owner, vehicle or driver verification.
- Driver cannot self-grant vehicle access.
- Unapproved, suspended, expired or wrong-service vehicle cannot receive an offer.
- Revoked access blocks new offers immediately.
- Concurrent requests cannot assign one physical vehicle to conflicting active trips.
- Vehicle identity edits invalidate approval until a new revision is reviewed.
- Expired evidence blocks the relevant service eligibility.
- Passenger cannot access private fleet documents, owner contact details or fleet financial data.
- Audit history survives account/driver/asset offboarding.
- Existing customer, driver, admin, booking, payment and safety workflows pass regression tests.

## 13. Release decision and current limitations

**NO-GO for database execution, upload activation, owner UI exposure or production release.**

The Dropbox recovery folders were previously verified empty; a full database/Auth/Storage backup and successful restore have not been demonstrated. No approved isolated restored project exists. The Supabase development branch has an hourly cost and has not been created. The user has no computer available for a local CLI migration workflow.

This contract therefore remains documentation only. Do not paste SQL into the production SQL editor, create a paid branch, weaken current authorization, or deploy an unfinished owner dashboard.

## 14. Explicit non-actions

No SQL was executed. No migration was added to `supabase/migrations/`. No database table, RLS policy, grant, function, trigger, storage bucket, frontend code, secret, payment path or deployment was changed. Existing customer, driver and booking data remain untouched by this design work.
