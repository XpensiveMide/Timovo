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


## Complete first-pass review of the 18 flagged RPCs

All 18 functions were inspected in the live database. Every function has a fixed empty `search_path` (or `pg_catalog`), anonymous execution is denied, and authenticated execution is granted. The following is a code-level review, not a substitute for authenticated runtime tests.

| Function | First-pass authorization / data review |
|---|---|
| `admin_get_driver_recruitment_contact` | Requires a signed-in user in `admin_users`; returns only applicant name and phone for the requested driver. Sensitive contact lookup remains admin-only. |
| `admin_review_trip_safety_report` | Requires admin allow-list membership; validates decision and note length; updates report and notifies reporter. Add an explicit NULL status rejection as defensive input validation. |
| `admin_set_driver_verification` | Requires admin allow-list membership; only approved/rejected outcomes. Live version still requires vehicle registration and insurance as driver-level docs; branch separates driver licence/identity from per-vehicle evidence. Add explicit NULL status rejection. |
| `admin_set_service_city_active` | Requires admin allow-list membership; rejects null city/status; restricts updates to Nigerian areas; deactivation takes drivers in that area offline. |
| `customer_accept_driver_offer` | Requires signed-in booking owner; locks booking, driver and offer; checks pending state, driver approval/availability and active service area. Live version does not bind the accepted booking to the exact vehicle or re-check vehicle evidence; branch migration addresses this. |
| `customer_cancel_assigned_booking` | Requires booking ownership; only accepted/arrived assigned trips; requires a 5–300 character reason. |
| `customer_cancel_pending_booking` | Requires booking ownership; only unassigned pending bookings; requires a 5–300 character reason. |
| `customer_get_assigned_driver_details` | Requires the booking's customer and an active assigned trip; returns driver contact and vehicle details. Live query chooses the latest vehicle rather than a booking-bound vehicle; branch vehicle binding addresses this. |
| `driver_cancel_assigned_booking` | Requires the assigned driver; only accepted/arrived trips; requires a 5–300 character reason. |
| `driver_set_availability` | Updates only the caller's driver row and checks approval, a registered vehicle, declared arrangement and active service area. Live version does not require current approved licence and vehicle evidence; branch expiry/readiness controls address this. Add explicit NULL availability rejection. |
| `driver_set_service_area` | Updates only the caller's driver row; validates against the Nigerian service-area directory and takes the driver offline after a location change. Inactive towns remain selectable for recruitment but cannot satisfy online availability. |
| `driver_set_vehicle_arrangement` | Updates only the caller's driver row and restricts values to the known arrangement enum. Add explicit NULL rejection for clearer failure behavior. |
| `driver_update_trip_status` | Requires the assigned driver, rejects NULL/invalid status, locks booking and enforces accepted → arrived → in_progress → completed transitions. This NULL guard is already live. |
| `get_my_trip_rating_summary` | Requires sign-in and returns only the caller's own rating aggregate. |
| `get_trip_counterpart_profile` | Requires a participant in an assigned/completed trip; returns limited profile fields and rating aggregate, not arbitrary profile lookup. |
| `get_trip_counterpart_reputation` | Requires a participant in an assigned/completed trip; returns only the counterpart's aggregate rating. |
| `submit_trip_review` | Requires a passenger or assigned driver on a completed trip; validates rating/comment and relies on a uniqueness constraint to prevent duplicate reviews. |
| `submit_trip_safety_report` | Requires a passenger or assigned driver on the booking; validates category and description length; reporter and reported party are derived from the booking, not supplied by the caller. |

### First-pass conclusion and remaining hardening
- No anonymous callable SECURITY DEFINER function was found among these 18.
- No reason was found to revoke authenticated execution wholesale: these functions are intended authenticated application RPCs, and their bodies contain ownership, participant or administrator checks.
- The main material live gaps remain exact vehicle binding/document expiry and online readiness enforcement, already recorded above.
- Defensive NULL checks should be added to the remaining status/boolean/enum inputs noted in the table. These are input-hardening items, not evidence of an authentication bypass.
- The function bodies were reviewed statically. Negative tests with separate passenger, driver, non-admin and admin accounts remain outstanding because there is no isolated staging project.

## Authentication controls — plan and operator actions

- Supabase's current documentation states leaked-password protection is available on Pro plan and above. The live Auth advisor currently reports it disabled. Project plan details were not exposed by the connected project metadata, so plan eligibility was not inferred and no upgrade was initiated.
- If the TIMOVO project is on Pro or above, the project owner should open Supabase Dashboard → Authentication → Settings / Password Security and enable leaked-password protection. If the project is on Free, this specific feature requires a plan upgrade; do not assume a SQL change can enable it.
- Supabase dashboard-account MFA and MFA for TIMOVO end-user/admin accounts are separate controls. Enable TOTP MFA on the Supabase account used to administer the project under Account → Security. Store a backup authenticator factor securely before signing out.
- For TIMOVO app administrators, project Auth must support factor enrollment and challenge/verification, and admin authorization must require JWT assurance level `aal2` on privileged actions. Merely enrolling a factor or showing a dashboard checklist does not enforce MFA. No project-level MFA enforcement was changed during this audit.
- Organization-wide MFA enforcement is a separate Supabase organization feature and may require a paid plan; enabling it without checking all organization members could lock out administrators. No organization setting was changed.
- Official references: [Supabase password security](https://supabase.com/docs/guides/auth/password-security), [Supabase project MFA](https://supabase.com/docs/guides/auth/auth-mfa), [Supabase account MFA](https://supabase.com/docs/guides/platform/multi-factor-authentication).


### Confirmed subscription eligibility and account MFA
- The connected Supabase organization reports plan `free`. Supabase's current documentation says leaked-password protection is available on Pro and above, so the current organization plan does not meet the documented eligibility. No upgrade was requested or made.
- Supabase account-level TOTP MFA can be enabled separately in the account's Security settings. This protects access to the Supabase dashboard; it does not automatically enforce MFA for TIMOVO customers or admins.
- Organization-wide MFA enforcement is not available on the current Free plan according to Supabase documentation.
- A dedicated phone-friendly operator guide was added at `docs/ADMIN_MFA_SETUP.md`.
- TIMOVO project-level admin MFA remains a development task: add TOTP enrollment/challenge/verification and enforce `aal2` in all admin RPCs and admin-only RLS policies. Do not mark it enabled until negative tests prove an `aal1` admin session is denied.


## Follow-up production permission review — 12 December 2026

A fresh read-only catalog and Supabase security-advisor check supersedes the earlier 18-function count above:

- The current advisor reports **22 authenticated-executable SECURITY DEFINER functions** in the exposed `public` schema.
- Catalog count: 45 SECURITY DEFINER functions in `public`; 22 are executable by `authenticated`; **zero are executable by `anon`**.
- All 45 catalogued SECURITY DEFINER functions have a function-level `search_path` setting. The reviewed settings use either an empty search path or `pg_catalog`.
- Six of the 22 authenticated-callable functions invoke `public.assert_admin_mfa()`. That helper rejects a missing user or JWT assurance level other than `aal2`, and checks membership in `public.admin_users`. The administrator review/contact/service-area RPCs inspected in this pass call that helper before performing privileged work.
- The other authenticated-callable functions are application RPC entry points for passenger, driver and trip workflows. They are not safe merely because they are callable: their ownership, participant, role and state-transition checks remain essential. Preserve their intended authenticated grants unless a replacement authorization path is implemented and regression-tested.
- The warning is therefore a least-privilege review item, not proof of an exploit. No blanket revoke, function rewrite, production setting change or data modification was performed.

### Current remediation decision

1. Do not revoke authenticated execution wholesale. It would disable legitimate customer/driver RPC workflows.
2. Keep administrator functions behind both the `admin_users` allow-list and `aal2` check; continue to test that an `aal1` admin session is denied.
3. Continue function-by-function review of the non-admin RPCs, especially booking ownership, participant checks, privacy returned by profile/detail functions, and state transitions.
4. The Auth advisor still reports leaked-password protection disabled. The connected organization is on the Free plan, and the documented feature requires Pro or above. This is an owner-approved plan/configuration decision; no upgrade or Auth setting was changed.
5. Production remains unreleased for the branch vehicle-verification upgrade until the live/branch schema and exact vehicle-binding differences are reconciled and exercised in a separate staging environment.


## Complete definition review of the 22 authenticated-callable SECURITY DEFINER RPCs — 12 December 2026

A fresh read-only query retrieved the complete definitions for all 22 public SECURITY DEFINER functions executable by the `authenticated` role. The following is a code-level review of the authorization conditions visible in those definitions, not a penetration test and not a substitute for live role/JWT integration tests.

### Six administrator-only functions

- `admin_get_driver_recruitment_contact`: calls `assert_admin_mfa()`, then checks the admin allow-list before returning a driver's name and phone.
- `admin_review_trip_safety_report`: calls the MFA helper and checks admin membership before changing report status and notifying the reporter.
- `admin_review_vehicle`: MFA + admin allow-list; validates decision, locks driver and vehicle, prevents rejecting a vehicle used by an active trip, and requires complete vehicle details/current documents before approval.
- `admin_review_vehicle_document`: MFA + admin allow-list; validates review decision/expiry, locks the driver and exact owned vehicle, prevents rejecting required safety documents during an active trip, and removes approval/availability after a required document is rejected.
- `admin_set_driver_verification`: MFA + admin allow-list; locks the driver and requires approved identity plus current approved licence before approval.
- `admin_set_service_city_active`: MFA + admin allow-list; only updates a Nigerian service area and takes drivers in a deactivated area offline.

### Sixteen passenger, driver, privacy, and account functions

- Passenger booking controls: `customer_accept_driver_offer`, `customer_cancel_assigned_booking`, and `customer_cancel_pending_booking` check the signed-in passenger against the booking owner and enforce pending/assigned state, driver/vehicle eligibility, and allowed cancellation stage.
- Passenger-only information: `customer_get_assigned_driver_details` and `customer_get_driver_offer_summary` require booking ownership and an active assigned trip or a pending offer, respectively. The assigned-details RPC returns driver phone only to the owning passenger for an active trip; legacy vehicle records are explicitly marked unverified.
- Driver controls: `driver_cancel_assigned_booking`, `driver_set_availability`, `driver_set_service_area`, `driver_set_vehicle_arrangement`, and `driver_update_trip_status` operate on `auth.uid()` or a booking assigned to that user. Availability requires approved driver status, current licence, no active trip, an active service area, and an approved vehicle with current documents. Trip updates enforce assigned-driver identity and strict status progression.
- Participant-only reputation/privacy: `get_trip_counterpart_profile` and `get_trip_counterpart_reputation` require the caller to be one of the booking's passenger/driver participants and the trip to be in an eligible state. `get_my_trip_rating_summary` returns only the caller's own review summary.
- Completed-trip actions: `submit_trip_review` requires a completed trip and passenger/assigned-driver participation, validates the rating/comment, and relies on a uniqueness constraint to prevent duplicate reviews. `submit_trip_safety_report` requires booking participation and validates report category/description.
- Account preference: `timovo_set_marketing_consent` updates only the consent row belonging to `auth.uid()`.

### Review conclusion and remaining controls

- All 22 definitions have a function-level `search_path`; the catalog query confirmed zero EXECUTE privilege for `anon`.
- The six administrator RPCs explicitly call the MFA helper and check admin membership. The helper requires JWT assurance `aal2` and membership in `public.admin_users`.
- The remaining 16 definitions contain caller/booking ownership, participant, driver identity, state, or own-account checks as described above. This is encouraging evidence for least-privilege intent, but it does not establish that every edge case is safe under concurrency or every UI path is correct.
- Retain the advisor warnings as open review items until role-specific tests and independent security review are completed. Do not suppress the warnings by blanket revocation: the 16 application RPCs are intended authenticated workflows.
- No production grants, function bodies, settings, rows, or policies were modified by this review.
