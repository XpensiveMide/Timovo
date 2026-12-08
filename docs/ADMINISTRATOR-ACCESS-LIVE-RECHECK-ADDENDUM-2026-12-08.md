# TIMOVO Administrator Access Audit — Live Recheck Addendum

**Review date:** 8 December 2026  
**Scope:** Rechecked the feature-branch admin UI, live PostgreSQL grants/RLS policies, administrator RPC definitions and function EXECUTE grants.  
**Change control:** Read-only inspection only. No production rows, permissions, schema, accounts, secrets or deployments were changed.

## Why this addendum exists

An earlier administrator review document in this branch contains an outdated statement that the admin dashboard's service-area editing action was not established. The current `index.html` does include a service-area activate/deactivate interface calling `admin_set_service_city_active`. This addendum corrects that point and records additional live permission findings.

## Confirmed administrator boundary

- `admin_users` has two authenticated SELECT policies, both restricted to `user_id = auth.uid()`. They are redundant but do not grant membership write access.
- The only table-level grant to `authenticated` on `admin_users` is SELECT. No INSERT, UPDATE or DELETE grant was present.
- The three reviewed privileged RPCs — `admin_set_driver_verification`, `admin_set_service_city_active`, and `admin_review_trip_safety_report` — are SECURITY DEFINER routines with an empty search_path and explicitly check the current `auth.uid()` against `admin_users`.
- Their EXECUTE grants are to `authenticated`, `service_role` and `postgres`; the RPC membership checks are therefore essential and are present.
- `service_cities` grants SELECT to anon/authenticated but no table-level UPDATE grant to authenticated. The admin UI uses the protected RPC for changes.

## Sensitive operations found in the current admin UI

### Driver approval / rejection

The dashboard lists driver applications and calls `admin_set_driver_verification`. The RPC:
- derives the acting user from `auth.uid()` and checks administrator membership;
- accepts only approved/rejected;
- for approval, requires approved identity, driver's licence, vehicle registration and insurance documents, plus at least one registered vehicle;
- updates verification status and forces the driver offline.

Gaps: no mandatory reason/note for rejection, no append-only action history, and no explicit check here that the registered vehicle itself has passed a distinct vehicle-level approval workflow.

### Driver document review — highest-priority admin write concern

The browser directly calls `driver_verification_documents.update(...)` to set status, note, reviewer and timestamp. Live grants show `authenticated` has table-level SELECT, INSERT, UPDATE, DELETE, TRIGGER and TRUNCATE privileges on this table. RLS currently:
- allows drivers to insert only their own pending row with review fields empty;
- allows drivers to read their own rows;
- allows admins to read all rows;
- allows admins to update rows, with a check that the final row is approved/rejected and reviewer/timestamp match the current admin.

The RLS check is valuable but does not narrow the UPDATE to only review columns. The admin client writes through the general table update endpoint, rather than a purpose-built review RPC. The current row stores only the latest decision; no append-only review history was identified.

**Required repair:** replace the direct update with a narrow transactional RPC accepting only document ID, decision and note; derive reviewer/time server-side; validate a pending-to-final transition; write an immutable review event in the same transaction; then revoke unnecessary broad table privileges after testing every legitimate write path and preparing rollback.

### Service-area activation / deactivation — correction to earlier review

The dashboard explicitly lists Nigerian service areas and offers Activate/Deactivate controls. It calls `admin_set_service_city_active`, which:
- derives and checks the current administrator;
- validates city ID and boolean state;
- updates the matching Nigerian service-city row;
- when deactivating, sets matching registered drivers offline.

**Important gap:** the RPC does not inspect active bookings before deactivation and does not write an audit event. Setting drivers offline does not itself cancel or safely reassign active trips. Activation relies on a browser confirmation prompt but the database routine does not enforce evidence of operational readiness, support coverage or approved driver capacity.

**Required repair:** add server-side active-trip impact checks and an explicit operational readiness workflow; preserve active trips safely; require a reason; record before/after state in an immutable admin event.

### Safety-report review

The dashboard reads reports and calls `admin_review_trip_safety_report`. The RPC checks admin membership, permits only `under_review`, `resolved` or `dismissed`, limits the note to 2,000 characters, updates the report's current review fields and inserts an in-app notification for the reporter. The RPC has an empty search_path.

The report table's authenticated RLS policies are SELECT-only (reporter own reports and admin reports); no authenticated UPDATE policy was found. The general table grant includes UPDATE/DELETE/TRUNCATE, but RLS blocks ordinary row updates/deletes absent a matching policy. No immutable report-review event history was identified.

## Additional live privilege finding: broad grants

The live `information_schema.role_table_grants` result shows authenticated table-level TRUNCATE privileges on `driver_verification_documents` and `trip_safety_reports`, in addition to broad UPDATE/DELETE grants. TRUNCATE is not governed by row-level security in the same way as row operations. These grants should be treated as an unnecessary high-risk privilege and investigated for removal after checking all application dependencies and the project's default privileges.

Do not assume that an RLS policy alone protects a table from TRUNCATE. Verify effective grants for every sensitive table, including inherited/default privileges, and revoke TRUNCATE from client roles where it is not explicitly required. This addendum does not execute any revocation.

## Audit history and MFA

No append-only administrator action/event table was identified in the inspected schema search. Current driver/report rows retain latest state rather than a full event trail. MFA enforcement for every administrator account remains unverified; the database review cannot prove that the Supabase Auth dashboard enforces MFA or that admin devices are secure.

Recommended event record: database timestamp, actor ID, action, target type/ID, prior and resulting status, mandatory reason for high-impact decisions, correlation ID, and safe metadata only. Ordinary application admins should not be able to UPDATE/DELETE event history.

## Prioritized release blockers

1. Replace browser-side document-row UPDATE with a narrow transactional review RPC and immutable event.
2. Review and remove unnecessary authenticated TRUNCATE privileges on sensitive tables; audit default privileges and all client-role grants.
3. Add immutable events for driver decisions, document decisions, safety-report decisions and service-area changes.
4. Make service-area deactivation active-trip-aware; do not strand active trips or rely only on taking drivers offline.
5. Require documented reasons for rejection and high-impact configuration changes.
6. Verify enforced MFA/step-up for all admin accounts and test normal-user direct RPC calls, forged IDs, invalid transitions and unauthorized document access.
7. Correct notification wording: current review paths create in-app notification rows; they do not prove push/SMS/email delivery or human acknowledgement.

## Release decision

**Administrator controls remain NO-GO for unrestricted public ride operations** until the P0 items above are repaired and tested. This is a control-design finding, not a claim that an unauthorized person has accessed the system.

No production change was made during this recheck.
