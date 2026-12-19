# TIMOVO Frontend Role-Dependency Inventory

Read-only source audit of `main/index.html`, fetched 2026-12-16.
Source revision: `72969eac61c252c31889b5b15da9638ae321b118`.
No source code was changed.

## Scale

Found 124 references to `window.timovoAccountRole` in the current homepage source.

Rough literal classification (not mutually exclusive):
- 45 references involving driver workspace/driver operations.
- 23 references involving passenger workspace/booking operations.
- 8 references involving administrator gates.
- 19 references snapshotting the current role to prevent stale asynchronous results.
- Remaining references are role assignment, shared navigation, combined trusted-contact/notification handling, or mixed conditions.

These counts are inventory aids, not a mechanical replacement instruction. Each use needs to be classified by intent.

## Areas that must be refactored

### 1. Account resolution and workspace navigation
- `refreshAccount()` currently resolves one exclusive role: admin, else driver if a driver row exists, else passenger.
- It stores that value in `window.timovoAccountRole`.
- It hides passenger booking/services when driver role wins and shows the driver dashboard.
- Target: separately resolve admin membership, passenger capability and driver-record presence. For non-admin accounts with both capabilities, maintain an explicit active workspace. For admins, retain the separate admin dashboard and do not infer ordinary passenger/driver access from a workspace selector.

### 2. Passenger workspace
References affect:
- booking entry and form submission;
- AI-generated journey continuation;
- passenger booking list/history and offers;
- assigned driver details and trip tracking;
- cancellation, payment/refund and support entry points;
- passenger periodic location refresh.

Target: passenger actions should require a signed-in non-admin identity and ownership checks in the database, not absence of a driver record. The passenger workspace must remain available for dual-role accounts.

### 3. Driver workspace
References affect:
- driver presence/GPS write and cleanup;
- driver application and application submission;
- driver service area and vehicle arrangement;
- vehicle registration and vehicle edits;
- driver and vehicle document uploads;
- availability toggle;
- active trips, open bookings, offer operations and trip location sharing.

Target: require driver-record presence and keep every existing server-side approval, licence, vehicle/document, active-area, availability, GPS freshness and trip-state requirement. Active workspace is only a UI selection; it is not a security credential.

### 4. Shared account features
Role snapshots also protect asynchronous profile, communication preferences, data export, privacy requests, profile photo upload/save, notifications and trusted contacts. These must be guarded by user ID/session identity and an appropriate capability, not invalidated merely because the user switched workspace. Do not break the existing stale-session protection.

### 5. Administrator security
Administrator checks appear in dashboard, private document, moderation and admin actions. Preserve:
- membership in `admin_users`;
- existing MFA/AAL2 checks;
- `admin-authorized` UI state;
- server-side admin allow-list and MFA checks.

Do not let the active workspace or driver-row presence grant administrator access. Legacy admin + driver overlap must remain a dedicated negative regression case.

## Suggested implementation pattern (not yet applied)

Use a small, central account-capability state populated only after server reads:
- `isAdmin`: admin membership confirmed;
- `hasDriverRecord`: own driver row confirmed;
- `canUsePassengerWorkspace`: signed-in and not admin (subject to explicit product decision for admin accounts);
- `canUseDriverWorkspace`: signed-in, not admin, and own driver record exists;
- `activeWorkspace`: presentation state `passenger` or `driver`; never used as authorization.

For ordinary non-admin accounts, default to passenger workspace and offer a driver workspace tab when a driver row exists. A passenger without a driver row sees the driver application entry. Once an application creates a pending driver row, keep passenger capability and add the pending driver workspace. Do not silently change a user's active workspace after application.

Do not simply globally replace `window.timovoAccountRole==='driver'` with driver-record presence: some references intentionally stop driver GPS or asynchronous UI when the driver workspace is not active. Use separate helpers for capability and active workspace, e.g. `timovoHasDriverCapability()` and `timovoIsDriverWorkspaceActive()`.

Do not globally replace `window.timovoAccountRole==='passenger'` with non-admin: some timers should run only while passenger workspace is active, while passenger booking access itself should remain available to a dual-role account. Keep these separate.

## Critical driver-application defect
- Application entry is currently selected when the exclusive role is passenger.
- The application submit handler separately requires the exclusive role to be driver.
- This is internally contradictory for a first-time applicant whose profile is created as customer.
- Database driver INSERT policy already permits a non-admin user to create only their own pending/unavailable driver row.
- Target: permit the non-admin authenticated user to submit from the passenger workspace; create only a pending/unavailable row for `auth.uid()`; never set approval or availability; retain admin exclusion and private owner-scoped document uploads.

## Safe refactor sequence

1. Add capability and active-workspace state without changing existing role checks.
2. Add workspace navigation markup and visibility handling.
3. Refactor shared account/profile features to use session identity.
4. Refactor passenger features to use passenger capability + active workspace where appropriate.
5. Refactor driver features to use driver capability + active workspace where appropriate.
6. Fix the application submit contradiction.
7. Change account refresh to resolve admin, driver row and passenger capability independently.
8. Only then introduce the reviewed additive database authorization migration, after backup.
9. Test on preview against an isolated test database; current preview may point at production Supabase, so do not test writes there without explicit safety controls.

## Non-goals

No production deploy, database migration, role rewrite, driver approval, admin change, account deletion or data reset. No mass search-and-replace.
