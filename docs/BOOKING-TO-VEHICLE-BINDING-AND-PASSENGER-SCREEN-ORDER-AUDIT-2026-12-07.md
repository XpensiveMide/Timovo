# Booking-to-Vehicle Binding and Passenger Screen Ordering Audit — 2026-12-07

## Scope

Read-only review of the live `public.bookings` schema and the passenger `loadBookings()` rendering sequence in the feature branch. No production or branch application code was changed.

## Live booking schema

The inspected `public.bookings` table includes:
- booking ID and customer ID;
- service type, pickup, destination, city and state;
- requested `vehicle_type`;
- customer offer and currency;
- status and assigned `driver_id`;
- agreed fare and trip lifecycle timestamps;
- cancellation fields.

There is no `vehicle_id`, vehicle identity snapshot, vehicle colour, vehicle plate snapshot, or approved vehicle photo reference.

The booking's `vehicle_type` is the passenger's requested service/vehicle class; it is not proof of the specific vehicle assigned by the driver.

## Passenger screen rendering order

The current `loadBookings()` sequence renders:
1. booking route and fare/payment information;
2. booking progress;
3. live-location status and map (when a location record exists);
4. assigned driver identity card later in the same card.

The assigned-driver identity card is therefore appended after the map area, not prominently before it. When no location row exists, the assigned-driver details still render, but the current implementation does not guarantee the vehicle identity card is the first visual item after assignment.

The current identity card only shows driver name, vehicle make/model/type and plate number. It has no colour or vehicle photo fields.

## Why the UI order must not be changed in isolation

The live RPC currently selects the driver's newest vehicle record. The booking does not store the vehicle actually assigned. Moving that card above the map today would make it more prominent, but could also prominently show the wrong vehicle if a driver has multiple vehicle records or registers another vehicle after acceptance.

Therefore, do not simply move the existing card above the map as a cosmetic patch. First establish the exact booking-to-vehicle binding and approval lifecycle, then render the verified identity card first.

## Required target sequence

For accepted/arrived/in-progress trips, render in this order:

1. **Vehicle identity card** — approved photo, colour, make/model, type, plate, and exact assigned-vehicle status.
2. Driver identity — name, verification status, optional rating and contact.
3. Pickup and destination plus agreed fare/payment state.
4. Live-location status and map, if available.
5. Chat, emergency assistance and safety reporting.

The vehicle card must render without location permission, location rows, GPS freshness, map iframe availability or network access to the map provider. If vehicle identity cannot be confirmed, show an explicit warning rather than silently substituting the driver's latest vehicle.

## Data/API requirements

- Persist the exact `vehicle_id` at offer acceptance.
- Validate that it belongs to the assigned driver and is approved.
- Snapshot display-safe identity data or reference immutable/controlled vehicle data for the lifetime of the active trip.
- Return only passenger-safe fields through the booking-owner-checked RPC.
- Bind approved vehicle photo(s) to the exact vehicle.
- Do not expose private document paths, reviewer notes or registration evidence.
- If a legitimate vehicle substitution occurs, record it and require the passenger to be notified and confirm before pickup.

## Acceptance tests

- A driver accepts a booking: the vehicle card is the first identity element shown, before the map.
- No GPS permission or location record: vehicle identity still appears.
- Map provider unavailable: vehicle identity still appears.
- Driver registers a second vehicle after accepting: the active booking still shows the original assigned vehicle.
- Passenger cannot request another customer's assigned vehicle.
- Missing/unapproved vehicle identity: clear warning; no fallback to newest vehicle.

## Status

**AUDIT ONLY — NOT IMPLEMENTED.** The live booking schema does not bind a vehicle, and the current passenger screen renders the identity card after the map section. Correcting this safely depends on exact vehicle assignment and approval, not just moving a UI component.
