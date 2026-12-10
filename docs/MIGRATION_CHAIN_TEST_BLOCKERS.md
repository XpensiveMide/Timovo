# TIMOVO migration-chain validation blocker

**Status: release blocker — no production action authorised or performed.**

## What the current CI proves

The PostgreSQL 17 workflows exercise focused, disposable fixtures for scheduled bookings, vehicle document review, vehicle-detail editing, concurrency and Paystack refund reconciliation. They are useful regression tests, but each fixture creates a deliberately reduced schema and, where noted, simulates Supabase Auth helpers, existing triggers or readiness functions.

They do **not** prove that the complete set of TIMOVO SQL migrations applies cleanly to a fresh Supabase project, that every policy and trigger composes with the pre-existing production schema, or that real Supabase Auth and Storage behave as expected.

## Why a complete replay is not currently reproducible

The repository's current migration directory contains the new branch migration set, but does not contain a versioned baseline migration that creates the pre-existing TIMOVO application schema. The new migrations depend on existing objects, including (among others):

- `public.profiles`, `public.drivers`, `public.vehicles`, `public.bookings`, and `public.driver_offers`;
- `public.service_cities`, `public.admin_users`, `public.driver_verification_documents`, `public.trip_reviews`, `public.trip_safety_reports`, and `public.notifications`;
- existing booking/offer/driver triggers and RPCs that the new migrations replace, extend or rely on;
- Supabase-managed `auth` and `storage` schemas, roles, JWT helpers, and Storage buckets/policies.

A plain PostgreSQL service with hand-written minimal tables is not an adequate substitute for those dependencies. Applying the branch migrations to the live TIMOVO database as a way to discover missing dependencies is expressly not an acceptable test.

## Required no-production-data path

Before claiming full migration-chain validation:

1. Create a **schema-only** baseline for the existing TIMOVO application. It must include table definitions, constraints, indexes, functions, triggers, grants and RLS policies required by the branch migrations. It must contain no production customer, driver, booking, document, phone, payment or authentication rows.
2. Review and version that baseline in the repository as a reproducible initial migration or test-only schema fixture. Do not export or commit production secrets, Auth credentials, Storage object contents, or customer data.
3. Run the baseline plus every branch migration, in timestamp order, against an isolated Supabase local stack or a disposable Supabase project. The environment must provide Supabase Auth and Storage semantics; a bare PostgreSQL container alone is insufficient for the full integration claim.
4. Seed only synthetic passenger, driver, administrator, vehicle, document and booking records. Exercise RLS and RPC calls under separate authenticated roles/JWT claims, including administrator aal1 and aal2.
5. Run the existing two-session concurrency tests against the resulting integrated schema, not only their reduced fixtures.
6. Keep Paystack test credentials and webhook callbacks isolated to that test environment. No production provider keys or live callbacks.
7. Save the migration output, schema diff, test results and exact migration commit SHA as release evidence.

## Current safe boundary

- The focused PostgreSQL fixture workflows may be reported as passing only within their documented scope.
- No hosted Supabase staging branch/project has been created.
- Do not use the live TIMOVO project or EquipMarket as staging.
- Do not apply vehicle-verification, scheduled-booking, payment or admin-MFA migrations to production to compensate for the missing test environment.
- Production migration, Edge Function deployment, PR merge and website deployment each remain separate approval gates.

## Exit criteria

This blocker can be closed only after a clean isolated Supabase environment successfully applies the complete baseline and branch migration sequence, and the integrated authorization, Storage, workflow and concurrency tests pass. Until then, describe the branch as **fixture-tested and awaiting full Supabase integration validation**, not production-ready.
