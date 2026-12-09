# TIMOVO Service-Specific Booking Details: Data Model, Secure API and Release Contract

**Date:** 2026-12-09  
**Branch:** `feature/timovo-live-trip-map`  
**Status:** Design and implementation contract only — not a database migration and not deployed.

## 1. Why this work is needed

The current booking form supports five service types: `ride`, `express`, `logistics`, `executive`, and `business`. The current `public.bookings` table stores the common route and dispatch fields, but has no durable fields for parcel contents, cargo dimensions, recipient contact, passenger count, accessibility requests, executive requirements, collection windows, or proof-of-delivery instructions.

The frontend was deliberately updated to explain this limitation instead of collecting details that would be discarded. This contract defines the next safe implementation unit.

## 2. Existing database contract verified

The hosted project was inspected read-only on 2026-12-09.

- `bookings.id` is UUID; `customer_id` is NOT NULL and references `profiles.id`.
- `bookings.service_type` is constrained to the five values listed above.
- Existing common fields include pickup, destination, city, state, vehicle_type, customer_offer, currency, status and driver_id.
- Booking creation requires an authenticated customer; the existing validation trigger checks `auth.uid()` and customer ownership.
- Customer booking creation currently inserts `customer_offer: null`; drivers propose fares through `driver_offers`.
- Booking statuses include pending, accepted, arrived, in_progress, completed and cancelled.
- Existing dispatch, offer acceptance, payment, cancellation, chat, reviews and safety reporting all reference the existing booking row.

**Compatibility rule:** do not make existing booking fields nullable, loosen the customer identity trigger, add anonymous inserts, or change the driver-proposed-fare model to implement service details.

## 3. Target data model

Add one child record per booking, rather than overloading the existing booking row or creating five incompatible booking systems.

Proposed table: `public.booking_service_details`.

| Field | Purpose |
|---|---|
| booking_id | Primary key and FK to bookings.id; exactly one details record per booking |
| service_type | Snapshot of the parent booking's service type; checked against parent |
| schema_version | Integer for future safe evolution |
| passenger_count | Ride-only passenger count |
| accessibility_notes | Optional passenger assistance request; collect only what is needed |
| parcel_description | Express parcel description; prohibit dangerous/restricted goods through policy and operational checks |
| parcel_weight_kg | Express parcel weight |
| parcel_length_cm / parcel_width_cm / parcel_height_cm | Optional parcel dimensions |
| recipient_name / recipient_phone | Express/business delivery recipient contact; restrict visibility |
| handling_instructions | Express handling notes |
| cargo_description | Logistics/business cargo description |
| cargo_weight_kg | Logistics/business cargo weight |
| cargo_length_cm / cargo_width_cm / cargo_height_cm | Optional cargo dimensions |
| loading_required / unloading_required | Logistics handling requirements |
| collection_window_start / collection_window_end | Optional business/logistics collection window |
| proof_of_delivery_required | Business/express delivery completion requirement |
| executive_requirements | Optional requested executive service standard; not proof that a matching vehicle exists |
| created_at / updated_at | Server timestamps |

All optional details remain nullable. Add service-specific CHECK constraints so unrelated service columns cannot be populated for another service type. Validate numeric values as finite and positive where supplied, cap text lengths, require collection-window end after start, and reject unsupported `schema_version` values.

Do not put payment-card data, identity-document images, health details, or unnecessary personal information in this table. Recipient phone numbers are personal data and must not be visible to every driver or every passenger.

## 4. Atomic booking creation

The current two-step flow (insert booking, then insert details) can leave an incomplete booking if the second insert fails. The final implementation must create the parent booking and child details atomically.

Preferred API contract: one authenticated RPC, for example `create_customer_booking_with_details`, that:

1. Requires a valid authenticated session and derives the customer ID from `auth.uid()`; it never trusts a customer ID supplied by the browser.
2. Validates service type, route, location, vehicle category and service-specific details.
3. Confirms the selected city exists in `service_cities`; active status is evaluated honestly and must not imply that a driver is available.
4. Inserts the existing `bookings` row with `customer_offer = NULL` and pending status.
5. Inserts exactly one matching `booking_service_details` row.
6. Commits both or neither.
7. Returns the booking ID and pending status only after successful commit.

The function must use a fixed empty search path, schema-qualify all objects, use parameterized values, have tightly scoped EXECUTE grants, and explicitly check `auth.uid()`. Do not create a broadly executable SECURITY DEFINER function by default. If a privileged function is proven necessary, put it in a non-exposed schema and grant EXECUTE only to the intended role.

Before implementation, inspect all existing triggers and RPC dependencies and confirm the function does not bypass required validation or create duplicate notifications.

## 5. Read, update and dispatch access

The child table must have RLS enabled. Do not grant broad table access and assume RLS alone solves all exposure.

Required access contract:

- Customer: read their own details; edit only while the booking is pending and before any driver offer exists.
- Driver: see only the minimum operational details needed to quote or fulfil a booking they are eligible to serve. Recipient phone is withheld until a driver is actually assigned and the trip reaches the approved disclosure stage.
- Assigned driver: access only the details needed to fulfil that booking.
- Other customers and unrelated drivers: no access.
- Admin: access only through established admin membership checks and audited operational workflows.
- After an offer is accepted or the booking advances beyond pending, service details become immutable to the customer. Corrections require a controlled, audited support workflow.

Use RLS policies and/or narrow RPCs consistent with the existing booking visibility model. Do not create a new broad SELECT policy for all authenticated users. Driver eligibility must use the authoritative operating-state/city and service rules, not caller-supplied IDs.

## 6. Frontend behaviour

Keep the existing five service choices and common route flow. Add a progressive details step after the service selection:

- Ride: passenger count; optional accessibility/assistance note.
- Express: parcel description, approximate weight and dimensions; recipient name/phone; handling instructions.
- Logistics: cargo description, approximate weight/dimensions, loading/unloading requirements and access notes.
- Executive: requested service standard and optional trip requirements. The UI must say that availability and the actual assigned vehicle are subject to verification.
- Business: collection window, recipient details, cargo/handling details and proof-of-delivery requirement.

Only display fields relevant to the selected service. Preserve the user's entered values when switching service types where safe, but clear values that belong exclusively to a different service before submission. Validate on both client and server. Do not silently drop optional values.

The submit button remains disabled while saving. On network timeout, do not blindly create another booking: query the customer's recent pending bookings or use a server-enforced idempotency key so retrying cannot create duplicates. Show “request submitted / pending” only after the RPC confirms commit. Do not describe pending as a dispatched or accepted trip.

## 7. Driver offer card

Before sending a fare, the driver should see enough verified information to price the job:
- Service type and route.
- Service-specific dimensions, weight and loading/handling needs.
- A masked or withheld recipient contact until assignment.
- A clear warning if a required detail is missing.

Drivers continue to set the fare. Passengers see and accept or decline the driver's proposed fare. Do not add passenger bidding or automatic fare acceptance.

## 8. Required acceptance tests

1. Every supported service type creates exactly one booking and one matching detail record.
2. Unsupported service types are rejected by the database.
3. A customer cannot create a booking for another customer ID.
4. A failed detail insert rolls back the parent booking.
5. Duplicate retries with the same idempotency key do not create duplicate bookings.
6. Customer A cannot read or edit Customer B's details.
7. An unrelated driver cannot read another city's/service's details.
8. An eligible driver sees only the operational fields needed to quote.
9. Recipient phone is not exposed before assignment.
10. Customer edits are rejected after an offer is accepted or booking leaves pending.
11. Service-specific CHECK constraints reject fields belonging to another service.
12. Invalid dimensions, weights, text lengths and collection windows are rejected server-side.
13. Existing booking creation, driver offers, offer acceptance, cancellation, payment, chat, reviews and safety reporting continue to pass regression tests.
14. Driver fare remains driver-proposed and passenger-approved.
15. Pending is never represented as assigned, dispatched or confirmed.
16. Existing historical bookings without a details row remain readable and manageable.
17. Admin access requires the existing admin membership check and is auditable.
18. RLS is tested using real customer A, customer B, eligible driver, unrelated driver, assigned driver, admin and anon contexts.

## 9. Safe delivery sequence

This project currently lacks a verified full restore point and an isolated development database. A Supabase development branch may incur hourly cost, and none has been created.

Therefore the release sequence is mandatory:

1. Complete database, Auth and Storage backup and prove restoration.
2. Obtain explicit approval for an isolated environment and any cost.
3. Reconcile the hosted migration ledger with the Git migration files.
4. Implement the table, constraints, RLS and RPC in the isolated environment only.
5. Test positive, negative, cross-user and concurrent cases; run Supabase security advisors.
6. Update the frontend to call the atomic RPC and render the service-specific fields.
7. Run booking, offers, payment, messaging, cancellation, review and safety regression tests.
8. Deploy only to a non-production preview and test on iPhone Safari.
9. Review data retention, recipient contact disclosure and restricted-goods policy.
10. Obtain explicit production-release approval, then apply a reviewed migration and deploy in a controlled window.

## 10. Current decision

**Do not apply this schema to the live Supabase project yet.** The current safe deliverable is this contract. The existing frontend accurately explains that service-specific details are not yet stored. No live database, Auth, Storage, Edge Function, payment, production branch or production deployment was changed while preparing this document.
