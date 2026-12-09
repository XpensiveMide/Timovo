# TIMOVO Service-Specific Booking Migration Package — Security Review and Implementation Notes

**Date:** 2026-12-09  
**Branch:** `feature/timovo-live-trip-map`  
**Status:** Review-only SQL package prepared and read back from GitHub. Not applied or executed.

## 1. Package files

All SQL is stored under `docs/proposals/`, deliberately outside `supabase/migrations/`:

1. `docs/proposals/TIMOVO-SERVICE-DETAILS-MIGRATION-FORWARD-REVIEW-ONLY-2026-12-09.sql`
2. `docs/proposals/TIMOVO-SERVICE-DETAILS-MIGRATION-ROLLBACK-REVIEW-ONLY-2026-12-09.sql`
3. `docs/proposals/TIMOVO-SERVICE-DETAILS-MIGRATION-VERIFICATION-READ-ONLY-2026-12-09.sql`

The package creates three new tables and one customer-facing booking RPC. It does not alter existing booking, driver-offer, payment, profile, Auth, Storage or production configuration objects.

## 2. Read-only facts checked before drafting

The hosted database was inspected read-only:

- `bookings` has UUID `id`, required `customer_id`, five constrained service types, route/city/state fields, nullable vehicle type, `customer_offer`, currency, status and driver assignment.
- Existing booking INSERT RLS requires the caller to create their own pending, unassigned booking.
- Existing booking INSERT triggers validate the authenticated customer, active city and server-controlled pending/unassigned state.
- The current customer has SELECT but no UPDATE privilege on `bookings`. Therefore a SECURITY INVOKER trigger cannot perform the required `SELECT ... FOR UPDATE` parent lock.
- Existing driver-offer validation is a SECURITY DEFINER trigger with an empty search path; it locks the parent booking before inserting an offer. The new detail guard uses the same parent-first lock order.
- Customers have SELECT access to their own driver offers, so the pre-offer edit rule can be checked.
- `service_cities` has canonical city/state, country, active flag and creation timestamp fields.

These facts are reflected in the SQL. They do not replace isolated runtime tests.

## 3. Data model

### `booking_service_details`

One-to-one child row for the non-contact operational details of each booking. It covers:
- Ride passenger count and optional assistance notes.
- Express parcel description, weight, dimensions and handling instructions.
- Logistics cargo description, weight, dimensions, loading/unloading and collection window.
- Executive service requirements, explicitly not proof of vehicle availability.
- Business cargo/handling, collection window and proof-of-delivery requirement.

CHECK constraints reject unsupported service types, wrong-service fields, invalid dimensions/weights, incomplete dimension sets and invalid collection windows. The schema version is pinned to version 1 in this first proposal.

### `booking_service_recipient_contacts`

Recipient name and phone are deliberately separated from quote-visible service details. The proposed default is:
- Customer can read their own recipient contact.
- Assigned driver can read it only once the booking is `in_progress`.
- Unrelated and merely eligible drivers cannot read it.
- Customer may correct it only while the booking is pending and before any offer exists.

The `in_progress` disclosure point is a conservative proposed default, not a claim that product/operations has approved it. It needs review against real collection and delivery workflows before release.

### `booking_creation_idempotency`

Stores a customer-scoped UUID request key, a request fingerprint and the resulting booking ID in the non-public `timovo_private` schema. The schema is granted only the minimum USAGE required by the authenticated RPC and must not be added to Supabase's exposed Data API schemas. A transaction-scoped advisory lock serializes requests using the same customer/key pair. Reuse with identical data returns the original booking; reuse with different data is rejected.

The MD5 fingerprint is only a compact equality marker for retry detection. It is not an authentication token, password hash or authorization control. The actual authorization is enforced by `auth.uid()`, RLS, constraints and the transaction. Keeping the ledger outside the exposed API also prevents a customer from directly pre-seeding or altering idempotency mappings through the browser Data API.

## 4. Atomic creation API

The proposed `create_customer_booking_with_details(...)` function is explicitly `SECURITY INVOKER`, uses an empty search path and accepts no customer ID. It derives the customer from `auth.uid()`.

Within one database transaction it:
1. Validates service type, route, city, currency format, JSON object and allowed service-specific keys.
2. Resolves an active Nigerian service city to its canonical city/state values.
3. Acquires the idempotency lock and checks for a previous request.
4. Inserts the existing parent booking using the existing customer INSERT RLS and triggers.
5. Inserts one matching service-detail row.
6. Inserts recipient contact into the separate restricted table when supplied.
7. Inserts the idempotency record and returns the booking ID only after success.

A child-row or contact validation failure rolls back the parent booking and all other writes in the RPC transaction.

The RPC is granted to `authenticated` only. It does not accept anonymous bookings and does not weaken the existing authenticated booking identity checks.

## 5. Why two trigger guards use SECURITY DEFINER

The two trigger-only guard functions use SECURITY DEFINER because the authenticated role has no UPDATE privilege on `bookings`, and PostgreSQL requires UPDATE privilege to lock a row with `SELECT ... FOR UPDATE`. The idempotency ledger is kept in `timovo_private`, not the exposed `public` schema, while the customer-facing RPC remains SECURITY INVOKER.

The privileged scope is deliberately narrow:
- Both functions use `SET search_path = ''`.
- Both verify `auth.uid()` equals the parent booking customer.
- Both lock only the referenced booking row.
- Both reject a non-pending, assigned or already-offered booking.
- Both have EXECUTE revoked from PUBLIC, anon, authenticated and service_role; callers cannot invoke them as ordinary RPCs.
- They are attached only as BEFORE INSERT/UPDATE triggers.
- The existing offer trigger locks the same parent booking first, serializing detail edits against offer creation.

This SECURITY DEFINER use is limited to the trigger's required row-lock/validation job. The customer-facing RPC remains SECURITY INVOKER.

## 6. Grants and RLS

- RLS is enabled on all three new tables.
- No access is granted to anon or service_role in this proposal.
- Authenticated users receive only required SELECT/INSERT and selected column UPDATE privileges on the two public detail/contact tables.
- The idempotency table is in `timovo_private`; authenticated receives schema USAGE plus row-scoped SELECT/INSERT only so the invoker RPC can use it. The schema must remain absent from the Data API exposed-schema list.
- Booking details are visible only when the caller can already see the parent booking under the existing booking RLS policy.
- Recipient contact is visible to the customer or the assigned driver at the proposed `in_progress` stage.
- Idempotency records are customer-scoped.
- No client DELETE, TRUNCATE, REFERENCES, TRIGGER or MAINTAIN privileges are granted.
- No admin policy is added; admin access must be designed through the established audited admin workflow rather than a broad authenticated SELECT policy.

The new tables are in `public`, but access is explicitly granted and RLS is enabled. This is necessary because Supabase's Data API table-exposure defaults changed in 2026; see the official [Securing your API guide](https://supabase.com/docs/guides/api/securing-your-api) and [table exposure changelog](https://supabase.com/changelog/45329-breaking-change-tables-not-exposed-to-data-and-graphql-api-automatically).

## 7. Important integration boundaries

This package is not yet a complete live feature:
- The current frontend has not been changed to call this RPC.
- The existing service form still explains that detailed service information is not yet durably stored.
- Driver quote-card rendering for the new child fields is not implemented.
- Admin support access and audited correction workflows are not implemented.
- The proposed recipient disclosure stage needs product/operations approval.
- Currency format is validated as a three-letter code; this does not imply FX conversion or support for all currencies.
- Service city activation is checked; this does not imply that a driver is available or dispatch is confirmed.
- Existing vehicle eligibility and passenger vehicle-confirmation workstreams remain separate mandatory gates.
- Existing payment, cancellation, chat, safety, review and notification flows require regression testing after frontend integration.

## 8. Verification SQL limitations

The verification script is read-only. It checks object presence, RLS enabled flags, policy presence, grants, private-schema privileges, function security modes, fixed search path and column-level update grants. A separate dashboard review must confirm `timovo_private` is not in the Data API exposed-schema configuration.

It cannot prove runtime RLS correctness, concurrency, rollback behaviour, phone disclosure timing or browser integration. Those require real JWT contexts and synthetic identities in the isolated environment described in the test package.

## 9. Rollback

The rollback script drops the RPC, trigger functions and three new tables. It does not alter existing bookings or existing platform objects. It destroys all data written to these new tables, so it is only suitable for a disposable isolated environment or a controlled release rollback after separately reviewing data retention implications.

## 10. Release blockers

Do not apply this proposal until:
1. Complete database, Auth and Storage backup has been restored successfully in a separate destination.
2. The isolated Supabase environment and any hourly cost have been explicitly approved.
3. The SQL has been independently reviewed and tested against the exact recovered migration sequence.
4. JWT-context tests prove customer A/B isolation, eligible/unrelated driver access, recipient-contact disclosure, anonymous denial and admin boundaries.
5. Concurrent detail edit versus offer insertion tests pass.
6. Atomic failure and duplicate retry tests pass.
7. Existing ride, offer, payment, cancellation, chat, location, safety and review regression tests pass.
8. Frontend integration and mobile preview tests pass.
9. The owner explicitly approves any production release.

## 11. Execution status

**Not applied. Not executed.** No live database object, migration ledger, RLS policy, grant, Auth user, Storage object, Edge Function, key, Cloudflare configuration or production deployment was changed while preparing this proposal.
