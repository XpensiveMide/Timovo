# TIMOVO Dual-Workspace Account Foundation

Status: design and implementation plan only. No production database or production deployment changes.

## Goal

Allow one authenticated person to use passenger and driver services from the same TIMOVO account without losing passenger history or weakening driver/admin controls.

## Confirmed current-state findings

- New auth users receive a `profiles` row with `role='customer'` from `handle_new_user()`.
- `profiles_role_check` currently permits only `customer` and `driver`.
- Account refresh resolves one exclusive UI role: admin membership first, then presence in `drivers`, otherwise passenger.
- A driver record therefore switches the account away from passenger mode.
- The driver application UI is reachable for passenger users, but the application submit handler requires `window.timovoAccountRole === "driver"`; this blocks the intended passenger-to-driver application.
- The passenger booking INSERT policy rejects any user with a row in `drivers`, as well as admin users.
- Several passenger RPCs reject users who have a driver row or require `profiles.role='customer'`.
- Driver actions use driver membership and additional approval, licence, vehicle/document, operating-area, availability and fresh-location checks.
- Administrator access is independently represented in `admin_users`; sensitive admin actions use MFA. Do not collapse admin into passenger/driver capabilities.
- Existing account data must remain intact. Current production account snapshot showed two profiles, one pending driver record, one pending vehicle and one admin membership; one account has both admin membership and a driver record. Treat this overlap as a migration test case, not a reason to auto-grant access.

## Target authorization model

Keep one auth identity and profile. Represent capabilities separately from the active screen:
- Passenger capability: available to normal signed-in customer accounts, including accounts that also have a driver application/record.
- Driver capability: presence of the user's driver record, but driver tools are limited by pending/approved/rejected state and the existing licence, vehicle, documents, active-area, availability and GPS checks.
- Administrator capability: independent allow-list membership in `admin_users`, with existing MFA gates unchanged.

The selected workspace is a presentation preference only. It must never grant database privileges. Every RPC and RLS policy must authorize from `auth.uid()`, record ownership, admin membership and relevant driver eligibility.

## Required implementation phases

1. **Inventory and compatibility**
   - Enumerate all role-dependent frontend code and all SECURITY DEFINER functions/policies that equate driver-row existence with loss of passenger access.
   - Preserve current profile role values during the transition; do not bulk-update existing profile rows.
   - Confirm admin + driver overlap remains admin-gated and cannot use passenger booking actions unless an explicit policy decision says otherwise.

2. **Database foundation**
   - Add a narrowly scoped capability/workspace preference mechanism only if it is needed; do not rely on a client-supplied role.
   - Change passenger booking creation and passenger RPC guards to permit an authenticated non-admin owner even when that user has a driver record.
   - Retain strict booking ownership, pending-state, driver assignment and admin exclusions.
   - Retain all driver-side verification and dispatch checks.
   - Keep admin RPC MFA and allow-list checks unchanged.
   - Use additive migrations and rollback notes. Do not drop or rewrite existing records.

3. **Frontend workspace switch**
   - Resolve admin membership separately from passenger/driver capabilities.
   - For non-admin users, show passenger workspace and, if a driver record exists, driver workspace.
   - For users without a driver record, show the existing driver application entry and allow a pending application.
   - Replace role checks used only for navigation/rendering with capability + active-workspace checks.
   - Keep server-side security checks independent from the active workspace.
   - Preserve user profile, booking history, trusted contacts, notifications and communication settings.

4. **Driver application**
   - Allow an authenticated non-admin user to submit their own application from passenger workspace.
   - Insert only a pending driver record for `auth.uid()`; do not set approval or availability.
   - Treat duplicate submissions idempotently and reload the pending application state.
   - Admin + driver overlap must not be used to create a new driver application or bypass admin restrictions.
   - Keep document uploads private and owner-scoped.

5. **Regression and security tests**
   - Passenger-only user can book, cancel eligible trips, view history, offers, assigned-driver details, trusted contacts and safety/support tools.
   - Passenger with pending driver application retains all passenger actions and sees pending driver progress.
   - Approved driver can switch workspaces; passenger actions remain available; driver actions still require every existing eligibility check.
   - Rejected/pending driver cannot dispatch, offer fares or publish trip location.
   - Admin-only user remains admin-only and MFA-gated.
   - Admin + legacy driver-row account remains admin-gated; no accidental driver dispatch or passenger booking.
   - User cannot read/write another user's driver application, documents, bookings, messages or location.
   - Existing booking and driver history remains visible and unchanged.
   - Test session refresh, sign-out/sign-in, iPhone Safari/Chrome layout and realtime refresh in each workspace.

## Explicit non-goals

- No automatic driver approval.
- No automatic vehicle approval or document approval.
- No weakening of MFA, RLS, booking ownership, location freshness or dispatch checks.
- No changes to production data, production environment variables, payment activation or deployment in this phase.

## Rollback

Use additive, separately versioned SQL migrations and a dedicated feature branch. Do not drop columns/tables or bulk-convert roles. If regression occurs, revert the frontend branch and apply a reviewed compensating migration; preserve all user rows and uploaded files.
