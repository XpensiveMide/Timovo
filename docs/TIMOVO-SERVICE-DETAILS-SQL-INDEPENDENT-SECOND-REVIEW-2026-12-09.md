# TIMOVO Service-Specific Booking SQL — Independent Second Review

**Date:** 2026-12-09  
**Branch:** `feature/timovo-live-trip-map`  
**Scope:** Static review of the review-only forward, rollback and verification SQL, plus read-only comparison with the currently hosted TIMOVO schema.  
**Status:** Review findings recorded; package remains unexecuted.

## 1. Existing hosted facts checked read-only

- The current `public.bookings` table exists and includes `driver_id`.
- Its SELECT policy treats `bookings.driver_id = auth.uid()` as the assigned-driver identity path. The proposed recipient-contact RLS check uses the same identity convention.
- The current booking INSERT policy requires `customer_id = auth.uid()`, `status = 'pending'` and `driver_id IS NULL`.
- The current `timovo_private` schema does not exist in the hosted project. The proposal therefore does not collide with an existing schema of that name.
- A SQL query for the runtime `pgrst.db_schemas` setting returned NULL. The exposed-schema list cannot be certified from that query; it must be checked in Supabase API settings before any isolated test.
- The hosted project remains the existing production project. No new branch or project was created.

## 2. Corrections made during this review

The forward proposal was amended on the feature branch:

1. **Recipient phone regex:** corrected SQL escaping so the E.164-style check matches a literal leading plus sign.
2. **Service field isolation:** the logistics constraint now explicitly rejects the executive-only requirements field.
3. **Unknown boolean semantics:** omitted `loading_required`, `unloading_required` and `proof_of_delivery_required` values remain NULL (unspecified), rather than being silently converted to false.
4. **Test coverage:** the regression package now includes recipient phone/name validation, unspecified boolean semantics and confirmation that the private schema is not API-exposed.

These are source-file changes only. They have not been applied to PostgreSQL.

## 3. Security design reviewed

- Customer-facing booking RPC is SECURITY INVOKER, derives identity from `auth.uid()`, and does not accept a caller-supplied customer ID.
- The two trigger-only functions are SECURITY DEFINER with an empty search path, parent-booking ownership checks and parent-row locking. EXECUTE is revoked from API roles.
- The idempotency ledger is proposed in `timovo_private`, with schema USAGE and row-scoped table privileges for the authenticated RPC. The schema must remain outside the exposed Data API schemas.
- Recipient contact is separated from quote-visible details. The proposed driver read policy requires both assignment and `in_progress` status.
- The detail/contact edit guards lock the parent booking and reject changes after an offer exists.
- Public detail tables have explicit grants and RLS. No anonymous or service-role table access is proposed.

This review is not a proof of RLS behaviour. JWT-context and concurrency tests remain mandatory.

## 4. Product and operational decisions still open

The database draft deliberately avoids inventing business limits. Before implementation, TIMOVO must define:

- maximum passenger count;
- safe maximum parcel/cargo weights and dimensions;
- whether Express and Business recipient details are mandatory at booking or can be added later;
- whether collection windows are required for any service;
- what exactly qualifies as an Executive request and which verified fleet/vehicle capabilities satisfy it;
- whether recipient contact should be disclosed at `in_progress`, earlier for collection, or through a masked contact channel.

Until those decisions are made, the proposed schema is a foundation, not a complete service policy.

## 5. Verification script limitations

The read-only verification SQL reports expected object presence, expected RLS flags, expected policy existence, table/function privileges, trigger and RPC security modes, fixed search paths and selected column grants. It does not prove:

- each expected policy exists exactly once (it checks presence, not duplicate-policy count);
- all RLS policies behave correctly for real JWT roles;
- parent/child writes roll back under every failure path;
- trigger locking prevents every race;
- private schema exposure configuration is correct;
- frontend request payloads match the RPC contract.

The isolated test runner must treat missing expected policy rows as failures and separately inspect the Supabase API exposed-schema configuration.

## 6. Release gates that remain closed

1. Complete database, Auth and Storage backup, followed by a successful restore into a separate destination.
2. Explicit approval of an isolated environment and any hourly cost.
3. Confirmation that `timovo_private` is not API-exposed.
4. Independent SQL review and successful migration application in isolation.
5. JWT-context tests for Customer A/B, eligible/unrelated/assigned drivers, admin and anonymous roles.
6. Concurrent edit-versus-offer and duplicate-idempotency tests.
7. Existing ride, fare offer, payment, cancellation, chat, location, safety, review and notification regression tests.
8. Frontend integration and iPhone browser preview tests.

## 7. Execution status

**Not applied. Not executed.** No production table, policy, function, grant, migration ledger, Auth identity, Storage object, Edge Function, key, Cloudflare setting or deployment was changed during this review.
