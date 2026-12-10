# TIMOVO Supabase Security Warning and RPC Review — 2026-12-09

## Scope and method
Read-only inspection of hosted Supabase project `xgtqeoeuxlvqwyqyolki`. Queried the current security issue scan, all `SECURITY DEFINER` functions in `public`, effective EXECUTE privileges for `anon` and `authenticated`, fixed function search paths, and all overlapping permissive SELECT policies in the affected tables. No SQL, Auth setting, policy, function, deployment, or secret was changed.

## Current security scan
- Security checks completed; the critical-severity query returned **no critical findings**.
- Warning: leaked-password protection is disabled. This is a real hardening gap, not evidence of an account compromise. Enabling it is an Auth configuration change and was not made.
- Warning: 17 public-schema `SECURITY DEFINER` functions are executable by authenticated users. This is a linter warning about privileged callable functions; it must be judged by each function's internal authorization.
- Warning: multiple permissive policies exist on four tables. Policy overlap is not automatically an access-control vulnerability because PostgreSQL combines permissive policies with OR.

## SECURITY DEFINER RPC review
All 17 authenticated-callable functions were inspected. Findings:
- All 17 require a non-null `auth.uid()` before the relevant user operation.
- All 17 have an explicit fixed `search_path` setting (the reviewed public RPCs use an empty search path).
- Effective EXECUTE checks show **anon=false for every reviewed function**. Authenticated EXECUTE is true by design for these RPC endpoints.
- The three admin RPCs — `admin_review_trip_safety_report`, `admin_set_driver_verification`, and `admin_set_service_city_active` — additionally check membership in `public.admin_users` against the caller's `auth.uid()`.
- Customer/driver RPCs reviewed include offer acceptance, customer and driver cancellation, assigned-driver details, driver availability, service-area and vehicle-arrangement updates, trip-status updates, own rating summary, trip-counterpart profile/reputation, trip review submission, and trip safety-report submission. Their bodies perform owner/participant checks before reading or changing the associated records.
- No blanket EXECUTE revocation is recommended: several functions are active application workflows. Revoke or convert functions only after confirming every frontend and backend caller and testing in an isolated environment.

### Follow-up items found during function review
1. `customer_get_assigned_driver_details` still returns the driver's most recently created vehicle rather than a vehicle attached to the booking. This is an identity/booking-integrity gap already documented in the vehicle workflow reviews.
2. `driver_update_trip_status` still allows the assigned driver to move from `arrived` to `in_progress` without a booking-bound vehicle and passenger approval check. This is a known trip-safety gate gap; do not patch independently of the integrated migration.
3. `driver_set_service_area` validates that a Nigerian state/city exists but does not require the city to be active. The later availability/offer/acceptance checks enforce active-area eligibility, so this is not by itself evidence that a driver can receive trips in an inactive area. Consider aligning the validation predicate in a coordinated service-area change.
4. The three admin RPCs use explicit database membership checks. Continue protecting `admin_users` membership through tightly controlled administration; never rely on user-editable profile metadata for admin authorization.

## Multiple permissive SELECT policies
- `admin_users`: two policies have the **same** predicate, `user_id = auth.uid()`. This is redundant policy duplication, not a demonstrated broader-access path. Consolidation is a cleanup candidate after caller/policy inventory.
- `driver_verification_documents`: admin-read and owner-read predicates are distinct and represent intended union of access.
- `trip_reviews`: admin-read, reviewee-read, and reviewer-read predicates are distinct and represent intended access for the parties and administrators.
- `trip_safety_reports`: admin-read and reporter-read predicates are distinct and represent intended access.
- The current inspection did not establish an unauthorized row disclosure from these overlaps. Avoid deleting policies simply to silence the linter; first confirm the intended access matrix and regression-test it.

## Recommended order
1. Preserve a complete recoverable backup and prove restore before schema/security changes.
2. In a separate isolated environment, regression-test the 17 RPCs as anon, ordinary authenticated user, record owner, trip counterpart, and administrator as applicable.
3. Consolidate the duplicate `admin_users` SELECT policy only after checking all dependencies.
4. Review the inactive-service-area setter semantics and align it with the canonical active-area predicate.
5. Plan leaked-password protection as a separate Auth hardening change after confirming plan support and user impact; no plan upgrade is authorized or recommended by this review.
6. Implement vehicle binding and passenger approval as one coordinated booking/trip lifecycle migration, not as a one-off function edit.

## Safety boundary
This was a read-only review. No database schema, data, RLS policy, function, Auth configuration, Storage bucket, Edge Function, API secret, GitHub production branch, or production deployment was changed. All findings describe the state observed on 2026-12-09 and should be rechecked before any later change.
