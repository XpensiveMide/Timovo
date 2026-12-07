# TIMOVO — targeted SECURITY DEFINER function review

**Date:** 7 December 2026  
**Project:** `xgtqeoeuxlvqwyqyolki`  
**Scope:** Read-only review of seven live public functions highlighted by the current Supabase security lint. No SQL, grants, Auth settings, or production data were changed.

## Executive result

Supabase currently reports 17 `SECURITY DEFINER` functions callable by the `authenticated` role. This is a warning requiring review, not proof of a vulnerability. A `SECURITY DEFINER` function runs with its owner's privileges, so the important questions are whether the caller is authenticated, whether ownership/participant/admin authorization is checked inside the function, whether the search path is fixed, and whether the function performs only the intended state transition.

Seven functions were inspected directly using `pg_get_functiondef`. All seven are owned by `postgres`, use `SECURITY DEFINER`, and set an empty `search_path`.

## Sampled function findings

| Function | Live guard observed | Assessment |
|---|---|---|
| `admin_review_trip_safety_report` | Requires non-null `auth.uid()` and a matching `admin_users.user_id`; validates status and note length. | Admin check present. Retain admin-only access; test unauthorized and authorized paths. |
| `admin_set_driver_verification` | Requires signed-in admin membership; validates status; when approving, requires approved identity, licence, registration, insurance documents and at least one registered vehicle. | Admin check present. It does not itself require a separate approved-vehicle review state because the current vehicle model has no such state. |
| `admin_set_service_city_active` | Requires signed-in admin membership; validates city and country; disabling a city takes its drivers offline. | Admin check present. Verify city/state normalization and operational consequences in tests. |
| `customer_accept_driver_offer` | Requires signed-in caller; locks booking and driver; checks booking belongs to caller, is pending/unassigned, driver is approved/available and city is active/matching, then accepts only a pending offer and snapshots its fare. | Strong ownership and state-transition checks observed. It does not check a separate vehicle approval status. |
| `driver_set_availability` | Requires signed-in caller; when going online requires approved driver, a vehicle row, valid vehicle arrangement and active matching service city; updates only the caller's driver row. | Caller scoping observed. It does not require a separately approved vehicle. |
| `driver_update_trip_status` | Requires signed-in caller; locks booking; requires booking assigned to caller and enforces accepted → arrived → in_progress → completed progression. | Assigned-driver and lifecycle checks observed. Exercise race and duplicate transition cases. |
| `submit_trip_safety_report` | Requires signed-in caller; validates category and description; permits only booking customer or assigned driver to report the other participant. | Participant authorization observed. Test null/unassigned driver and nonparticipant attempts. |

## Confirmed design gap to prioritize

The separate vehicle-approval gap remains material. The current live `vehicles` model does not provide a dedicated pending/approved/rejected vehicle lifecycle. Consequently:
- `admin_set_driver_verification` checks for a vehicle record, not a vehicle approval record.
- `driver_set_availability(true)` checks for a vehicle record, not a vehicle approval record.
- `customer_accept_driver_offer` checks driver approval and availability, but not approval of the assigned vehicle.

This is consistent with the previously recorded vehicle-approval audit and design. It is not fixed by changing function EXECUTE grants. The correct future remediation is a coordinated, tested schema + policy + RPC + frontend change, after migration provenance and backup/restore are resolved.

## Other current linter findings

The latest Supabase issue snapshot also reports:
- Leaked-password protection disabled (Auth warning).
- Four tables with multiple permissive SELECT policies: `admin_users`, `driver_verification_documents`, `trip_reviews`, and `trip_safety_reports`.

Multiple permissive policies are generally OR-combined. Do not delete or merge them blindly: the listed policies intentionally cover distinct admin, owner, reviewer, or reviewee audiences. Any consolidation must preserve exact semantics and be regression-tested. Leaked-password protection is an Auth configuration task, not a SQL grant fix; confirm plan availability and test sign-in/password flows before changing it.

## Safe next actions

1. Recover authoritative migration SQL for all 39 live migration-history entries.
2. Produce and restore-test a complete database + Storage backup.
3. Design vehicle approval as one coordinated change, including re-review on material vehicle changes.
4. Build regression tests for every function above: unauthenticated, wrong owner, nonparticipant, non-admin, valid caller, duplicate request, and concurrent request.
5. Revisit each SECURITY DEFINER function individually. Revoke EXECUTE only where the intended caller set proves it is unnecessary; do not blanket-revoke the 17 functions.
6. Revisit the four multiple-permissive-policy findings only with equivalent-policy tests.

## Verification boundary

This was a source-definition inspection and current linter snapshot, not an exploit test, end-to-end test, or proof of complete authorization correctness. No production changes were made. TIMOVO remains **NO-GO for public launch and production schema changes** until the documented critical launch gates are passed.
