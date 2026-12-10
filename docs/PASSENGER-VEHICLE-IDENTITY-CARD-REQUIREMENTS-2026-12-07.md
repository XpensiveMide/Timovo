# Passenger Vehicle Identity Card — Product Requirement and Gap Audit — 2026-12-07

## User requirement

When a driver accepts a ride booking, the passenger must immediately see enough verified vehicle information to recognize the arriving vehicle **without opening or relying on the live map**. The vehicle identity card must appear prominently in the assigned-trip screen, above or before the live-location map, and remain available throughout the active trip.

The accepted trip must be bound to one exact vehicle. The card must describe that bound vehicle, not whichever vehicle happens to be the driver's newest registration.

## Current implementation verified in the feature branch

The passenger UI calls `customer_get_assigned_driver_details` and currently renders:
- driver verification label;
- driver name;
- vehicle make, model and type;
- plate number;
- driver phone call link.

The current vehicle table, as inspected in the live database, contains only `id`, `driver_id`, `vehicle_type`, `make`, `model`, `plate_number`, and `created_at`. It has no vehicle colour, photo, year, or per-vehicle approval state. The current assigned-driver RPC selects the driver's newest vehicle row and does not bind a vehicle to the booking.

Therefore, colour and a recognizable vehicle photo cannot currently be reliably shown from verified vehicle records. This requirement is **not yet implemented**.

## Required passenger card

Show a prominent card immediately after a driver accepts the booking:

**Your ride is confirmed — identify your vehicle**

- Vehicle photo(s), preferably front/side view; a clear primary photo.
- Vehicle type (car, motorcycle, van, etc.).
- Make and model.
- Colour (required).
- Registration/plate number in large, legible text.
- Optional year and passenger capacity where relevant and verified.
- Driver's name and verified-driver status.
- Driver contact action.
- A clear instruction: compare the photo, colour and plate before entering; do not enter if the vehicle or driver does not match.

The card must not depend on location permission, GPS freshness, map loading or map visibility. Live location is a separate convenience feature.

## Driver registration and review requirements

Extend vehicle registration so a driver supplies:
- vehicle type, make, model, colour and plate number;
- clear vehicle photos (front and side; rear/plate image if appropriate);
- year and capacity only if those fields are actually needed for the selected service;
- supporting registration/insurance/ownership or partner/rental evidence according to vehicle arrangement.

Use private evidence storage and strict file limits/content validation. Do not expose registration documents or private evidence to passengers. Only approved display photos and the minimum identity details should be returned to the assigned passenger.

A vehicle must not become dispatch-eligible merely because the driver uploaded details. Admin review must verify that the vehicle, plate, photos and supporting documents are consistent. Material changes to colour, plate, make/model, type or photos must trigger re-review.

## Exact-trip binding and API rules

1. When an offer is accepted, persist the exact `vehicle_id` assigned to that booking in the same transaction.
2. Validate ownership and approved status at acceptance, with a row lock and consistent lock order.
3. Return vehicle details by the booking's stored vehicle ID, never by `ORDER BY created_at DESC`.
4. The passenger RPC must verify booking ownership, active trip state, assigned driver, and that the bound vehicle belongs to that driver.
5. Return only passenger-safe fields and an approved display-photo URL or controlled image reference. Do not return private object paths, identity documents, insurance documents or internal review notes.
6. If the assigned vehicle identity is missing or cannot be confirmed, fail closed: show a clear support warning and do not silently substitute another vehicle.
7. If the driver changes vehicle after acceptance, the active trip must retain the original snapshot. Any genuine vehicle substitution requires a controlled re-assignment and explicit passenger notification/confirmation before pickup.
8. Display the vehicle card before the map in the passenger's active booking view and refresh it on assignment changes. It must still render if geolocation is denied or unavailable.

## Acceptance tests

- Passenger sees the full identity card immediately after driver acceptance, before map interaction.
- Correct colour, photo, type, make/model and plate match the exact assigned vehicle.
- Driver adds a second vehicle after acceptance: passenger continues seeing the assigned vehicle.
- Driver changes vehicle colour/photo/plate: new offers are blocked pending re-review; active trip does not silently change.
- Missing or unapproved photo/details: passenger is warned that identity cannot be fully verified; no false claim of complete verification.
- Passenger cannot query another passenger's vehicle details.
- Another driver cannot view private evidence or assigned passenger data.
- Map/GPS unavailable: vehicle card still works.
- Vehicle substitution requires a recorded, controlled workflow and passenger notification/confirmation.

## Scope and safety

This is a product requirement and audit/design document only. No production schema, data, storage, frontend, RPC, or deployment changes were made. Implementation remains blocked on verified backup/restore, migration provenance recovery, and staging tests.
