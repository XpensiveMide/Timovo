# TIMOVO ANY-NETWORK BOOKING — FRONTEND INTEGRATION IMPACT REVIEW
**Date:** 9 December 2026  
**Status:** Read-only source review; no application changes  
**Branch:** `feature/timovo-live-trip-map`

## 1. Scope

Reviewed the current development-branch `index.html` for the booking form, authentication gate, profile phone update, booking insert, passenger history, driver dispatch view, offer acceptance, cancellation, assigned-driver details and notifications.

The file is a single-page frontend using the Supabase browser client and publishable key. No frontend changes were made.

## 2. Current passenger booking flow

The current form submit handler:
1. Prevents normal form submission.
2. Immediately checks `currentUser`; if absent, it displays “Please create an account or sign in before booking” and redirects the user to the account section.
3. Updates `profiles.phone` for the authenticated user.
4. Builds a booking payload with `customer_id: currentUser.id`, service, pickup, destination, city, state, vehicle type, `customer_offer: null`, and NGN currency.
5. Inserts directly into `public.bookings` through the browser Supabase client.
6. Shows a pending/request message and reloads authenticated booking history.

**Impact:** current frontend booking is deliberately authenticated. A no-data/basic-phone customer cannot use this page as-is, and an unauthenticated web user is explicitly blocked. A USSD channel needs a server-side adapter and cannot call this browser insert flow.

## 3. Phone number handling

The app saves the entered phone number to the authenticated user's profile before attempting the booking insert.

Implications:
- The profile phone is not verified by this form step.
- A failed booking can still leave the profile phone updated.
- The guest flow must not treat caller ID or a typed number as verified identity.
- Do not reuse profile phone as a guest principal without a separate verification and consent process.

## 4. Other frontend paths tied to Auth

The source review found these direct dependencies:
- Passenger history filters bookings by `customer_id = currentUser.id`.
- Passenger offer retrieval loads `driver_offers` for the passenger's booking IDs.
- Fare acceptance calls `customer_accept_driver_offer`.
- Pending cancellation calls `customer_cancel_pending_booking`.
- Assigned driver detail retrieval calls `customer_get_assigned_driver_details`.
- Notifications are loaded and marked read using `user_id = currentUser.id`.
- Driver pending request view filters bookings by state/city and excludes the current driver using `customer_id != currentUser.id`.
- Driver offers are inserted with `driver_id = currentUser.id`.

These are separate authenticated app workflows. They should remain stable while a separate guest channel is introduced.

## 5. Recommended frontend/channel separation

### App with data
Keep the current authenticated booking experience. Any future refactor to a shared booking service should be regression-tested against the current customer and driver flows.

### USSD without data
Use the telecom provider's callback to a protected server endpoint. Do not make the browser client or publishable key the trusted USSD backend. The endpoint must authenticate the provider and use a narrow server-side service.

### SMS and voice assistance
Use provider-backed outbound/inbound adapters and the same canonical booking/dispatch service. SMS delivery is not guaranteed and phone support requires staffed operating hours and audited staff access.

### Recovery
Provide a minimal booking-reference and verification process that can return status without exposing the full booking, driver phone or unrelated trip history.

## 6. UI and product decisions before implementation

- Do not present “book without data” as available in the website until USSD shortcode/provider and backend have passed a real-network test.
- Do not create a fake app login for every caller simply to reuse current UI.
- Do not expose guest booking history in the current account dashboard until a secure guest-to-account linking design exists.
- Do not make a booking reference a bearer credential.
- Clearly distinguish “request received”, “awaiting driver offer”, “fare awaiting passenger approval” and “ride confirmed”.
- The app's existing service-area message must remain truthful; a configured city is not proof that a driver is operating there.

## 7. Implementation boundary

This source review does not change `index.html`, booking behavior, Auth, database policies, edge functions, USSD provider settings or deployment. It is an integration impact review only.

Next engineering gate: combine the backend dependency map and this frontend review into an implementation-ready migration/API proposal. Do not implement until backup/restore and isolated testing gates are satisfied.
