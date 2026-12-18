# Dual-Workspace Frontend Implementation Blueprint

Status: design-only, not applied to `index.html`.
Base source reviewed: `72969eac61c252c31889b5b15da9638ae321b118`.

This document turns the role inventory into a safe implementation sequence. It deliberately does not provide a one-shot replacement patch because 124 current role references serve different purposes.

## Account model

Keep the database's existing profile role unchanged. Resolve capabilities from authenticated server reads:

```js
{
  userId,
  isAdmin,                 // admin_users membership
  hasDriverRecord,         // own drivers row exists
  passengerAllowed,        // signed-in and not admin
  driverAllowed,           // signed-in, not admin, own driver row exists
  activeWorkspace          // "passenger" | "driver" | "admin"
}
```

Rules:
- Admin membership has priority. Admin remains isolated; a driver row on an admin account does not create a driver workspace.
- For ordinary users, passenger capability is independent of driver-record presence.
- Driver capability requires the own driver row; driver operational capability still requires the existing server-side approval, licence, vehicle, document, location, area and availability checks.
- The active workspace is presentation state only. Never use it as authorization.

## Current source integration points

1. `refreshAccount()` around the existing account handoff currently reads `admin_users` and `drivers` in parallel, then collapses them into one role. Change this to retain both independent facts and derive the active workspace.
2. `renderTimovoRoleQuickAccess(role)` currently renders a single role's tile list. It should receive the active workspace, while the workspace switcher is rendered separately from the quick-access tiles.
3. `moveTimovoRolePanelsIntoAccount()` already centralises passenger bookings, driver application, driver dashboard and admin dashboard in `#roleDashboardWorkspace`. Keep this host.
4. `openTimovoSafetyDestination()` currently chooses a single destination based on the exclusive role. Change it to use the active workspace, with admin MFA gate unchanged.
5. `openPassengerBooking()` currently requires the exclusive passenger role. Change the UI gate to passenger capability plus passenger active workspace; server ownership and RLS remain authoritative.
6. `loadDriverDashboard()` currently decides whether it is rendering the application entry from the exclusive passenger role. Replace this with explicit application-vs-driver-dashboard mode so a dual-role account can open either workspace.
7. The driver application submit handler currently requires `applicantRole === "driver"`, even though the form is shown to passenger users. The handler should instead require a signed-in non-admin identity and re-confirm `auth.getUser()` before inserting only `id=auth.uid()`, `verification_status='pending'`, `is_available=false` plus the selected operating area. Existing INSERT policy already enforces the pending/unavailable and admin constraints.

## Workspace switcher behavior

Add a compact accessible control near the account role label:
- Passenger workspace
- Driver workspace (only when `hasDriverRecord` is true)
- No driver tab for a passenger-only account; show the existing driver application tile/entry instead.
- Admin accounts show only administrator workspace.

When switching:
1. Confirm the same authenticated user is still active.
2. Set active workspace state.
3. Update the account heading and quick-access tiles.
4. Hide the inactive dashboard panels without destroying their DOM or user-entered draft state.
5. Passenger activation: reveal passenger tools; load passenger bookings, trusted contacts and passenger location state as appropriate.
6. Driver activation: reveal driver dashboard; call `loadDriverDashboard()`; start driver presence only if the existing user-enabled/approval flow permits it.
7. Refresh notifications without discarding a still-valid user session.
8. Do not change Supabase profile role, driver verification status, availability, documents, or bookings.

Default for a non-admin account should be Passenger workspace. A user who is already a driver can switch to Driver workspace. After a new application is submitted, keep the Passenger workspace active and show an application-submitted confirmation; refresh capability state to reveal the Driver workspace tab.

## Async safety

Many functions capture the active role to prevent late results from rendering into a different workspace. Replace role snapshots with:
- captured `userId` for session identity;
- captured `requestId` / load generation;
- workspace snapshot only when the result is strictly workspace-specific.

A passenger profile photo upload, communication preference save, privacy request or data export must not become invalid just because the user switches from passenger to driver. Conversely, a passenger booking result must not render into the driver panel. Keep user/session checks in every async path.

## Server-side follow-up required before end-to-end dual use

Frontend changes alone are not enough. Before production:
- booking INSERT policy must allow the passenger capability for a non-admin user even when that user has a driver row;
- the passenger-only RPCs reviewed in `DUAL_WORKSPACE_RPC_REVIEW.md` must remove only driver-row exclusions and replace profile-role checks with explicit non-admin identity/ownership checks;
- explicit admin exclusion must be added to passenger RPCs that currently rely only on `profiles.role='customer'`;
- driver and admin security checks must remain unchanged;
- no client-provided role/workspace value may authorize a request.

## Test matrix

| Account state | Passenger workspace | Driver workspace | Admin workspace |
|---|---|---|---|
| Passenger only | Yes | Application only | No |
| Passenger + pending driver row | Yes | Yes, pending/readiness only | No |
| Passenger + approved driver | Yes | Yes, subject to full dispatch eligibility | No |
| Admin only | No | No | MFA protected |
| Admin + legacy driver row | No | No | MFA protected |

Also test:
- sign-out during a workspace switch;
- switching while bookings, profile uploads or GPS updates are in flight;
- expired/stale auth token;
- driver pending or rejected;
- approved driver with expired licence or vehicle document;
- driver unavailable or stale GPS;
- inactive service city;
- admin without MFA and admin with MFA;
- booking creation, offers, cancellation, refund and trip history;
- notifications and trusted contacts in both workspaces.

## Release gates

Do not merge/deploy until:
1. isolated test project or safe database snapshot exists;
2. additive SQL changes are reviewed and tested;
3. frontend unit/static checks pass;
4. both workspaces work for the same non-admin account without duplicate accounts;
5. admin + driver overlap stays locked out of passenger/driver tools;
6. existing passenger-only and driver-only accounts pass regression;
7. backup/export is complete and verified, including Storage objects;
8. user explicitly approves production migration and deployment.
