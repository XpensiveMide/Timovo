# TIMOVO Owner and Fleet Manager Dashboard Specification

**Date:** 2026-12-09  
**Branch:** `feature/timovo-live-trip-map`  
**Status:** UX and implementation specification only; not implemented.

## Objective

Provide private vehicle owners, rental providers and fleet businesses with a secure mobile-first workspace to manage vehicle assets and authorize drivers. This is a separate role/workspace from the driver dashboard. A fleet owner does not automatically become a driver or gain access to passenger information.

## 1. Dashboard navigation

Use a compact mobile-first navigation with these sections:

1. Overview
2. My Vehicles
3. Driver Access
4. Requests
5. Documents & Inspections
6. Activity & Incidents
7. Agreements
8. Payments & Statements (only when real payment functionality is implemented)
9. Business Profile
10. Help & Support

On small screens use a bottom navigation for Overview, Vehicles, Access and Profile, with remaining items under More. Avoid a long scrolling landing page.

## 2. Overview screen

Show only verified live counts and actionable alerts:
- Total registered vehicles.
- Approved and currently eligible vehicles.
- Pending vehicle reviews.
- Vehicles with expiring documents.
- Active driver authorizations.
- Pending driver-access requests.
- Vehicles currently assigned to active trips (only where owner visibility is contractually permitted).
- Open incidents or maintenance holds.

Every count must come from authorized database data. If data is unavailable, show “Not available” rather than zero. Do not display estimated earnings or trip activity before those systems are real and permissioned.

## 3. My Vehicles

Each vehicle card displays:
- approved exterior thumbnail (if available);
- make/model/year and colour;
- plate number;
- vehicle category;
- approval state and permitted services;
- document/inspection expiry warnings;
- current access state: available, assigned, restricted, suspended or retired.

Actions depend on permissions:
- Add vehicle.
- View vehicle details.
- Submit identity/document revision.
- Request reinspection.
- Retire vehicle (with active-trip and retention safeguards).

A driver or owner must not directly edit approval status. A material identity change creates a new revision and returns the vehicle to review.

### Add vehicle flow

1. Select ownership/control type.
2. Enter registration jurisdiction and plate.
3. Enter make, model, year, colour and category.
4. Enter passenger/cargo capacity where applicable.
5. Select intended service categories.
6. Add front, rear and side exterior photos.
7. Submit required registration, roadworthiness and commercial-use insurance evidence through private storage.
8. Confirm authority to register the vehicle.
9. Review the summary and submit.

Explain that submission is not approval and does not guarantee trips or earnings.

## 4. Driver Access

Display authorized drivers per vehicle:
- driver display name and verification state;
- access status (pending, active, revoked, expired, suspended);
- approved service categories and city/area;
- permission effective dates;
- agreement status;
- last reviewed date.

Owner actions:
- Invite/request a driver.
- Approve or reject an access request after verifying authority and agreement.
- Set permitted service categories and operating period.
- Suspend or revoke future access.
- Review access history.

A fleet owner cannot bypass TIMOVO driver identity, licence or suitability checks. An active authorization does not override vehicle approval or insurance expiry.

## 5. Requests

Separate queues:
- driver requests access to an owner's vehicle;
- owner invites a driver;
- document clarification/review requests;
- inspection or renewal requests.

Every request has a clear state, submitted date, next action and reason. Avoid exposing private driver identity documents to vehicle owners unless legally necessary and specifically authorized. Show only a verification result and the minimum data needed to make the access decision.

## 6. Documents and inspections

Show document type, vehicle association, status, expiry date and next action. Keep document bytes private. Owners may upload only documents they are authorized to provide. Review decisions are made by authorized TIMOVO reviewers, not by the uploader.

Expiry alerts should be generated from server-side dates and configured notice intervals. Expiry blocks new assignments according to policy; it must not silently erase or reassign an active trip.

## 7. Activity and incidents

Provide an auditable timeline:
- vehicle created/updated/submitted;
- review requested/approved/rejected;
- access granted/revoked/expired;
- document uploaded/replaced/expired;
- vehicle assigned/released;
- incident or maintenance restriction;
- owner or representative changes.

Owners see only events they are entitled to see. Do not expose passenger contact details, trip routes or location history by default. Any operational visibility must be narrowly scoped, disclosed and justified by contract and law.

## 8. Agreements and commercial terms

Store agreement status and effective dates, not an informal promise. The interface should support:
- owner-driver agreement;
- fleet-provider agreement;
- rental/lease agreement;
- permitted commercial-use confirmation;
- fee/revenue-share terms, if applicable;
- maintenance, fuel, damage, insurance and incident responsibilities;
- termination and vehicle return process.

Do not show “guaranteed income”, “guaranteed bookings” or payment balances until there is an implemented, reconciled payment/settlement ledger.

## 9. Roles and permissions

| Role | Permitted scope |
|---|---|
| Owner | Own assets and access grants they control |
| Fleet manager | Explicitly delegated fleet assets and drivers |
| Driver | Own profile and assigned/authorized vehicles |
| TIMOVO reviewer | Review assigned vehicle and evidence cases |
| TIMOVO administrator | Authorized platform controls with audited actions |
| Passenger | Only passenger-safe identity for their own assigned booking |

Use explicit server-side authorization for every query and mutation. Hiding a button is not security. Fleet managers must have revocable, scoped delegation; they must not inherit full owner account access.

## 10. Notifications

Provide in-app notices first. Add SMS/email/push only after a real provider and consent/preferences system exist. Important events:
- access request received/decided;
- vehicle review outcome;
- document expiry reminder;
- permission nearing expiry;
- vehicle suspended/reinstated;
- incident or maintenance hold;
- agreement renewal/termination.

Never claim a notification was sent unless provider delivery status confirms it.

## 11. Empty, pending and error states

- No vehicles: explain how to register the first vehicle.
- Pending review: explain that TIMOVO is reviewing evidence; do not promise an approval time.
- Rejected: show the review reason and permitted correction path.
- Expired/suspended: explain which new assignments are blocked and how to request review.
- No authorized drivers: invite a driver without implying they are already approved.
- Network unavailable: show cached read-only information only where safe; do not queue approvals or assignments as if committed.
- Failed upload: keep submission incomplete and allow safe retry; do not mark documents verified.

## 12. Security and privacy requirements

- Owner can only access assets they own/control.
- Fleet manager access is explicitly delegated, scoped and revocable.
- Driver cannot approve their own vehicle or alter reviewer metadata.
- Owner cannot approve a driver's identity or bypass TIMOVO eligibility.
- Private documents remain private; use short-lived scoped access when necessary.
- Passenger sees only assigned vehicle's approved passenger-safe fields.
- No owner access to passenger live location, calls, messages or trip history by default.
- Every sensitive change is logged with actor, time, target and reason.
- Rate-limit invitations and access requests; prevent account enumeration.
- Require re-authentication for high-risk owner, representative and payout changes.

## 13. Build order

1. Implement server-side owner/provider identity and role checks in an isolated restored database.
2. Implement canonical vehicle assets and owner relationships.
3. Implement scoped fleet-manager delegation.
4. Implement driver access requests and authorization history.
5. Implement secure document and exterior-photo storage.
6. Implement owner dashboard read APIs and then mutations.
7. Add vehicle approval, expiry and dispatch eligibility integration.
8. Add booking assignment visibility only where contractually authorized.
9. Add notifications after provider and consent design.
10. Test cross-account isolation, revoked managers, stale sessions, expiry, concurrency, storage paths and historical retention.

## 14. Acceptance tests

- Owner A cannot read or edit Owner B's assets.
- Fleet manager sees only delegated assets and allowed actions.
- Revoked manager loses access immediately to new requests.
- Driver cannot grant themselves access.
- Owner cannot approve a vehicle or driver on behalf of TIMOVO.
- Expired authorization blocks new offers/assignments.
- Suspended vehicle cannot receive new work.
- One vehicle cannot be assigned to conflicting active trips.
- Owner cannot see passenger phone, private messages or live location by default.
- Private documents cannot be fetched by another owner/driver/passenger.
- Failed upload cannot mark a vehicle submitted/approved.
- Identity edits invalidate old approval and passenger consent.
- Historical booking and audit records survive owner/driver offboarding.
- UI does not display fabricated earnings, trips, availability or notification delivery.

## 15. Explicit non-actions

No frontend code, database schema, RLS, grants, Storage buckets, Edge Functions, notifications, payment functionality or deployments were changed. This document is a build specification only.

## Related architecture

- [Canonical fleet vehicle ownership and shared driver access](TIMOVO-CANONICAL-FLEET-VEHICLE-OWNERSHIP-AND-SHARED-DRIVER-ACCESS-ARCHITECTURE-2026-12-09.md)
- [Fleet owner, vehicle partner and driver access programme](TIMOVO-FLEET-OWNER-VEHICLE-PARTNER-AND-DRIVER-ACCESS-PROGRAMME-2026-12-09.md)
- [Vehicle registration, verification and fleet eligibility](TIMOVO-VEHICLE-REGISTRATION-VERIFICATION-AND-FLEET-ELIGIBILITY-SPECIFICATION-2026-12-09.md)
