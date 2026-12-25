# TIMOVO staging release test plan

This plan is for an isolated Supabase staging project only. Do not run these tests against the live TIMOVO project, the production Paystack account, or real customer/driver accounts.

## Preconditions
- Create or obtain a separate Supabase staging project with no production customer data.
- Configure staging-only Supabase Auth, Storage buckets, Edge Functions, and Paystack test keys.
- Apply migrations to staging in dependency order and verify the resulting schema.
- Use two test users (one passenger, one driver) plus a separate administrator account.
- Use clearly fake vehicle documents and test phone numbers.
- Confirm webhook URL points only to the staging project.

## Separate driver and vehicle approval gates

1. Attempt to approve a driver without an approved identity document; confirm the administrator RPC rejects it.
2. Attempt to approve a driver without a current approved driver's licence; confirm the RPC rejects it, including a licence expiring before the current Africa/Lagos date.
3. Approve a driver with approved identity and current licence but no registered vehicle; confirm the person-level approval can succeed while the driver remains unable to go online.
4. Upload and approve registration and insurance for one vehicle, then attempt vehicle approval with expired insurance, expired registration, or an expired/rejected roadworthiness certificate that has been submitted. Each attempt must be rejected.
5. Confirm vehicle approval succeeds only when required documents are approved/current and the vehicle identity fields are complete.
6. Confirm vehicle approval and driver approval remain separate: approving a driver does not approve a vehicle; approving a vehicle does not bypass the driver's identity/licence gate.
7. Attempt to reject a driver or vehicle assigned to an active trip; confirm the review is blocked until the trip ends.

## Vehicle verification

1. Register a vehicle with complete type, make, model, colour and plate. Confirm it starts as pending.
2. Try to go online with no approved vehicle. The database must reject the request.
3. While a driver has an accepted, arrived, or in-progress trip, call the availability RPC to go online. Confirm it is rejected; after the trip is completed or cancelled, confirm the driver can deliberately go online again if all other eligibility checks pass.
3. Upload registration and insurance documents. Confirm files are private and the driver can see only their own documents.
4. Attempt to read another driver's document metadata and storage object. Both must be denied.
5. As a non-admin driver, attempt to change document review status, reviewer, review note or vehicle verification status. The database must reject each attempt.
6. As an administrator, attempt a direct REST/API update to a vehicle-document review field. Confirm it is denied; then use the admin review RPC and confirm the valid decision succeeds and active-trip protections still apply.
6. As an admin, approve registration and insurance, then approve the vehicle. Confirm the driver can now go online.
7. Reject a mandatory document on an approved vehicle while no trip is active. Confirm the vehicle returns to pending and the driver goes offline.
8. Attempt to reject a mandatory document or vehicle while it is assigned to an active trip. Confirm the database blocks the review.
9. Submit an offer using an unapproved vehicle or a vehicle of the wrong category. Confirm the database rejects it.
10. Submit an offer with an approved matching vehicle, accept it as the passenger, and confirm the booking stores that exact vehicle.
11. Confirm the passenger sees the exact vehicle colour, make, model, type and plate, and sees vehicle verification separately from driver verification.
12. Confirm legacy trips without a bound vehicle remain explicitly marked unverified until completion.


## Scheduled bookings (isolated staging only)

1. Submit an immediate booking without a pickup time. Confirm `scheduled_at` is null and existing immediate driver dispatch still works.
2. Submit a reservation at least one hour and no more than 30 days ahead. Confirm the stored timestamp represents the selected Nigeria West Africa Time (WAT) pickup time.
3. Attempt a reservation less than one hour ahead and one more than 30 days ahead. Confirm the database trigger rejects both.
4. Attempt to submit an active city name paired with the wrong state, or an inactive city in the correct state. Confirm the database trigger rejects both; only an exact active Nigeria state/city pair is accepted.
4. As an eligible driver, query pending bookings directly through the Supabase API while a reservation is more than 30 minutes away. Confirm row-level security does not return that reservation.
5. Confirm a scheduled request remains pending and is not shown in the driver's available-request list while pickup is more than 30 minutes away.
6. Attempt to insert a driver offer directly for a reservation outside the 30-minute dispatch window. Confirm the database trigger rejects it even if a client bypasses the UI.
7. At 30 minutes or less before pickup, confirm an eligible online driver can see the request and submit a fare with an approved matching vehicle.
8. Attempt passenger acceptance before the dispatch window using a previously-created/stale offer. Confirm the acceptance RPC rejects it.
9. Within the dispatch window, accept a valid offer. Confirm the booking stores the exact approved vehicle, the agreed fare, and the driver becomes unavailable for new requests.
10. Confirm the passenger sees the scheduled pickup in WAT in booking history and sees the assigned vehicle details after acceptance.
11. Cancel a pending reservation before driver assignment. Confirm the existing cancellation authorization and notification rules still apply.
12. Confirm immediate bookings, cash trips, Paystack checkout after acceptance, and trip lifecycle transitions remain unchanged.

## Payment reliability (Paystack test mode only)

1. Attempt checkout while signed out, for another user's booking, for a pending booking, and for a completed/cancelled booking. All must be rejected without initializing a transaction.
2. Attempt checkout for an accepted booking with a valid agreed NGN fare. Confirm the server creates one payment attempt and returns a Paystack test checkout URL.
3. Repeat checkout for the same booking. Confirm the existing checkout URL is reused and no second provider transaction is initialized.
4. Send two checkout requests concurrently. Confirm the partial unique index permits at most one open attempt.
5. Simulate an initialization timeout or provider 5xx after the request may have reached Paystack. Confirm the attempt stays open and a second checkout is blocked pending verification.
6. Verify a successful provider transaction with the wrong reference, amount or currency. Confirm it is not recorded as paid.
7. Deliver the same valid signed webhook more than once. Confirm the payment is recorded once and duplicate deliveries are safely acknowledged.
8. Deliver an invalid-signature webhook. Confirm it is rejected.
9. Verify a provider transaction in failed or abandoned state. Confirm it can be closed before a new attempt is allowed.
10. Confirm a successful payment is shown to the passenger and a second charge cannot be initialized for that booking.
11. Confirm cash bookings and trip progression continue to work without Paystack.

## Release gates
- All tests above pass on staging, including concurrency and authorization cases.
- Supabase security advisors are reviewed; leaked-password protection is enabled before public launch.
- Paystack webhook delivery and signature configuration are confirmed using test mode.
- A manual recovery procedure exists for an ambiguous payment whose checkout URL was not saved.
- Driver support, document review, customer support and incident escalation are staffed before activating each service area.
- The owner explicitly approves production migrations and Edge Function deployment after reviewing the staging results.

## Current status
- This is a test plan only. No staging project is currently confirmed.
- The vehicle-verification migration and payment-index migration remain unapplied.
- The updated checkout and webhook sources remain undeployed.
- No real payment or end-to-end staging test has been performed.


## Reminder delivery limitation
- The current database has no `pg_cron` or `pg_net` extension enabled. Scheduled push/email reminders are therefore not implemented by this branch.
- Passenger booking history shows the pickup time and a dispatch-window countdown; passengers and drivers must refresh their booking/request lists to see new offers.
- Do not describe these as automatic reminders. A server-side scheduler and a tested delivery channel are required before promising proactive notifications.


## Passenger driver-offer comparison and privacy

1. As a passenger, create a pending booking and receive pending offers from two approved drivers. Confirm each offer displays its own driver's name, avatar when available, verified-driver status, average rating/count, fare and exact offered vehicle details.
2. Confirm a driver with no completed ratings is labelled "New to TIMOVO · No ratings yet", not shown as zero-star or negatively ranked.
3. Confirm the rating summary includes only completed-trip reviews received by that driver; review comments and phone numbers are never returned.
4. Call `customer_get_driver_offer_summary` while signed out, with another passenger's booking, with a non-offering driver, or after the booking/offer is no longer pending. Every request must be rejected.
5. As another signed-in passenger, attempt to retrieve the first passenger's driver summary. Confirm the RPC returns no profile data.
6. Confirm passengers cannot query arbitrary rows from `profiles` or `trip_reviews` through direct table access; the limited RPC is the only pre-acceptance driver summary path.
7. Confirm a pending offer's vehicle can be read only by its booking's passenger and only while the booking and offer remain pending. Other passengers and unrelated signed-in users must not see it.
8. Confirm acceptance remains disabled for missing or unapproved vehicle details and that fare, driver and vehicle are bound to the same accepted offer.


## Safety-report and driver trip-action failure recovery

1. Submit a valid confidential safety report from both the passenger and assigned-driver accounts. Confirm a report reference is displayed and the report is visible only to the reporter and authorised administrators.
2. Try invalid report descriptions shorter than 10 characters and longer than 2,000 characters; confirm they are blocked before submission.
3. Simulate a network interruption during report submission. Confirm the interface does not claim success, retains the description, and advises checking with support before retrying because the response may be ambiguous.
4. Simulate network interruptions during driver cancellation and trip-status changes (arrived, start, complete). Confirm the controls recover, the dashboard reloads authoritative trip status, and the driver is told to refresh before retrying if the outcome is uncertain.
5. Confirm database transition rules still reject invalid trip-state changes and that only the assigned driver can perform driver-side actions.


## Driver and vehicle document expiry enforcement

1. Upload a driver's licence without an expiry date; confirm the form and database reject it. Upload a licence with a future date and confirm it remains pending until an administrator approves it.
2. Attempt to approve a driver's licence whose expiry date is in the past; confirm the database rejects approval. A document expiring today remains valid through the Nigeria local calendar day. Confirm a driver cannot go online or send offers without a current approved licence.
3. Upload vehicle insurance without a future expiry date; confirm it is rejected. Confirm a vehicle cannot be approved without approved registration and current approved insurance.
4. Upload a roadworthiness certificate with a future expiry date. If a roadworthiness record exists for a vehicle, confirm at least one approved, unexpired roadworthiness certificate is required before that vehicle qualifies.
5. Confirm drivers cannot change expiry dates or review fields after upload. A replacement must be uploaded as a new document.
6. Simulate an expired licence, insurance policy and roadworthiness certificate. Confirm availability, new offers and passenger acceptance are blocked even if the old approval status still says approved.
7. Confirm an active trip can finish if a document expires mid-trip, but the driver cannot accept another trip until current documents are uploaded and approved.
8. Confirm dashboard refresh takes an available driver offline when the driver's licence or all eligible vehicles' required documents are missing, expired or awaiting approval.
9. Confirm all expiry comparisons use the Nigeria local calendar date (Africa/Lagos), including around midnight UTC.
10. Confirm existing approved drivers without a dated current licence are moved to pending/offline during migration and can reapply by uploading a current licence.


11. Confirm driver and admin document lists show an "EXPIRING SOON" warning for documents with 30 days or less remaining, while still allowing the document to qualify through its expiry date. Confirm expired documents are clearly labelled "EXPIRED".


## Document replacement and Nigeria calendar follow-up (10 Dec 2026)
- Driver and vehicle document history now identifies a later submission as a replacement and shows whether that replacement is awaiting review, rejected, or approved. The admin review queues show the same replacement context so reviewers can distinguish a renewal from an original submission.
- Expiry labels, date-input minimums and day-remaining calculations now use the Africa/Lagos calendar, independent of the phone/browser time zone. The printed date is rendered as a calendar date rather than being shifted by the device's local time zone.
- Added staging coverage required before release:
  - Upload a replacement driver's licence after expiry; confirm the old record remains visible, the newest record is marked replacement/pending, no new offers are allowed before approval, and the driver must be re-approved if their account was moved to pending.
  - Reject a driver's licence replacement; confirm the review note is visible and the driver can submit a further replacement without overwriting the rejected record.
  - Replace rejected/expired vehicle insurance; confirm the vehicle remains pending/offline until the replacement is approved and the vehicle itself is re-approved where required.
  - Upload a replacement registration, insurance and roadworthiness certificate; confirm histories remain separate per vehicle and document type.
  - Simulate device time zones ahead of and behind Nigeria, including around midnight; confirm upload minimums, expiry warnings and eligibility use the Africa/Lagos calendar date.
  - Confirm an approved current document remains usable through its printed expiry date and becomes expired only on the next Nigeria calendar date.
- Static source checks only; no isolated Supabase staging environment is available. Do not apply migrations, approve test documents or deploy production functions as a substitute.


## Requested Ekiti and Ondo service areas (10 Dec 2026)
- Add Igbara-Odo and Oye-Ekiti under Ekiti State; add Okitipupa and Odigbo under Ondo State.
- Seed these four rows with `is_active = false` so they appear in passenger and driver location selectors as coming soon, while booking submission and driver dispatch remain blocked until local operations are ready.
- Verify each town appears under the correct state, is not duplicated on repeat migration, and cannot accept bookings or driver dispatch while inactive.
- Verify an admin can activate an area only after confirming local driver, safety and support readiness.


## Requested Osun service areas (10 Dec 2026)
- Add Ikirun and Ile-Ife under Osun State as active service areas after the user's correction; preserve existing activation state.
- Verify the two towns appear under Osun, remain unavailable for bookings and driver dispatch while inactive, and repeat migration does not duplicate existing rows.


## Live database audit — 10 Dec 2026

Read-only inspection of the connected TIMOVO production database found that the vehicle-verification migrations in this branch have **not** been applied there. The production database currently has the legacy `vehicles` table, but it does not yet expose the branch's `vehicles.verification_status`, `driver_offers.vehicle_id`, or `vehicle_verification_documents` schema. The branch's vehicle-verification triggers and RPCs are also absent from the live database.

The currently deployed `driver_set_availability` function checks driver approval, an active service area, vehicle registration and vehicle arrangement, but does not check a current approved licence or approved vehicle documents. The current `validate_driver_offer` trigger checks driver approval, availability and service-area matching, but does not bind an offer to a verified vehicle or check document expiry. The current `admin_set_driver_verification` checks approval of legacy identity/licence/vehicle-registration/insurance records, but does not require a current dated licence or the branch's vehicle-level approval workflow.

**Release blocker:** Do not merge or deploy the branch as a complete vehicle-verification release until its migrations and code are tested together against an isolated Supabase staging database. The current Cloudflare preview is visual-only and is not an authenticated end-to-end test. The live production site and database have not been changed by this audit.

### Required release sequence

1. Obtain a separate staging Supabase project and configure test-only Auth and private Storage buckets.
2. Apply the branch migrations in dependency order on staging; inspect the existing vehicle and driver rows first because the vehicle foundation deliberately resets existing vehicle approvals and takes affected drivers offline for re-review.
3. Verify all schema, RLS, storage policies, trigger guards, RPC permissions and Nigeria-calendar expiry rules on staging.
4. Run every vehicle, licence, offer, passenger acceptance and active-trip test above with fake accounts and documents.
5. Review Supabase security and performance advisors and resolve findings that are relevant to the new functions and policies.
6. Only after the owner reviews the staging results, request explicit approval for production migrations and production deployment.

The owner has previously approved only the separate driver-recruitment-follow-up migration. That approval does **not** authorise applying the vehicle-verification migrations, changing production driver/vehicle statuses, merging this PR, or deploying the production site.


## Driver versus vehicle document ownership (10 Dec 2026)
- The driver-level approval checklist requires an approved identity document and a current approved driver's licence.
- Vehicle registration, insurance and (when submitted) roadworthiness are reviewed against the individual vehicle record, not as duplicate driver-level uploads.
- The driver dashboard now separates the two upload areas and explains which documents belong to each vehicle.
- Staging must verify: driver approval fails without identity/current licence; driver approval does not depend on duplicate driver-level vehicle-registration/insurance records; each vehicle remains unapproved until its own required documents and details are approved; a driver cannot go online without at least one approved vehicle with current documents.
- Existing historical driver-level registration/insurance records are retained; this change does not delete or migrate existing records.
- This is a branch-only source/migration adjustment. It has not been applied to the live database or tested against authenticated staging accounts.


## Nationwide university-town recruitment expansion (10 Dec 2026)
- Reference directory: National Universities Commission Nigerian University System, https://enuc.nuc.edu.ng/nus. The directory currently lists 355 universities across the 36 states and the FCT.
- Added 231 distinct university campus towns/localities from the NUC directory to the TIMOVO location directory, with spelling normalized for the Bassam-Bari and Kontagora entries.
- Seed migration: `202612100009_nationwide_university_town_recruitment.sql`. It uses `ON CONFLICT (city,state,country) DO NOTHING`, so existing rows and activation settings are preserved.
- The same location rows were inserted into the live TIMOVO `service_cities` table at the user's request. Verification after seeding: 233 total Nigeria locations across all 37 state/FCT groups; 31 active and 202 coming-soon/inactive. No location was activated by this expansion.
- Driver applications now accept an applicant's real operating town from the nationwide directory, including inactive towns. Such applications remain pending and offline until the service area is activated and all driver/vehicle checks pass.
- Passenger booking submission, driver offers and dispatch continue to require an active service area. Adding a town to recruitment does not make rides available there.
- The public homepage has an expandable state-by-state directory, and the WhatsApp/native-share message now describes nationwide recruitment.
- Staging checks: every listed town appears under its correct state; inactive-town driver applications are pending/offline; inactive towns cannot accept bookings or offers; existing active towns retain their prior status; repeat seeding creates no duplicates.
- This was a service-area data seed only. No new table, column, policy, authentication setting, payment setting, or production deployment was changed.

## Passenger acceptance, trip safety and lifecycle review (10 Dec 2026)
- Static review of the branch offer flow confirms the passenger sees each pending offer's fare, driver name/avatar, verified-driver indicator, rating aggregate, and the exact offered vehicle's colour, make, model, type and plate before acceptance.
- Vehicle rows are readable by a passenger only while they belong to a pending offer on that passenger's own pending booking. The pre-acceptance driver summary returns only name/avatar/verification/rating aggregates; phone number and review comments are not included.
- Acceptance locks the booking and driver, checks the exact pending offer and its exact driver-owned, approved, category-matching vehicle, binds that vehicle ID to the booking, rejects competing offers, and takes the driver offline. The expiry migration adds a final booking guard that rejects acceptance when the driver's licence or vehicle documents are no longer current.
- Assigned-trip details are returned only to the booking's passenger for an active trip and use the vehicle ID stored on that booking. Legacy bookings without a bound vehicle are explicitly labelled unverified.
- Read-only review of live trip RPCs confirms the assigned-driver ownership check and strict normal transition sequence: accepted → arrived → in_progress → completed. Passenger cancellation is limited to pending unassigned bookings or assigned trips that have not started. Safety reports require the reporter to be a passenger or assigned driver on that booking; anonymous execution is denied.
- Found two branch corrections during review: (1) vehicle-document rejection now locks the driver and exact vehicle before checking active-trip state, preventing a race with passenger acceptance; (2) the new trip-lifecycle migration explicitly rejects a NULL next status. In PostgreSQL, NULL NOT IN (...) evaluates to NULL, which can otherwise fall through an IF and reach the completion branch.
- The narrow NULL-status guard was subsequently applied to the live production `driver_update_trip_status` RPC as migration `trip_lifecycle_null_status_guard`. Read-only verification confirmed the live function rejects NULL before booking lookup/update, retains assigned-driver ownership and strict transitions, and keeps `search_path` empty. A rollback-only negative test confirmed the expected `Invalid trip update` rejection; no booking was changed.
- Payment duplicate-open protection is represented by a partial unique index in the branch, but it remains unapplied and no Paystack transaction or webhook was tested.
- Static code/SQL review only for the branch vehicle and payment work. No authenticated end-to-end test was possible because there is no isolated Supabase staging project. Vehicle-verification migrations and payment index remain unapplied; the trip-status NULL guard alone was applied to the live database. No production website deployment or PR merge occurred.


## Nationwide university-town recruitment and trip-transition edge cases (10 Dec 2026)
1. Confirm the 231 NUC-directory campus localities appear in the service-area directory across all 36 states and the FCT, with normalized names and no duplicates.
2. Confirm existing service areas retain their previous active/inactive state after the seed is run more than once.
3. Submit a driver application for an inactive university town. Confirm it is stored as pending/offline and appears in the admin recruitment filters.
4. Attempt to book, offer, or dispatch in that inactive town. Confirm database checks reject the operation until an administrator activates the area.
5. Call `driver_update_trip_status` with `p_next_status = NULL` while a trip is accepted, arrived, and in progress. Every call must be rejected without changing the booking status or timestamps.
6. Confirm valid driver transitions remain exactly accepted → arrived → in_progress → completed; invalid order, unknown status, signed-out caller, and a different driver's booking must be rejected.
7. Race a mandatory vehicle-document rejection against passenger offer acceptance. If acceptance wins, the document rejection must detect the active trip and fail; if document rejection wins, acceptance must fail because the vehicle/document is no longer eligible.
8. Confirm customer and driver cancellation remain limited to accepted/arrived trips before trip start, and neither can cancel an in-progress trip through these RPCs.


## Driver identity/licence review concurrency safeguard (10 Dec 2026)
- Added branch-only migration `202612100011_serialize_driver_document_review.sql`.
- Admin driver-document updates now lock the owning driver before changing review status, matching the driver-first lock used by offer acceptance and driver approval.
- Identity/licence files, owner, type and expiry date cannot be rewritten after upload; corrections require a replacement upload with a new history row.
- Rejecting an identity document or driver's licence is blocked while the driver has an accepted, arrived or in-progress trip. Once no trip is active, rejection immediately moves the driver to pending/offline; the driver must submit a replacement and be re-approved.
- Staging tests: race licence rejection against passenger offer acceptance in both lock orders; verify only one safe outcome occurs. Verify identity/licence rejection during an active trip is blocked. Verify a rejection outside an active trip sets the driver pending/offline. Verify admin cannot change document owner, type, file path or expiry date. Verify replacement uploads retain old history and require fresh review.
- This is static-reviewed branch SQL only. It has not been applied to the live database and has not been run against an isolated staging database.


## Disposable full-schema integration replay — 11 Dec 2026


Status: **PASS** on feature-branch CI commit `8c2fafcc23421e82e640c277923594d8e574b824`. Workflow: https://github.com/XpensiveMide/Timovo/actions/runs/48713390243.

- The workflow exported the live public schema only (no customer rows), captured Storage bucket configuration and RLS policies only (2 buckets, 7 policies; no Storage objects or file contents), and restored those structures into a disposable local Supabase stack.
- All ten feature migrations absent from the live schema replayed successfully in the disposable database. Expected feature objects were verified.
- Real local GoTrue/Auth tests passed for four synthetic users, password sign-in, profile RLS, driver-application ownership, vehicle-registration ownership, booking ownership/privacy, immutable assignment, and rejection of offers from unapproved drivers.
- A real local AAL1 administrator session was rejected for MFA-protected operations. TOTP enrollment, challenge and verification produced AAL2, which the admin RPC accepted.
- Private Storage access passed: the document was readable by its owner and an AAL2 administrator only. Synthetic users and the fake test object were cleaned up successfully.
- The disposable local Supabase stack was shut down successfully.

**Scope limitation:** This is a full-schema replay and Auth/MFA/Storage integration test in disposable CI, not a separately provisioned hosted staging project and not a complete passenger/driver app journey. It does not validate live Paystack, deployed Edge Functions, real device/browser behavior, production migration effects, or operational readiness. The branch migrations remain unapplied to production; PR #2 remains unmerged. Continue with the hosted isolated-staging test plan above before any release decision.

## Production Supabase read-only audit — 25 December 2026

Project reviewed: TIMOVO production Supabase project in eu-west-1. No settings, schema, customer rows, secrets or production data were changed.

### Migration boundary and staging

- The connected production project reports 310 applied migrations, with its latest applied version `20261223065554` (`improve_scheduled_reminder_reliability`).
- The current feature branch contains additional 25 December migrations, including `20261225200000_require_independent_service_area_compliance_verification`, `20261225210000_version_motorcycle_parcel_acceptance_policy`, and `20261225220000_require_parcel_policy_version_at_booking`. These are not recorded as applied in the production migration history.
- Supabase currently lists only the production `main` branch; no isolated development branch is provisioned.
- Therefore, do not deploy the latest feature frontend against production and do not apply the missing migrations to production as a shortcut. A separate staging database is still required. Provisioning a hosted branch/project may incur charges and requires explicit cost review/approval. Until then, use the disposable PostgreSQL schema-replay CI only for migration tests.

### Security advisor triage

- `auth_leaked_password_protection` is a genuine configuration hardening item: leaked-password protection is disabled. Enable it in the Supabase Auth password/security settings after confirming the expected signup/password-reset behavior. Do not claim this is enabled until verified in the project settings.
- `anon_security_definer_function_executable` flags `public.get_public_trip_share(text)`. This is an intentional bearer-link endpoint for a recipient who may not have a TIMOVO account. Source and live function definition were inspected: it accepts only a 64-character lowercase hex token, compares only its SHA-256 digest to the stored token hash, rejects revoked/expired links and ended trips, and exposes only a limited trip payload plus driver location updated within the freshness window. The raw 256-bit token is generated for the passenger and is not stored. Existing `scripts/test_trip_share_security_contract.mjs` asserts these protections. Do not blanket-revoke this RPC without replacing the no-login trusted-recipient flow.
- The advisor also reports 80 authenticated-callable `SECURITY DEFINER` functions. This is not by itself proof of a vulnerability: the app deliberately exposes scoped RPCs to signed-in users, and migration `20261221000200_guard_security_definer_rpcs_by_live_session.sql` adds the live-session guard to authenticated-callable functions, excluding the public bearer-token endpoint. Continue reviewing individual function authorization and MFA checks; do not blanket-revoke all RPC grants or weaken RLS to silence the advisor.
- Performance lint reports 13 RLS policies that can be optimized by wrapping stable auth calls in scalar subqueries. This is a performance optimization, not an access-control emergency; address in a dedicated tested migration rather than changing policies ad hoc.

### Required before release

1. Verify leaked-password protection is enabled in Auth settings and test signup, login and password reset in staging.
2. Run the existing trip-share security contract and full migration replay in CI.
3. Provision an isolated staging database only after the hosting cost is known and approved; apply the feature migrations there, deploy staging-only Edge Functions, and use test credentials/test accounts.
4. Re-run Supabase security/performance/health advisors against staging and review every new finding. Preserve intentional token-based public sharing while confirming the endpoint's tests and expiry/revocation behavior.
5. Reconcile staging migration history against the exact Git commit before any production release decision.

**Release status:** NO-GO for production migration or public launch. The audit is read-only and does not constitute a production security sign-off.
