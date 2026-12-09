# TIMOVO Owner/Fleet Dashboard Frontend Integration and Role Access Map

**Date:** 2026-12-09  
**Branch:** `feature/timovo-live-trip-map`  
**Status:** Read-only frontend review and integration contract; no application changes.

## Executive decision

The current `index.html` is a single-page application with a customer booking area, a driver dashboard and an admin dashboard. It has no owner/fleet dashboard, no owner/fleet role model, and no owner/provider database entities. The existing driver dashboard directly inserts and reads `public.vehicles` using `driver_id = currentUser.id`.

Therefore an owner dashboard cannot safely be switched on by adding a new HTML panel alone. It needs a new server-enforced owner/provider identity, canonical vehicle assets, delegated fleet-manager access and driver-vehicle authorization records first.

**Implementation approach:** add a separately gated owner/fleet workspace, preserve all existing customer/driver/admin paths, and use dedicated server-side APIs/RPCs for owner operations. Do not overload `drivers`, `admin_users`, or the legacy `vehicles.driver_id` ownership semantics.

## 1. Existing frontend structure (verified)

Feature-branch `index.html` is a single file (~1,991 lines, ~95 KB at review time).

Relevant current structure:
- Customer booking/history UI is present earlier in the document.
- Auth state is maintained in `currentUser`; `db.auth.onAuthStateChange` updates it and calls `refreshAccount()`.
- Driver dashboard is appended to `main.wrap` in the section `#driverDashboard`.
- Driver dashboard loader: `loadDriverDashboard()`.
- Vehicle list loader: `loadDriverVehicles()`.
- Admin dashboard is appended as `#adminDashboard`.
- Admin role is currently checked by reading `admin_users.user_id` for the signed-in user.
- `refreshAccount()` calls customer refresh, notifications, driver dashboard and admin dashboard loaders, then establishes realtime subscriptions.

Current driver vehicle workflow:
- Driver registration inserts directly into `vehicles` with `driver_id`, `vehicle_type`, `make`, `model`, `plate_number`.
- Driver vehicle list selects `vehicle_type,make,model,plate_number` filtered by `driver_id`.
- Driver readiness UI counts any registered vehicle; the database RPC remains authoritative for availability.
- The current vehicle table does not encode owner/provider or shared access relationships.

## 2. Safe integration points

### A. Authentication and account refresh

Do not infer owner permissions from a profile label, selected dashboard tab, URL parameter or client-side role value.

After authentication:
1. Keep existing customer booking refresh behavior unchanged.
2. Resolve the user's owner/provider memberships through a narrowly scoped authenticated read/RPC.
3. Resolve fleet-manager delegations separately, including scope and expiry.
4. Render the owner/fleet navigation only if the server confirms an active membership.
5. On sign-out, account switch, membership revocation or expired delegation, clear owner data, subscriptions and signed URLs immediately.

Do not put owner/provider membership into untrusted user-editable profile metadata as the source of authorization.

### B. New owner/fleet section

Add a dedicated section after the existing driver dashboard and before the admin dashboard:
- `#ownerDashboard`
- `#ownerMessage`
- `#ownerOverview`
- `#ownerVehicles`
- `#ownerDriverAccess`
- `#ownerRequests`
- `#ownerDocuments`
- `#ownerActivity`
- `#ownerAgreements`

Keep it hidden until server-side membership resolution succeeds. Hidden UI is a presentation decision only; every database query and mutation must independently enforce access.

### C. New frontend modules/functions

Keep the existing single-file pattern initially to minimize deployment/build changes, but isolate functions clearly:
- `loadOwnerDashboard()`
- `loadOwnerMembership()`
- `loadOwnerOverview()`
- `loadOwnerVehicles()`
- `loadOwnerDriverAccess()`
- `loadOwnerRequests()`
- `loadOwnerDocuments()`
- `loadOwnerActivity()`
- `submitOwnerVehicle()`
- `requestDriverAccess()`
- `reviewDriverAccessRequest()`
- `revokeDriverAccess()`

These names are a proposed integration contract, not existing functions. Each mutation should call a purpose-built RPC or guarded server endpoint. Avoid direct client writes to approval state, owner verification, reviewer metadata or audit tables.

### D. Realtime subscriptions

Subscribe only to rows the authenticated user is authorized to see. Prefer server-filtered owner membership and owner-scoped events. On revocation or account change, remove all owner channels and clear displayed data. Do not subscribe to all vehicle or driver rows and filter them in JavaScript.

## 3. Proposed server API contract

The exact RPC names must be finalized after the restored database schema and migration owner are confirmed. Logical operations:

| Operation | Read/write | Required server checks |
|---|---|---|
| Resolve my owner memberships | Read | Authenticated user; active membership |
| Load owner dashboard summary | Read | Owner/provider scope; only allowed aggregates |
| List my vehicle assets | Read | Owner or delegated fleet-manager scope |
| Create vehicle asset submission | Write | Authorized owner; normalized plate; valid input; pending review only |
| Update draft vehicle | Write | Owner scope; draft/rejected revision only |
| Submit vehicle revision | Write | Owner scope; immutable revision/audit event |
| List driver-access requests | Read | Owner asset scope; minimum driver identity data |
| Invite/request driver access | Write | Owner controls asset; rate limit; explicit service/date scope |
| Decide access request | Write | Owner grant authority; no bypass of TIMOVO driver/vehicle approval |
| Revoke access | Write | Owner/delegate permission; active-trip safeguards |
| List documents/expiry | Read | Owner asset scope; private metadata only |
| Create scoped evidence URL | Read/action | Exact owner/asset/document authorization; short expiry |
| Read activity timeline | Read | Owner scope; redact passenger and private trip data |

No public anonymous operation is allowed to create owner assets or driver grants.

## 4. Data model dependencies

The dashboard must wait for these backend entities/relationships:
- owner/provider accounts;
- owner/provider user memberships and role scope;
- canonical physical vehicle assets;
- delegated fleet-manager permissions;
- driver-to-vehicle authorization;
- vehicle review/audit events;
- vehicle compliance document metadata;
- booking-to-vehicle/access binding.

Do not create the owner dashboard by repurposing the current `vehicles.driver_id` column. Do not drop or weaken `vehicles_plate_number_key` before canonical asset migration and duplicate audit.

## 5. Compatibility requirements

- Existing customer login and booking history continue to work.
- Existing driver applications, driver documents and operating-area selection continue to work.
- Existing driver dashboard remains available to driver accounts.
- A driver who also owns a vehicle can access both workspaces, but owner access does not grant driver approval.
- A fleet manager who is not a driver must not see driver-only controls.
- Existing admin dashboard stays separate and requires the current admin membership check plus guarded server RPCs.
- Historical vehicles and bookings remain readable; no guessed owner, vehicle assignment or approval state is inserted.
- Existing public profile and passenger assigned-driver queries must not expose owner private information.

## 6. UI state and content rules

Display only server-returned data:
- Counts must be actual authorized counts; no mock zeros or fabricated earnings.
- Status labels distinguish submitted, pending review, approved, rejected, suspended, expired and retired.
- An upload is not an approval.
- A driver invitation is not an active authorization until all checks pass.
- An owner access grant is not a TIMOVO driver verification.
- A vehicle can be approved for one service and blocked for another.
- No payout balance or owner earnings panel until a reconciled ledger exists.
- No live passenger location or passenger phone number in owner screens by default.

## 7. Test matrix

1. Ordinary customer cannot load owner data.
2. Driver with no owner membership cannot load owner data.
3. Driver who owns a vehicle can access only their own owner workspace and separate driver workspace.
4. Owner A cannot read Owner B's assets by changing request IDs.
5. Fleet manager can access only delegated assets and allowed actions.
6. Expired/revoked delegation is rejected by the server and clears the UI.
7. Owner cannot write vehicle approval/reviewer metadata.
8. Owner cannot approve driver identity or licence.
9. Driver cannot self-grant owner asset access.
10. Passenger cannot read owner details or private documents.
11. Owner cannot read passenger contact, chat or live location by default.
12. Cross-account storage path and signed-URL tests deny access.
13. Realtime events do not leak unrelated owners' records.
14. Account switch/sign-out clears prior owner's cached data.
15. Existing customer, driver and admin regression suites pass.
16. Owner offboarding preserves historical trip and audit evidence.

## 8. Safe implementation sequence

1. Complete full database/Auth/Storage backup and prove restore.
2. Use an explicitly approved disposable restored development database.
3. Implement owner/provider membership and canonical asset tables with RLS, column privileges and guarded RPCs.
4. Implement driver authorization and audit history.
5. Implement document/photo storage controls.
6. Add read-only owner dashboard data endpoints and verify cross-account isolation.
7. Add owner mutations one at a time with server-side checks.
8. Integrate vehicle approval, dispatch and booking-bound assignment.
9. Add frontend section and role-aware refresh lifecycle.
10. Test customer/driver/admin regressions, account switching, concurrency and storage isolation.
11. Preview test only after all checks pass; production remains separate and requires explicit authorization.

## 9. Current blocker

The current recovery workspace is not a verified full backup: Dropbox backup folders were previously empty. A paid Supabase development branch has a known hourly cost and has not been created. The owner/fleet schema does not yet exist. Thus the correct next action is to secure and restore the current project into an approved isolated environment, not to write untested SQL or expose an unfinished dashboard on the live site.

## 10. Explicit non-actions

No frontend file, SQL migration, table, policy, grant, trigger, RPC, Storage bucket, secret, payment path or deployment was changed during this review. No owner dashboard is live or available to users.

## Related documents

- [Owner and fleet manager dashboard specification](TIMOVO-OWNER-AND-FLEET-MANAGER-DASHBOARD-SPECIFICATION-2026-12-09.md)
- [Canonical fleet vehicle ownership and shared driver access architecture](TIMOVO-CANONICAL-FLEET-VEHICLE-OWNERSHIP-AND-SHARED-DRIVER-ACCESS-ARCHITECTURE-2026-12-09.md)
- [Vehicle schema, RLS and migration dependency inventory](TIMOVO-VEHICLE-ELIGIBILITY-SCHEMA-RLS-AND-MIGRATION-DEPENDENCY-INVENTORY-2026-12-09.md)
