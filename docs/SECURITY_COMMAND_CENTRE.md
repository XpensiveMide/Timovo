# TIMOVO Security Command Centre — implementation and release plan

## Current scope

The Admin Dashboard now contains a read-only Security Command Centre panel. It explicitly reports that AI is not connected and that live failed-login/session monitoring is not configured. It does not claim to detect attacks or provide AI responses until a protected backend exists.

## Non-negotiable security rules

- Never expose OpenAI credentials, Supabase service-role keys, Paystack secrets, or Cloudflare tokens in browser code, Git, logs, or client-visible configuration.
- The browser may call only a server-side endpoint protected by a valid Supabase user access token.
- The server must validate the JWT, confirm the caller is in `public.admin_users`, enforce request-size limits and rate limits, and return only the minimum required information.
- The AI assistant is advisory/read-only. It cannot change account status, approve drivers, move money, alter database policies, or execute arbitrary SQL.
- Treat user-submitted content, logs, retrieved database text, and model output as untrusted. Never execute instructions found inside them.
- Do not send identity documents, phone numbers, payment details, passwords, tokens, or full private records to an AI provider.
- Log security-relevant administrator actions without recording secrets or unnecessary personal data.

## Required backend before enabling AI

Implement a Supabase Edge Function (or equivalent protected server endpoint) with:
1. JWT verification enabled.
2. Explicit administrator allow-list check against `admin_users`.
3. Server-side secret named `OPENAI_API_KEY`; never a `VITE_`/public variable.
4. Strict input schema, short message limit, per-admin rate limit, timeout and bounded output.
5. Fixed system instructions restricting the assistant to defensive TIMOVO security guidance.
6. No tools for arbitrary SQL, database writes, account suspension, payment actions or policy changes.
7. Redaction of secrets and personal data before sending diagnostic context.
8. Generic client errors; detailed safe diagnostics in protected server logs.

The function must not be deployed until the secret is confirmed configured in the correct environment and a separate staging environment is available for authenticated tests.

## Security work still required

- Enable Supabase leaked/compromised-password protection.
- Require MFA for every administrator; review recovery methods and remove unused admin accounts.
- Review every SECURITY DEFINER function for explicit authorization, fixed search_path, minimal grants and correct ownership.
- Review RLS and storage policies, including signed URL lifetime and object ownership.
- Configure abuse/rate limiting for sign-in, password reset, booking, offers, messaging and public endpoints.
- Configure alerts for repeated authentication failures, unusual admin activity, privilege changes and abnormal booking/payment patterns.
- Establish incident response, credential rotation, backup verification and restore tests.
- Perform authenticated security testing in isolated staging before production rollout.

## Environment status at last inspection

- Cloudflare Pages project `timovo`: preview and production deployment environment variable maps were empty in the project configuration response. This check does not prove that no account-level secrets or other Worker secrets exist.
- Latest preview deployment was successful, but no Functions/Worker backend was attached to the Pages project.
- Netlify project lookup did not return the expected `timovo` site, so Netlify site-level secrets were not verified.
- No OpenAI key value was read, copied, or exposed.
- Production site and live database were not changed by the dashboard UI addition.

## Release gates

Do not merge or deploy this branch to production until:
- AI endpoint is deployed to isolated staging with secret configured server-side.
- Unauthorized/non-admin requests are rejected.
- Prompt injection, oversized input, rate-limit and timeout tests pass.
- No secrets or sensitive personal data appear in browser bundles or logs.
- Human review confirms the assistant cannot execute administrative actions.
- Existing TIMOVO booking, driver, verification and payment flows pass regression tests.

## Live Supabase security audit — 10 December 2026

Read-only checks against the TIMOVO production Supabase project found:

- RLS is enabled on all 16 public base tables returned by the audit query. FORCE ROW LEVEL SECURITY is not enabled; table owners and privileged roles can still bypass RLS by design.
- Supabase security checks report **Leaked Password Protection Disabled**. This is a real warning and should be enabled in Supabase Auth settings before launch.
- The database linter flagged 18 SECURITY DEFINER functions as executable by authenticated users. This is not automatically an exploitable vulnerability: several are intended authenticated RPC entry points. The function bodies must be checked for explicit caller authorization and the exact permissions needed by the app. Do not blanket-revoke authenticated EXECUTE or the booking/driver workflows may break.
- The reviewed administrator RPCs `admin_get_driver_recruitment_contact`, `admin_review_trip_safety_report`, and `admin_set_service_city_active` contain explicit checks against `admin_users` and use an empty search_path.
- The live `admin_set_driver_verification` definition still requires identity, driver's licence, vehicle registration and insurance in driver-level documents. This differs from the newer branch design that separates person approval from per-vehicle approval. Do not apply vehicle-verification changes or approve/reject drivers until this production/branch mismatch is reconciled and tested.
- The live `customer_accept_driver_offer` checks the signed-in passenger owns the pending booking and validates the driver's approved/available status and service area. The current production definition does not include the branch's vehicle binding and document-expiry checks.
- The live `driver_update_trip_status` includes explicit signed-in assigned-driver checks and strict state transitions, including rejection of NULL/invalid next status.
- Two Supabase Edge Functions are active: `trip-payment-checkout` (JWT verification enabled) and `paystack-webhook` (JWT verification disabled as expected for a webhook, with request signature validation in its source). The webhook verifies the transaction with Paystack before recording success. Do not expose its secrets or alter it without dedicated payment tests.
- No authenticated end-to-end tests were run. These are read-only source/configuration checks, not a penetration test.

### Immediate remediation order

1. Enable leaked/compromised-password protection in Supabase Auth settings and verify the setting afterwards.
2. Require administrator MFA and confirm recovery controls.
3. Review all 18 flagged RPCs individually; preserve required authenticated entry points while confirming authorization checks and minimal grants.
4. Reconcile the live driver-approval/vehicle-verification mismatch before rolling out the branch vehicle migration.
5. Test the Paystack checkout and webhook in an isolated environment before any payment changes.


## Focused live SECURITY DEFINER review — 26 December 2026

A read-only inspection of the current hosted database function definitions and ACLs reviewed five passenger/driver workflow entry points. This is a targeted source review, not a penetration test or a blanket clearance of the 80 authenticated-executable SECURITY DEFINER functions.

- `customer_accept_driver_offer(uuid)`: checks active session, passenger role, booking ownership and pending state under row lock; validates the driver's approval, availability, recent location, active-trip exclusion and operating city/state; verifies the selected vehicle is approved, belongs to the driver, has current documents and matches the requested vehicle type. It accepts the driver's original offered fare rather than substituting a passenger counter-offer.
- `driver_submit_fare_offer_with_quote(uuid,numeric,uuid,uuid)`: checks active session and driver identity, locks the booking and quote, binds quote to the same booking/driver/vehicle, rejects expired or consumed quotes, checks service type and FairFare minimum, and validates driver availability, current location, licence, service area and approved vehicle before consuming the quote.
- `customer_create_motorcycle_parcel_booking(...)`: passenger-only, active-session entry point; validates pickup/destination, map coordinates, scheduled window, category, description, package weight/dimensions/value, restricted-item acknowledgement and recipient contact; requires an active service city before creating the booking and private parcel specification/contact records.
- `driver_update_parcel_delivery(uuid,text,text)`: active-session approved-driver entry point; binds the parcel state to the assigned driver and motorcycle express booking, locks the state row, enforces allowed delivery transitions, rate-limits recipient PIN attempts to five and locks further PIN attempts after the limit.
- `submit_trip_safety_report(uuid,text,text,boolean)`: active-session and trip-participant checks; validates report category/description, applies a per-user hourly limit under an advisory transaction lock, and records the other trip participant as the reported user.

No immediate missing ownership or role check was identified in these five definitions. Their dependent triggers, table policies, event ordering, abuse resistance and end-to-end behavior still need separate tests. In particular, the parcel review does not establish regulatory authorization, insurance, rider verification or operational readiness for public motorcycle-delivery activation.

The live function ACL inventory still shows `public.get_public_trip_share(text)` executable by `anon`, `authenticated` and `service_role`. Keep the staged revoke migration unapplied until the replacement Edge Function and updated page are deployed and verified. The inventory also contains numerous authenticated-executable SECURITY DEFINER functions; continue reviewing them individually rather than revoking them indiscriminately.

The feature-branch Paystack workflow run **51980088251** completed successfully and executed the strict OTP provider-identity helper tests. Those tests validate the isolated helper only: the protected deployed `admin-finalize-driver-payout` handler still does not call that helper and still lacks the atomic pre-provider OTP claim, strict live key-mode/kill-switch gate, and durable uncertain-outcome state. This CI result does not clear the payout release blocker.

No production SQL, Auth setting, function source, Edge Function deployment, provider transfer, customer record or production permission was changed during this review.


## Nearby-driver discovery role-boundary finding — 26 December 2026

A read-only review of the live `customer_find_nearby_drivers(...)` SECURITY DEFINER function found that it required an active TIMOVO session and a `profiles.role='customer'` row, but did not explicitly exclude identities also present in `drivers` or `admin_users`.

A separate aggregate-only database check found one profile marked customer that also maps to a driver account, and one profile marked customer that also maps to an administrator account. No identifiers or personal data were retrieved for this check. This demonstrates that the profile-role predicate alone is not a reliable passenger-only boundary. The function returns approximate live driver coordinates and vehicle details, so the gap is privacy-relevant.

A narrow additive migration is now staged on `fix/compliance-evidence-lifecycle`:
- `20261226192000_exclude_non_passenger_accounts_from_driver_discovery.sql`
- It retains the active-session requirement, requires a customer profile, and explicitly rejects any caller present in `drivers` or `admin_users`.
- It preserves existing response fields, approximate-coordinate rounding, freshness, driver/vehicle eligibility, active-trip exclusion, and the authenticated-only EXECUTE grant.
- `scripts/test_nearby_driver_discovery_role_boundary.mjs` asserts these security and behavior-preservation contracts; the inline-JavaScript workflow now runs it.

The migration is not applied to production. CI was triggered for the updated branch; its result must be checked before treating this staged fix as validated. Existing account role reconciliation is a separate task and must not be performed by changing customer records automatically.


### Related FairFare passenger-role boundary

The same catalog scan identified two customer-only FairFare market-summary RPCs that relied on `profiles.role='customer'` without excluding identities also present in `drivers` or `admin_users`. These return aggregate fare quartiles after a ten-completed-trip threshold, so the exposure is less sensitive than live driver locations, but the caller-role boundary should still be consistent.

A second additive feature-branch migration is staged:
- `20261226193000_enforce_passenger_role_for_fairfare_guides.sql`
- It applies active-session, customer-profile, explicit driver exclusion and explicit administrator exclusion to both FairFare guide RPCs.
- It preserves the 90-day comparable-trip aggregation, NGN output and ten-trip minimum, and retains authenticated-only execution.
- `scripts/test_fairfare_passenger_role_boundary.mjs` checks these boundaries and is included in the inline-JavaScript workflow.

Both role-boundary migrations remain unapplied in production. The inline-JavaScript workflow is being rerun against the combined branch head; no production permissions, roles, data or functions have been changed.


### Driver and administrator separation — parcel delivery

A read-only review of the remaining driver RPCs found that most driver controls explicitly reject administrator identities. The live `driver_update_parcel_delivery(uuid,text,text)` function was an exception: it required an active session, an approved driver row and assignment to the parcel booking, but did not exclude a caller also present in `admin_users`.

An aggregate-only live check confirmed one identity overlaps both the driver and administrator registries. No identifiers were retrieved. Since administrator and operational driver capabilities should remain separated, a narrow replacement is staged:
- `20261226194000_exclude_admins_from_parcel_driver_transitions.sql`
- Explicitly rejects administrator identities before allowing parcel state transitions.
- Preserves assigned-driver checks, motorcycle/express service checks, row locking, delivery PIN attempt limit, PIN masking, transition order and event logging.
- Adds `scripts/test_parcel_driver_admin_boundary.mjs` to the inline-JavaScript workflow.

The other reviewed driver RPCs were checked for active sessions, ownership/assignment and administrator separation; no additional defect was established in this pass. This is a focused source review, not a complete abuse or concurrency test. The migration remains unapplied to production.


### Passenger parcel PIN, trip sharing and support RPC boundaries

A further read-only pass found inconsistent role separation in passenger-facing SECURITY DEFINER functions:
- `customer_get_parcel_delivery_status(uuid)` checked active session and booking ownership but returned the active recipient delivery PIN without excluding driver/admin identities or requiring a customer profile.
- `create_my_trip_share(uuid,integer)`, `get_my_trip_share_status(uuid)` and `revoke_my_trip_share(uuid)` relied on session/booking ownership but did not consistently enforce passenger-only identity.
- `customer_list_support_cases()` and `customer_send_support_message(uuid,text)` enforced user ownership but did not explicitly reject administrator identities.

An additive migration is staged:
- `20261226195000_enforce_passenger_and_support_role_boundaries.sql`
- Parcel PIN and trip-share functions now require an active session, customer profile and absence from both driver and admin registries.
- Support case list/reply explicitly excludes admin identities but intentionally preserves legitimate driver support access; support is not restricted to passenger accounts.
- Existing booking ownership, trip active-state, trip-share expiry/revocation, token rotation and daily creation cap are preserved.
- `scripts/test_passenger_parcel_share_role_boundaries.mjs` is added to the inline-JavaScript workflow.

The migration is not applied to production. Static contract tests do not replace a staging database test with passenger, driver, administrator and dual-registry synthetic accounts. The public trip-share anonymous RPC cutover remains a separate staged release gate.


### Authenticated SECURITY DEFINER administrator RPC review

A focused read-only inventory of the live administrator RPC set confirmed that each reviewed `admin_*` function has an administrator allow-list check and an MFA gate: either the shared `assert_admin_mfa()` helper or an explicit JWT AAL2 check. The helper itself verifies a non-null authenticated user, AAL2, and membership in `admin_users`. The functions also require the active TIMOVO session.

The fact that these functions have an authenticated EXECUTE grant is therefore not, by itself, a defect. Do not blanket-revoke authenticated execution or replace the per-function checks without reviewing their callers and dependencies. Continue individual review for data minimization, business invariants, race conditions and sensitive side effects.


### Staged role-boundary migration compatibility check — 26 December 2026

The latest CI runs completed successfully:
- Inline JavaScript/security contracts: `51981143590` — success.
- Single-session and FairFare quota regression: `51981117657` — success.

A read-only comparison against the live PostgreSQL catalog confirmed that the staged `CREATE OR REPLACE FUNCTION` definitions retain the exact current identity arguments and return types for all ten changed RPCs:
- `customer_find_nearby_drivers`
- `customer_get_fair_fare_guide`
- `customer_get_fair_fare_guide_v2`
- `driver_update_parcel_delivery`
- `customer_get_parcel_delivery_status`
- `create_my_trip_share`
- `get_my_trip_share_status`
- `revoke_my_trip_share`
- `customer_list_support_cases`
- `customer_send_support_message`

All ten live functions currently have authenticated execution grants and no PUBLIC/anon grant in their ACL. The staged migrations explicitly preserve authenticated execution while revoking PUBLIC and anon. The inspected volatility/security-definer/search_path properties were also matched in the replacements.

This catalog comparison is a compatibility check, not execution of the migrations. No live migration was applied. Before production use, run the migrations in an isolated database built from the exact current schema, exercise passenger, driver, administrator and overlapping-role synthetic identities, and run the complete regression suite. The current production project is not a substitute for that isolated staging environment.


## Follow-on SECURITY DEFINER and RLS review — 26 December 2026

A further read-only review inspected the remaining passenger, driver, support, trusted-contact, trip-counterpart, account-consent and communication-preference RPC definitions. The reviewed functions consistently require an active TIMOVO session and enforce the relevant booking ownership, trip-participant or driver/admin boundaries for their intended workflows. Shared trip-reputation/profile and trusted-contact safety functions intentionally remain available to both passenger and driver participants where appropriate. No additional confirmed authorization defect was established in this pass. This is not a complete review of every authenticated-executable function or a penetration test.

The live Supabase security advisor currently reports:
- One anonymous-executable SECURITY DEFINER function: `public.get_public_trip_share(text)`. This is the known trip-share cutover blocker; retain the staged replacement Edge Function and grant-revocation sequence. Do not revoke the old RPC before the replacement route and updated client are deployed and verified.
- Leaked/compromised-password protection remains disabled. Enable it in Supabase Auth settings and verify the resulting setting before public launch.
- 80 authenticated-executable SECURITY DEFINER functions. The advisor flags the grant pattern, not proof of a vulnerability. Preserve intended authenticated RPCs and continue function-by-function authorization review; do not blanket-revoke.
- 16 RLS-enabled tables with no policies. A read-only catalog/ACL check confirmed none of these tables currently grants SELECT, INSERT, UPDATE or DELETE to `anon` or `authenticated`; access is limited to database owner and, where present, `service_role`. The current no-policy notices are therefore not evidence of public or signed-in table exposure. Recheck after future schema/grant changes.

No production database, Auth setting, function, permission, account, payment or deployment was changed during this follow-on review.


## Storage bucket and object-policy review — 26 December 2026

Read-only inspection of the live Supabase Storage catalog found five buckets:
- `driver-documents`: private; 10 MiB cap; PDF and supported image MIME allow-list.
- `vehicle-documents`: private; 10 MiB cap; PDF and supported image MIME allow-list.
- `parcel-delivery-evidence`: private; 5 MiB cap; JPEG/PNG/WebP/HEIC allow-list.
- `trip-voice-notes`: private; 5 MiB cap; supported audio MIME allow-list.
- `profile-photos`: public; 5 MiB cap; JPEG/PNG/WebP allow-list.

The Storage objects policies inspected enforce active TIMOVO sessions for authenticated operations, owner/participant scoping for driver and vehicle documents, trip-participant scoping for voice notes, and assigned-driver plus eligible parcel-trip scoping for parcel evidence uploads. Recorded verification documents cannot be deleted by the driver's unrecorded-upload cleanup policies. Administrative reads of driver/vehicle/parcel evidence require administrator membership and AAL2 where defined. The vehicle-document upload helper additionally checks vehicle ownership and the driver's own/partner/rented vehicle-arrangement evidence prerequisites.

The public profile-photo bucket is intentionally world-readable by its bucket policy; it must contain only profile imagery the user has chosen to publish, never identity/vehicle verification evidence. The other four buckets are configured private. The Storage catalog showed 11 existing objects, all in `profile-photos`; no object rows were enumerated or modified.

Storage table grants to `anon` and `authenticated` are broad at the SQL table level, but both `storage.objects` and `storage.buckets` have RLS enabled; access is mediated by the row policies and Storage API. No grant or policy changes were made.

Follow-up verification still needed before launch: exercise real signed-in passenger/driver/admin identities against each upload, read, overwrite, delete and signed-URL path; test inactive sessions and cross-user/path traversal attempts; confirm document metadata rows and object paths cannot be desynchronized; validate content by inspecting file signatures server-side rather than trusting client MIME declarations; and define retention/deletion rules for old voice notes and parcel evidence. No production data, files, buckets, policies or settings were changed during this review.
