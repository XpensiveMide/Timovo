# TIMOVO operational readiness snapshot — 12 December 2026

Read-only counts from the hosted TIMOVO production database, checked at approximately 05:35 UTC on 12 December 2026. No records were changed.

## Nigeria service-area directory

- 233 towns are listed across all 36 states and the Federal Capital Territory.
- 31 towns are marked active across 25 state/FCT entries (24 states plus FCT).
- The remaining listed towns are recruitment/coming-soon areas.

An active service-area flag means the booking area is enabled in the database. It does **not** mean a driver is currently online or that a trip can be dispatched.

## Driver and vehicle readiness

- Registered driver records: 1.
- Approved driver records: 0.
- Pending driver records: 1.
- Drivers currently marked available: 0.
- Registered vehicle records: 1.
- Approved vehicle records: 0.
- Pending vehicle records: 1.
- Booking records: 1, currently cancelled; no pending booking is present.

These are existing production records. No dummy driver, vehicle, passenger, booking, or test identity was created for this review.

## Operational decision

**Not ready for public passenger launch.** There is no approved driver/vehicle pair available for dispatch. A city marked active is not proof of local driver coverage.

Before opening passenger bookings publicly:
1. Recruit real drivers in the first launch cities.
2. Have each applicant submit their own accurate identity, current driver's licence, and vehicle information/documents.
3. Review driver identity/licence and each vehicle independently; never mark an applicant or vehicle approved without real evidence.
4. Confirm approved drivers can sign in, go online, see eligible requests, submit fare offers, and receive passenger acceptance.
5. Verify the complete trip lifecycle, location sharing, support and incident escalation using an isolated test environment or genuine controlled operational pilot.
6. Activate areas only when local driver coverage and operational support are ready.

Keep the nationwide directory visible for recruitment and awareness, but do not describe all listed towns as live ride coverage. TIMOVO is designed for nationwide expansion; service should open area by area.

## Registration consent and legal readiness

- The feature-branch signup UI now includes required age confirmation, required acceptance of the Terms & Conditions and Privacy Policy, and a separate optional marketing checkbox that is unchecked by default.
- The feature-branch signup call sends `timovo_consent` metadata containing age confirmation, terms acceptance, the exact configured policy version strings, and the optional marketing choice.
- Registration is deliberately fail-closed in the feature branch: `TIMOVO_REGISTRATION_POLICIES_FINAL` is `false` while both legal pages remain drafts. New account creation is blocked with an explanation; existing users can still sign in. The branch preview also blocks auth and must not be used with real credentials.
- Read-only production inspection confirmed that `public.timovo_record_signup_consent()` records consent only when the required metadata is present. It does **not** reject an Auth signup that omits consent metadata. Because the public Supabase client can be called outside the website UI, the browser-side registration lock is not a complete server-side enforcement boundary.
- The Terms & Conditions and Privacy Policy remain version 0.1 working drafts with mandatory legal-operator, registered-address and support/privacy-contact placeholders, plus other policy details requiring verification. They are not ready for binding customer acceptance.
- Before public registration: confirm the legal operator and official contact details; complete and obtain appropriate legal/privacy review of both policies; publish final versioned documents; then prepare and test a server-side Auth trigger that rejects missing/invalid consent metadata in an isolated staging environment. Do not apply that enforcement migration to production until the final policy versions and rollout are approved.
- Do not invite public drivers or passengers to accept draft policies, and do not preselect marketing consent. No production signup, account, consent row, schema or deployment was changed by this review.

## Verification and release gates

- Production schema includes the driver document workflow, vehicle verification foundation, scheduled bookings, payment attempt safeguards, role separation, administrator MFA database enforcement, and signup consent foundation. Their presence in the migration history does not replace a real authenticated workflow test.
- Supabase Auth **Leaked Password Protection is disabled**. This is a confirmed security warning and must be enabled in Supabase Auth settings before public launch.
- Supabase security advisor reports 22 authenticated-executable SECURITY DEFINER functions. This is a warning requiring individual authorization review, not a reason for blanket revocation; many are intentional application RPCs. Do not change grants without reviewing each function and regression risk.
- Live driver onboarding, private document uploads, approval, GPS presence, dispatch, messaging, payment and recovery have not been end-to-end tested with authenticated staging accounts.
- No isolated Supabase staging project is currently available. Database branching was previously blocked by the current plan. Do not create fake users or apply test records to production.
- The live-driver discovery/fair-fare migration remains feature-branch-only and has not been applied to production.
- The latest discovery feature change is a preview-only code update. It has not changed production code, schema, records, or service-area flags.

## Current safe-development status

- Feature branch: `feature/live-driver-discovery-fair-fares`.
- Draft PR #5 remains open and unmerged.
- Latest full validation commit: `c612f0b596f38ff2df0a76445aef89192a3a5854` (12 December 2026).
- Seven GitHub Actions checks passed for this commit: inline browser JavaScript syntax, live driver discovery/fair-fare safeguards, scheduled-booking/vehicle concurrency fixtures, Paystack refund reconciliation SQL, commission/settlement/payout checks, public-preview mobile browser smoke, and isolated AI booking safety tests.
- The Playwright browser smoke test loaded the Cloudflare preview at a 390px mobile viewport, opened and closed the public TIMOVO AI assistant, expanded driver recruitment, confirmed registration is blocked in preview, and checked for horizontal overflow. It does not submit a booking, create an account, or authenticate. The AI booking safety suite uses a stubbed model response and no network access to test field allow-lists, sanitization, malformed-output failure, origin/preview guards, request-size limits and rate limiting; it does not consume live AI credits or validate real model quality.
- The full custom schema replay also passed on this exact commit. It dumped only the live public schema and Storage configuration/policies, restored a schema-only baseline into a disposable local Supabase stack, replayed feature migrations absent from the live schema, verified expected objects, and exercised local Auth, TOTP MFA, private Storage, driver-discovery and fair-fare fixtures. No production data or schema was changed.
- Latest verified Cloudflare Pages preview: deployment `1801db2d-3b47-4f93-bee3-d072e36bb417`, exact validation commit `c612f0b596f38ff2df0a76445aef89192a3a5854`: https://1801db2d.timovo.pages.dev. The branch alias is https://feature-live-driver-discover.timovo.pages.dev.
- The preview is visual/browser-smoke only. It blocks Supabase Auth/session, database, RPC and Storage access; do not enter real credentials or upload real documents. It is not an isolated staging environment.
- Production remains on `main`; the live site remains https://timovo.pages.dev/. The PR remains draft and unmerged; no production deployment or migration has been performed.
- Supabase organization `holuwartimex@gmail.com's Org` is on the Free plan. A live project-cost quote returned `$0/month`, but the organization already has two active projects (TIMOVO and EquipMarket), so the free two-project allowance appears exhausted. No project was created and no billing change was made.

No production data, production migrations, service-area flags, or production deployments were changed during this review.

## Commission and driver payout work — 12 December 2026

- Proposed starting rate remains 10% of the agreed fare, calculated on the driver side. The passenger sees the full driver offer; no separate passenger platform surcharge is proposed.
- Added an integer-kobo server calculation module and automated Deno unit tests for commission and cumulative refund allocation. The commission/refund calculation test step passed on the current feature branch.
- Existing Paystack checkout and webhook safeguards were reviewed. Checkout uses the server-side accepted booking fare and protects against duplicate charges; webhook verifies the signed event and original provider transaction, then reconciles refund totals from Paystack history.
- The current payment flow still does not create a commission ledger, driver payable balance or payout. The new driver-earnings UI is an estimate only. No automatic commission deduction or driver transfer is active.
- A detailed ledger/payout architecture is documented in `docs/FINANCIAL_LEDGER_AND_DRIVER_PAYOUTS.md`.
- Only the production/main Supabase branch is currently available; there is no isolated staging database. No settlement schema migration has been applied, and no production payment function was replaced. Do not activate financial settlement until staging, provider sandbox tests, accounting reconciliation and explicit approval are complete.

## Financial settlement and payout controls — feature branch only

- Added a private trip settlement snapshot and append-only, balanced double-entry journal in `20261212000200_secure_trip_settlement_ledger.sql`.
- Payment confirmation and trip completion trigger the same idempotent server-side reconciliation. Payment collection is held in a customer-funds liability until the trip is completed; only then is the net fare allocated to the proposed commission revenue and the assigned driver's payable balance.
- Cumulative refunds reverse held funds before completion or reverse the commission/driver payable allocations after completion. Mismatches, duplicate successful payments, cancelled paid bookings and non-approved driver/vehicle pairs are held for review.
- Driver balances are attributed in the ledger. A private service-role-only payout request routine checks the approved driver, current ledger balance and unresolved financial alerts; only one active payout request per driver is allowed.
- Added an MFA-protected admin payout queue and approve/hold/reject review RPCs, with append-only admin audit records and driver notifications. Approval does not send a transfer.
- The Paystack webhook on the feature branch calls the server-side settlement reconciler after verified charge success and refund reconciliation. Existing live Edge Functions have not been replaced.
- CI validates integer-kobo calculations, Paystack webhook types, SQL parsing, and applies the migration to a disposable empty PostgreSQL schema. Smoke checks create no user, driver, vehicle, booking, payment or payout records.
- This is not yet a production payment/payout feature. No staging Supabase project is available; no production schema, data, Edge Function, Paystack secret or deployment has been changed. Actual Paystack transfer initiation, recipient onboarding, transfer verification and end-to-end lifecycle tests remain outstanding.

- Added feature-branch driver bank onboarding: approved drivers with an approved vehicle can resolve their own Nigerian bank account with Paystack, verify the account holder name against their TIMOVO legal profile and create a server-side transfer-recipient reference. Only masked metadata and the provider recipient code are stored; raw account numbers are not persisted or returned.
- The payout-request database routine now rejects recipient codes that do not match that driver's verified bank profile.
- This is not deployed or activated. No bank account has been collected, no Paystack recipient has been created and no transfer has been initiated. Staging, provider sandbox lifecycle testing, payout request UI, transfer initiation/status verification and reconciliation remain blockers.
- Added a driver dashboard balance and payout-request flow. The amount is checked against the server-side driver-payable ledger and active reservations; the caller cannot choose a driver ID or recipient code. Requests enter the admin review queue only; no transfer is sent.

## Signup consent hardening — feature branch only

- Added separate age confirmation, mandatory Terms & Privacy acceptance, and an optional marketing opt-in to the email signup panel. Marketing remains unchecked by default.
- Signup now sends the exact metadata keys consumed by the existing database trigger: `timovo_consent.age_confirmed`, `terms_accepted`, `terms_version`, `privacy_version`, and `marketing_opt_in`.
- The registration path is deliberately fail-closed: `TIMOVO_REGISTRATION_POLICIES_FINAL` remains `false` while the legal pages are drafts, so new account creation is blocked with an explanation. Existing sign-in is unaffected.
- The draft pages remain clearly labelled and are linked only as drafts. No user is asked to accept them as final legal terms.
- Before enabling registration, complete and review both policies, replace placeholders, assign final version identifiers, set the readiness flag to true, and test that the signup trigger records the exact versions and separate marketing choice in an isolated staging project.
- This is branch-only code. No production signup flow, account, consent row, schema or deployment was changed.



## Server-side signup consent enforcement — feature branch only

- Read-only inspection of the live Auth schema confirmed the existing `timovo_record_signup_consent()` trigger runs after Auth user creation and records consent only when metadata is present. It does not reject an Auth signup that omits consent.
- Added `20261212000300_enforce_current_signup_consent.sql` to the feature branch. It adds a private, service-role-controlled policy-settings row that defaults to registration disabled, plus a `BEFORE INSERT ON auth.users` trigger.
- The trigger rejects all new Auth users while registration is disabled, rejects missing age/Terms acceptance, rejects policy-version mismatches, and rejects malformed marketing opt-in values. Existing accounts and sign-in are not changed by this trigger.
- The exact Terms and Privacy versions must be configured in the private settings row only after the final policies are approved. The website currently carries `0.1-draft` labels and keeps registration disabled; those draft versions must never be enabled.
- Added disposable PostgreSQL smoke cases for default-closed registration, missing consent, stale policy versions, malformed marketing choice, and valid consent metadata. These tests run only in CI's empty temporary database.
- This migration has not been applied to the live Supabase project. No production users, consent rows, schema, auth settings, deployment, or existing sessions were changed. Before any production rollout, validate this trigger in isolated staging and confirm the final legal versions and rollout plan.


- Phone OTP sign-in now uses `shouldCreateUser: false` while public registration is paused. Existing phone-authenticated accounts can still request a code; unknown phone numbers cannot silently create new Auth users through the OTP route. The database consent trigger remains the final server-side guard.


## Privacy data inventory — feature branch documentation

- Added `docs/PRIVACY_DATA_INVENTORY.md` from a read-only review of the live Supabase schema and storage buckets.
- Recorded actual categories present in the schema: profiles, booking routes/times/fare, driver and vehicle details, private verification-document metadata, precise driver-location fields, trip messages, safety reports, payment references/refunds, reviews, consent and communication preferences, privacy requests and notifications.
- Confirmed storage configuration: driver and vehicle document buckets are private; profile photos are in a public bucket. This visibility distinction must be disclosed and the public-photo decision confirmed.
- The app's data-export flow has explicit record limits and does not yet prove full export of storage files, external provider records, logs or backups.
- No approved retention periods were discoverable from the schema review. A category-by-category retention register is now documented as a required pre-launch task; no durations have been invented.
- Provider/subprocessor legal entities, data regions, international transfers, backups and deletion controls still require verification against the actual provider accounts and contracts.
- This is an internal engineering inventory, not a replacement for the final customer Privacy Policy or qualified Nigeria privacy/legal review. No production data or configuration was changed.


## Active trip chat reliability

The active-trip chat uses Supabase Realtime INSERT events for immediate message refresh and now also has a 30-second foreground fallback refresh. The fallback pauses when the page is hidden and is cleared when the user changes account or the chat is re-rendered. Message reads and writes remain protected by the existing participant-only RLS policies; inserts are limited to the signed-in sender and bookings in accepted, arrived or in-progress status. Realtime publication membership for `public.trip_messages` was confirmed in the connected Supabase project. A real passenger/driver two-account send-and-receive test is still required before launch.


## Superseding branch and production status — 12 December 2026

This section supersedes earlier branch-head, preview-hosting, and security-review notes above where they conflict.

### Current development record

- TIMOVO hosting is Cloudflare Pages. Older Netlify references in project notes are obsolete; the phone validation document has been rewritten to remove the old host and preview links.
- Current feature branch: `feature/live-driver-discovery-fair-fares`.
- Draft PR #5 remains open and unmerged. Latest documentation commit at this update: pending this status correction.
- Seven automated application workflows passed on commit `4b3fb6afb5bfc833ca92fdd75bbe4a4265685fac`: mobile browser smoke, commission/settlement/payout checks, AI booking safety, live-driver discovery/fair-fare safeguards, inline JavaScript syntax, Paystack refund reconciliation, and scheduled-booking/vehicle concurrency.
- The custom schema replay on `4b3fb6afb5bfc833ca92fdd75bbe4a4265685fac` completed successfully on 12 December 2026. It dumped the live public schema and Storage settings/policies read-only, restored the schema-only baseline into disposable local Supabase, replayed all sixteen pending feature migrations, verified expected tables/functions/Realtime publication membership, tested local Auth/TOTP/private Storage access, and passed isolated driver-discovery/fair-fare eligibility and privacy fixtures. The disposable stack was stopped successfully. No production data or schema was changed.
- The individual review of all 22 authenticated-callable SECURITY DEFINER functions is documented in `docs/PRODUCTION_SECURITY_AUDIT_2026-12-10.md`. Advisor warnings remain open pending independent review and role-specific edge-case tests.
- A fresh read-only migration registry query found 66 applied versions. The exact branch migration identifiers are not present as matching registry version strings, so migration reconciliation must compare live objects, function definitions, triggers, constraints and policies—not only filenames.
- Latest read-only production metadata: one vehicle (zero approved), zero driver verification documents and zero vehicle verification documents. The live operational snapshot also found zero approved drivers and zero available drivers.
- The feature branch's Auth signup policy is fail-closed while Terms and Privacy remain drafts. This is a branch behavior only; do not invite the public to register until legal policy text and server-side enforcement are finalized and tested.

### Release boundary

- No production migration, production deployment, Cloudflare configuration change, live-data mutation, payment activation, or merge has been performed.
- No separate hosted Supabase staging project exists. The two active Free-plan project slots are already occupied by TIMOVO and EquipMarket; do not use EquipMarket for staging.
- No real authenticated passenger-to-driver journey, live GPS dispatch, Paystack test checkout/webhook, or real settlement/transfer has been verified.
- Do not send preview URLs or present a browser-smoke deployment as a working service. The automated mobile smoke is limited to public UI behavior and does not authenticate or submit bookings.
- The current operational decision remains **not ready for public passenger launch**. Recruit and verify real drivers/vehicles in the first launch areas, establish support coverage, complete isolated staging, and obtain explicit owner approval before any production release action.
