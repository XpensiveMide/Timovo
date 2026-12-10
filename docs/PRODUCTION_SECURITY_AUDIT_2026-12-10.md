# TIMOVO production security audit — 10 December 2026

This report records a read-only inspection of the live Supabase project. It does not change production.

## Confirmed finding: leaked-password protection disabled

Supabase Auth's security advisor reports `auth_leaked_password_protection` as a warning. Supabase Auth is not currently blocking passwords found in known breach datasets. Enable this in the Supabase Auth password/security settings after checking the current project setting and testing the signup/password-change flows.

Documentation: https://supabase.com/docs/guides/auth/password-security#password-strength-and-leaked-password-protection

## Confirmed finding: SECURITY DEFINER RPC review

The security advisor reports 18 functions in the exposed `public` schema that are executable by the `authenticated` role and use `SECURITY DEFINER`. This is not proof that all 18 are exploitable: these functions exist to perform privileged operations and many contain explicit `auth.uid()`, ownership, participant or administrator checks. Anonymous execution was denied for all reviewed SECURITY DEFINER functions.

All reviewed SECURITY DEFINER functions had an empty or `pg_catalog` search_path. Each must nevertheless be reviewed for authorization and data minimization. Do not blanket-revoke authenticated execution: that would break legitimate booking, trip, safety, and admin flows. Keep each function callable only by the roles and users its contract requires.

The 18 flagged functions:
- admin_get_driver_recruitment_contact
- admin_review_trip_safety_report
- admin_set_driver_verification
- admin_set_service_city_active
- customer_accept_driver_offer
- customer_cancel_assigned_booking
- customer_cancel_pending_booking
- customer_get_assigned_driver_details
- driver_cancel_assigned_booking
- driver_set_availability
- driver_set_service_area
- driver_set_vehicle_arrangement
- driver_update_trip_status
- get_my_trip_rating_summary
- get_trip_counterpart_profile
- get_trip_counterpart_reputation
- submit_trip_review
- submit_trip_safety_report

## Important production/branch mismatch: driver approval

The live `public.admin_set_driver_verification` currently requires four driver-level documents (identity, driver's licence, vehicle registration and insurance) and at least one vehicle. The development branch contains a newer separation of driver identity/licence approval from per-vehicle registration/insurance review. That branch migration has not been applied to production. Do not apply it as part of this read-only audit; it needs its own reviewed rollout and regression test.

## Other security controls not verified by this read-only SQL audit

- MFA enforcement for every administrator.
- Authentication rate limits and suspicious-login alerting.
- Full RLS coverage and correctness for every exposed table/view.
- Storage bucket policies and signed-URL lifecycle tests.
- Recovery, backup restoration, and incident response.
- Netlify site's actual environment secrets (the connected project lookup did not identify the TIMOVO site).

## Next safe steps

1. Enable leaked-password protection in Supabase Auth and test password signup/change/reset flows.
2. Enforce MFA for administrator accounts and verify recovery methods.
3. Review the 18 RPCs individually; preserve authenticated grants where the function is designed for signed-in customers/drivers/admins and keep the internal authorization checks.
4. Audit every public table, view and storage bucket for RLS/least privilege.
5. Configure security event alerting and rate limits.
6. Set up an isolated staging project before any production schema/function rollout or AI backend deployment.

## AI security assistant

The AI assistant remains disabled until a protected server endpoint is deployed and a server-side `OPENAI_API_KEY` is configured. The key must never be included in frontend source, public build variables, browser storage, or client-visible logs. The assistant must remain read-only and must not execute SQL or administrative actions.

## Additional read-only checks completed

### Public tables and row-level security
- All 16 public tables returned by the live catalog check had RLS enabled.
- Only `service_cities` had direct anonymous table access, through its public SELECT policy. This is expected for the public service-area directory; no anonymous write policy was found.
- Other checked public tables had no anonymous table-level SELECT/INSERT/UPDATE/DELETE privileges.
- RLS being enabled is not proof that every policy is correct. Authenticated policies still require per-operation and per-role tests.

### Storage buckets
- `driver-documents` is private. Storage policies permit authenticated applicants to upload and read objects in their own user-ID folder, and allow admins to read driver documents. No authenticated update/delete policy was present for this bucket in the policy listing.
- `profile-photos` is public by design and restricted to JPEG, PNG and WebP with a 5 MiB upload limit. Anyone can read profile photos; users can upload/update/delete only within their own user-ID folder.
- The private `driver-documents` bucket currently has no configured file-size limit and no MIME-type allow-list. This increases storage-abuse and unsafe-file-upload risk. Add limits only after confirming all legitimate document formats and existing client upload constraints; then test existing document upload flows. No bucket settings were changed in this audit.

### Views
- The public schema catalog query returned no ordinary views. This check does not include materialized views or objects outside the public schema.

### Scope limits
- SQL catalog checks cannot prove that authentication flows, object downloads, admin sessions, or application authorization behave correctly at runtime. Authenticated end-to-end tests still require a safe staging environment.


## Follow-up review — storage enforcement and privileged RPCs

### Document upload limits prepared for the next release
- The current driver and vehicle document forms already restrict the browser upload to PDF, JPEG or PNG and 10 MiB. This is client-side validation and can be bypassed by a modified client.
- The live private `driver-documents` bucket has no server-side file-size limit or MIME-type allow-list.
- The live project does not yet contain the `vehicle-documents` bucket; it is created by the unmerged vehicle-verification foundation migration.
- Added branch migration `202612100012_storage_upload_restrictions.sql` to set both private buckets to a 10 MiB limit and allow only `application/pdf`, `image/jpeg`, and `image/png`. It fails closed if both private buckets are not present with the expected settings.
- This migration has **not** been applied to production. It must be tested after the vehicle bucket migration in an isolated staging environment and then included in an explicitly approved release.

### Individual SECURITY DEFINER review — first pass
- Checked execute grants for all 18 flagged public SECURITY DEFINER functions: anonymous execution is denied; authenticated execution is granted. This is expected for signed-in customer, driver, and administrator RPCs, but the grant alone is not the authorization control.
- Reviewed the definitions of the administrator review/approval/location RPCs and selected booking, cancellation, profile, vehicle-arrangement, and trip-review RPCs. They use an empty search path and explicit signed-in, admin allow-list, row-ownership, or trip-participant checks where applicable.
- `customer_accept_driver_offer` in the live database still does not bind the accepted booking to a specific approved vehicle or re-check current vehicle documents. The newer branch implementation is designed to address this, but its migrations are not live.
- `customer_get_assigned_driver_details` in the live database still selects the driver's most recently created vehicle rather than a vehicle ID bound to the booking. This can display a different vehicle from the one used for the accepted offer.
- The live `driver_set_availability` RPC checks driver approval, an active service area, a vehicle row and a declared vehicle arrangement, but does not require a current approved driver's licence or current approved vehicle documents before setting the driver online. The branch vehicle-readiness checks and vehicle-verification migration are intended to close this gap; they remain unapplied.
- These live/branch differences remain release blockers for the vehicle-verification upgrade. Do not blanket-revoke authenticated execution from these RPCs; doing so would break legitimate signed-in workflows.
- No live function grants, function definitions, storage settings, or production data were changed during this follow-up review.
