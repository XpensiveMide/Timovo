# TIMOVO Administrator Access and Privileged Operations Review

Date: 2026-12-07
Repository: XpensiveMide/Timovo
Supabase project: xgtqeoeuxlvqwyqyolki

## Scope and safety

Read-only inspection of the production database's admin membership table, RLS policies, grants, privileged RPC definitions, and admin dashboard code. No administrator identities, email addresses, passwords, access tokens, report contents, driver documents, or private records were exposed. No database, Auth, RLS, account, or deployment changes were made.

## Confirmed protections

1. `public.admin_users` has a primary key on `user_id` and a foreign key to `auth.users(id)`.
2. The `authenticated` role has SELECT only on `admin_users`; it has no INSERT, UPDATE, or DELETE grants. Those write privileges are limited to trusted database/service roles.
3. RLS on `admin_users` allows authenticated users to read only their own membership row. Two policies currently express the same self-read condition; this is redundant, not an observed privilege escalation.
4. The table currently has one configured administrator membership. This is an aggregate count only; no identity was retrieved.
5. The inspected admin RPCs (`admin_review_trip_safety_report`, `admin_set_driver_verification`, `admin_set_service_city_active`) are SECURITY DEFINER functions with an empty search_path. Each checks `auth.uid()` against `admin_users` before performing its privileged action.
6. The inspected admin RPCs are executable by `authenticated`, but not by `anon` or `PUBLIC`. Authenticated execute permission is expected because the functions perform their own admin membership check.
7. Driver RLS explicitly allows a configured admin to read and update driver records; ordinary users can read/update only their own driver row, and driver registration is constrained to the caller's own ID with pending/unavailable defaults.
8. Driver document review policies require an administrator membership. The review write policy additionally requires `reviewed_by = auth.uid()`, a non-null review timestamp, and an approved/rejected status.
9. The admin driver-approval RPC checks that all four required document types (identity, driver's licence, vehicle registration, insurance) have approved review records and that at least one vehicle record exists before approving a driver.
10. Safety-report review is routed through an admin-only RPC, validates allowed status values and note length, records reviewer/time, and notifies the reporter.
11. The admin dashboard is invoked after account refresh, but its data operations are backed by RLS and privileged RPC checks. Hiding or showing the dashboard in the browser is not treated as a security boundary.

## Findings and risks

### ADM-1 — The sole configured admin has no enrolled MFA factor

- There is currently one configured admin membership.
- Aggregate check found zero configured admin memberships with a verified MFA factor.
- This is a high-impact account-takeover risk: compromise of the sole admin account could expose private driver documents and safety reports and permit privileged changes to driver approvals and active service areas.
- Recommendation: enable MFA for the administrator account using an available free method supported by Supabase Auth (for example, authenticator TOTP if supported by current project settings). Confirm recovery codes/backup access and test login and recovery before requiring MFA. Also enable MFA on the associated email and source-control accounts. Do not disable the only admin or lock out account recovery during setup.

### ADM-2 — Single-admin operational dependency

- Only one admin membership is configured. This is a single point of failure for driver verification, safety-report triage, and service-area management.
- Recommendation: before real operations, establish at least one separately controlled backup administrator with a named owner and documented responsibilities. Add membership only through a trusted server/database operator after verifying identity and MFA; do not add an admin self-service endpoint or expose INSERT/UPDATE grants to ordinary users.

### ADM-3 — Duplicate self-read policies on admin_users

- Two SELECT policies on `admin_users` both allow the authenticated user to read their own `user_id`.
- This is redundant and was previously flagged as a multiple-permissive-policy warning.
- Recommendation: remove one duplicate only in a reviewed migration after a database backup and policy regression tests. No production policy has been changed.

### ADM-4 — Admin UI renders for ordinary users, but server-side checks protect data

- The admin dashboard markup is inserted for every visitor and `loadAdminDashboard()` is called after account refresh.
- Non-admin users receive an administrator-only response and cannot read admin-only data due to RLS. Privileged RPCs independently check admin membership.
- Recommendation: optionally hide the admin panel in the UI for non-admins to reduce confusion, but preserve all server-side RLS and RPC authorization. UI hiding is not a substitute for server-side controls.

### ADM-5 — Driver approval currently checks for any vehicle row, not an independently approved vehicle

- The admin driver-approval RPC checks for existence of a vehicle record, while the existing vehicle table does not have a separate verified/approved status.
- This aligns with the previously documented vehicle-verification gap. Approved driver documents alone do not prove the currently registered vehicle is independently verified.
- Recommendation: implement a separate pending/approved/rejected vehicle review lifecycle, link vehicle registration and insurance evidence to the specific vehicle, and require an approved active vehicle in both driver availability and driver-offer validation. Backfill existing vehicles to pending review; do not automatically approve legacy records.

### ADM-6 — Safety report administration is access-controlled but operational response is not established

- Database notifications and admin report status updates do not establish a staffed safety response service.
- Recommendation: define on-call coverage, response targets, escalation steps, evidence access/retention, and incident ownership before accepting live trips. Do not market the notification feature as 24/7 emergency response.

## Recommended next steps

1. Protect the existing sole admin account with MFA and secure recovery; test before changing enforcement.
2. Establish a backup admin only after a separately controlled account and MFA are ready.
3. Draft a minimal migration to remove the duplicate `admin_users` SELECT policy, but do not apply it until a verified database backup and restore process exist.
4. Plan vehicle-specific verification before any driver can be approved for live operations.
5. Define safety-report response operations and incident ownership.
6. Run negative authorization tests: ordinary passenger cannot view admin records, approve a driver, review a report, activate a service area, or access private driver documents; anonymous users cannot call privileged RPCs.

## Release status

NOT READY for public launch. The reviewed controls show good server-side admin membership checks, but the single admin has no enrolled MFA, there is no backup admin, vehicle-specific approval is missing, and safety response operations are not established. This review made no production changes.
