# TIMOVO Dispatch, Service-Area and Live-Location Review
Date: 2026-12-09
Branch: feature/timovo-live-trip-map
Status: Read-only review and recommendations; no implementation.

## Scope
Reviewed current Supabase service-city data and constraints, booking/offer functions and triggers, driver-location RLS and write validation, indexes, and table grants. No user or booking data was changed.

## Findings

### 1. Service-area validation is inconsistent (correctness issue)
The service_cities table has a unique key on (city, state, country), and current data contains a single row for each listed service city. Some rows are inactive; active and inactive cities are intentionally represented in the same table.

The booking insert flow currently has two triggers with different checks:
- validate_booking_location checks that the requested state/city pair exists in Nigeria, but does not require is_active=true.
- validate_new_booking checks that some active row has the same city name, but does not match the booking's state or country.

The driver offer trigger and offer-acceptance RPC correctly check matching state/city and active Nigerian service area. The driver availability RPC also checks the driver's matching active state/city.

This means booking creation is less strict than offer submission and acceptance. The city-only active check could also produce false acceptance if a same-named city is introduced in another state in future.

Recommendation: use one shared exact-pair rule everywhere: normalized state + city + country='Nigeria' + is_active=true on the same row. Apply it to booking creation, driver service-area selection, availability, offer insertion, offer acceptance, and admin activation/deactivation tests. Do not change production until backup/restore and isolated tests are complete.

### 2. Current service-area list is not nationwide live coverage
The database currently contains one listed city per state/FCT, but several entries are inactive. Active examples include Akure, Ado-Ekiti, Osogbo, Ibadan, Lagos, and Benin City. The table is a service-area configuration list, not proof of drivers, dispatch capacity, or actual operational service. Marketing and UI must distinguish configured areas from areas with verified, available drivers.

### 3. Live-location authorization is reasonably scoped
- A driver can publish only their own location.
- The write trigger requires an approved driver and an assigned booking in accepted, arrived, or in_progress state.
- A customer can read location only when they are the customer on that same assigned active booking.
- Drivers can read their own location.
- The driver_locations primary key is booking_id, so there is one current location row per booking.
- Location rows are deleted when booking status changes out of accepted/arrived/in_progress.

These are useful controls. This was static inspection, not a runtime authorization test.

### 4. Live-location freshness is not enforced in the database
The location row stores updated_at, but the inspected customer SELECT policy does not enforce a maximum age. If a driver's app closes, loses connectivity, or stops reporting while the booking remains active, the last coordinate may remain readable and could be mistaken for a live position.

Recommendations:
- Display the location's last-updated time and an explicit stale/offline state.
- Do not animate a stale marker or present it as live.
- Define a short freshness window based on the location update interval; after expiry, suppress the precise marker or label it stale.
- Consider a participant-checked RPC/view that returns location only while updated_at is within the freshness window, with the exact threshold selected after mobile network testing.
- Keep location sharing limited to assigned active trips; stop and clear it at trip completion/cancellation.
- Document retention and ensure location history is not retained unnecessarily.

### 5. Driver availability after assignment/cancellation
Offer acceptance sets the selected driver is_available=false. Cancellation paths do not automatically set the driver back online. This is a conservative safety default that avoids silently putting a driver back into dispatch after a cancellation, but the UI should explain that the driver must explicitly choose to go online again after reviewing the cancellation. Do not automatically reactivate drivers as part of a cancellation patch.

### 6. Offer controls and concurrency
- Unique index on (booking_id, driver_id) prevents a driver creating multiple offer rows for the same booking.
- Offer indexes support retrieval by booking/status/time and driver/status/time.
- Offer insertion and acceptance lock booking/driver records and recheck eligibility, which helps prevent stale offers and concurrent double assignment.
- Customer acceptance rechecks that the booking remains pending and unassigned, and the offer remains pending.
- Selected driver is set unavailable as part of acceptance.

Required isolated tests: two customers/requests racing to accept offers on one booking; one driver submitting offers to multiple bookings concurrently; driver becoming unavailable or service city deactivated between offer and acceptance; booking cancellation racing offer insertion/acceptance; and retry behavior after network timeout.

### 7. Table grants
The inspected authenticated grants on driver_locations include INSERT, SELECT, UPDATE and DELETE, constrained by RLS and the write trigger. The broad TRUNCATE/TRIGGER/REFERENCES privileges appear on authenticated for driver_locations and should be reviewed separately as part of the existing broad table-grant cleanup. RLS does not govern TRUNCATE. No attempt was made to exploit or change these grants.

driver_offers grants authenticated INSERT and SELECT only, with RLS and validation trigger; no direct UPDATE/DELETE grants were shown. service_cities grants anon/authenticated SELECT only, with a public read policy.

## Prioritized implementation order
1. Correct exact state/city/country/active validation in an additive migration and test all booking and driver flows.
2. Add stale-location presentation and freshness enforcement.
3. Explain driver offline-after-cancellation behavior and require explicit opt-in to go online.
4. Review excessive authenticated table privileges and default grants; revoke only after dependency inventory and regression tests.
5. Run concurrency and cross-account tests in an isolated environment.

## Release gate
No production changes were made. Full database/Auth/Storage backup and isolated restore remain incomplete. Do not modify production schema, grants, booking logic, or location behavior until recovery gates and explicit owner approval are satisfied.
