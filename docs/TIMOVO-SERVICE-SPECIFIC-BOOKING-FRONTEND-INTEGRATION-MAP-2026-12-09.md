# TIMOVO Service-Specific Booking — Frontend Integration Map

**Date:** 2026-12-09  
**Branch:** `feature/timovo-live-trip-map`  
**Status:** Read-only frontend inspection and implementation contract. No frontend code changed.

## 1. Current frontend source points

The current `index.html` on `feature/timovo-live-trip-map` was fetched and inspected:

- Service selector: five buttons with `data-service="ride|express|logistics|executive|business"`.
- Form: `#bookingForm`.
- Common inputs: `#pickup`, `#destination`, `#state`, `#city`, `#vehicle`, `#phone`.
- Dynamic guidance: `#bookingGuidance`.
- Current storage disclosure: `#serviceScopeNote`.
- Submit handler begins at the `bookingForm` submit listener and currently:
  1. validates the signed-in user, route, location, and profile phone;
  2. updates `profiles.phone`;
  3. constructs a direct `bookings` insert with `customer_offer: null`;
  4. inserts into `bookings` directly;
  5. shows pending status and reloads the customer's bookings.

The current service guidance explicitly says service-specific fields are not saved. That message must remain until the new database contract is applied and verified.

## 2. Required form fields by service

Keep the existing common fields and add a clearly labelled, conditional service-details panel. Do not render irrelevant fields for the selected service.

| Service | New form fields | Database mapping |
|---|---|---|
| Ride | Passenger count (required); accessibility/assistance notes (optional) | `passenger_count`, `accessibility_notes` |
| Express | Parcel description (required); weight and dimensions (optional); handling instructions; recipient name and phone according to approved delivery policy | `parcel_*`, `handling_instructions`; recipient goes only to restricted contact table |
| Logistics | Cargo description (required); weight/dimensions; loading/unloading choice; collection window; handling instructions | `cargo_*`, `loading_required`, `unloading_required`, `collection_window_*`, `handling_instructions` |
| Executive | Requested service standard / requirements | `executive_requirements`; never imply this verifies an available vehicle |
| Business | Cargo description; weight/dimensions; loading/unloading; collection window; proof-of-delivery choice; handling instructions; recipient contact according to approved policy | `cargo_*`, loading/window/proof fields, handling; recipient goes only to restricted contact table |

Product decisions are still needed for maximum passenger count, safe cargo limits, required recipient fields, and any mandatory collection windows. Do not invent those limits in browser code.

## 3. Submission contract

Replace the direct `db.from("bookings").insert(booking)` call with one RPC call after the existing authentication, common-field and profile-phone checks:

```js
const { data, error } = await db.rpc(
  "create_customer_booking_with_details",
  {
    p_service_type: selectedService,
    p_pickup: pickup,
    p_destination: destination,
    p_city: city,
    p_state: state,
    p_vehicle_type: document.getElementById("vehicle").value,
    p_currency: "NGN",
    p_details: serviceDetails,
    p_idempotency_key: idempotencyKey
  }
);
```

This is a contract example, not code already added to the app. Do not pass `customer_id`; the RPC derives the customer from `auth.uid()`.

Expected success data contains:
- `booking_id`
- `status`
- `replayed`

Only show “saved / pending” after the RPC returns success and a booking ID. A successful insert still does not mean a driver has accepted or been dispatched.

## 4. Idempotency and ambiguous network failures

The UI must not create a fresh idempotency UUID for every retry.

- Generate one UUID for a new submission attempt.
- Keep that key while the outcome is unknown.
- If the network times out, retain the key and allow retry with the same field values.
- The same key + same request returns the original booking.
- The same key + changed request is rejected by the RPC.
- Do not silently rotate the key after a timeout; first let the customer check their booking list or explicitly start a new request.
- Avoid storing recipient name/phone or cargo details in persistent browser storage merely to support retry. If the page reloads, ask the customer to re-enter the same data while retaining the pending key, or provide a clear recovery flow.
- Clear the pending key only after a confirmed success or after the customer explicitly abandons the attempt after checking whether it was saved.

The final implementation must account for multiple tabs and multiple simultaneous bookings. A single global localStorage key would be unsafe.

## 5. Driver quote-card integration

Current driver job listing fetches parent booking fields only. After the migration is applied and verified:

- Fetch `booking_service_details` only for the currently visible eligible jobs, or use a verified nested relation if PostgREST exposes it correctly.
- Render only the fields necessary for a driver to price and assess the job.
- Do not fetch or render `booking_service_recipient_contacts` in the general job list or quote card.
- Preserve the existing driver-proposed fare flow and passenger acceptance step.
- Validate that historical bookings without a detail row still render normally.
- Do not claim vehicle/service eligibility based solely on customer-entered cargo or executive requirements.

## 6. Assigned-driver fulfilment contact

Recipient contact must be fetched separately, only for the assigned driver and only after the proposed disclosure state (`in_progress`) is reached, unless product/operations formally approves a different stage.

- Never include recipient phone in the broad bookings or driver-offer query.
- Do not cache recipient contact in shared job-list state.
- Clear contact from the UI when the driver is no longer assigned or the booking leaves the authorized state.
- Log access through an approved audit workflow before production release.

## 7. Customer booking history

- Show the service-specific details on the customer's own booking detail view.
- Keep recipient contact visible only to the booking customer under the proposed policy.
- Existing bookings with no detail row must show a normal historical booking view, not an error.
- Continue to show fare proposals and accepted fare using the existing booking/offer system.

## 8. Compatibility and regression rules

The integration must preserve:
- `profiles.phone` update behaviour (or replace it only with an explicitly approved profile workflow);
- `customer_offer: null` and driver-proposed fare model;
- existing customer booking history;
- pending job visibility and driver service-area rules;
- payment checkout/webhook, cancellation, chat, live location, safety reports, reviews and notifications;
- PWA shell and the current no-offline-booking disclosure.

Do not modify payment, dispatch, vehicle approval or USSD as part of this narrow frontend integration.

## 9. Implementation order

1. Finalize product decisions and limits.
2. Complete full backup and successful restore.
3. Approve and create an isolated Supabase environment (hourly cost must be approved).
4. Apply and test the database migration there.
5. Add dynamic service-specific fields and client validation.
6. Integrate the RPC and idempotency recovery.
7. Add driver quote-card detail rendering and separate fulfilment-contact retrieval.
8. Run the security/regression test package.
9. Preview on iPhone Safari and desktop browser before any production release.

## 10. Execution status

**No frontend code changed.** This file maps the current UI to the proposed database contract. The live booking form still uses the existing direct insert, and service-specific detail fields are not yet stored.
