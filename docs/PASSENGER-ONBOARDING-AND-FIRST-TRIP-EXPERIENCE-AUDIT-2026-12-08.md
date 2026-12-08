# TIMOVO Passenger Onboarding and First-Trip Experience Audit

**Date:** 8 December 2026  
**Repository:** `XpensiveMide/Timovo`  
**Branch inspected:** `feature/timovo-live-trip-map`  
**Production branch:** `main`  
**Method:** Read-only inspection of the feature-branch `index.html`, Supabase public schema metadata, booking validation functions and aggregate service-city availability. No customer accounts, booking rows, private messages or documents were read. No records, code, schema, settings or deployments were changed.

## 1. Executive assessment

**The current passenger entry path is functional in outline, but it is not yet a polished or reliable first-trip experience.**

A new passenger can create an account with email and password, confirm email if required, sign in, edit a basic profile, select a service, enter pickup/destination, choose a state/city and vehicle, provide a phone number and submit a booking request. The app correctly explains that a request does not automatically dispatch a driver.

However, the experience asks for important information late, has a misleading inactive-city message, does not prevent repeated booking submissions, and leaves several first-time users without clear next steps when confirmation, coverage, offers or network conditions cause friction. Earlier booking and safety audits also identify unresolved offer expiry, refresh, vehicle identity, location freshness and human support gaps.

This is a code/schema inspection, not a usability test with real passengers. Visual layout, device-specific behaviour, screen-reader operation, email deliverability and actual first-trip completion were not independently tested.

## 2. What a new passenger currently experiences

### Step 1 — Landing page
The page introduces TIMOVO as a ride, package and business-delivery platform, with the slogan “Every Move, Elevated.” The page presents account creation/sign-in before booking.

**Positive:** the main service proposition is visible and concise.

**Friction and risk:**
- The public page describes multiple service categories, but does not clearly distinguish which are genuinely operational in each city.
- The passenger is not given a simple first-use explanation of the driver-offer model before reaching the booking form.
- The footer says service activates area by area, but the city picker and booking copy need to tell one consistent story.

### Step 2 — Create an account
The visible registration form asks for email and password. The client requires an email and a password of at least eight characters, then calls Supabase Auth sign-up. If a session is returned, the user is signed in; otherwise, the interface explains that email confirmation may be required and offers a resend action.

**Positive:**
- Email confirmation is handled as a possible step.
- There is a resend-confirmation path.
- Password reset is visible.
- Sign-up errors are not displayed as raw database errors.

**Gaps:**
- Full name and phone number are not collected in the initial account form. They appear later in profile/booking, so the passenger discovers required details only after progressing.
- No inline password guidance beyond minimum length was found (for example, how to recover an account or what to do when confirmation is delayed).
- Confirmation copy should explain the exact next action and preserve the passenger's progress after returning from email.
- The inspection did not verify email delivery, redirect configuration or the profile-creation trigger end-to-end.

### Step 3 — Sign in and profile
After authentication, the page shows the account email and exposes a profile panel. The profile panel loads full name, phone and avatar from `profiles`; the database schema allows full name and phone to be nullable.

**Positive:** users can add a name, phone and profile photo after sign-up.

**Gaps:**
- The profile-completion step is not clearly presented as a short checklist.
- The app should explain which profile fields are required for a ride and why.
- A profile-loading failure should not leave the passenger unsure whether their account is usable.
- Avoid forcing a profile photo: it should remain optional unless a specific legal or safety need is established.

### Step 4 — Choose service and enter trip
The page offers Ride, Express, Logistics, Executive and Business service choices. The selected service defaults to `ride`. The passenger enters pickup, destination, state, city, vehicle/delivery choice and phone number. The state picker is populated from the Nigerian service-city directory and defaults to Ekiti when that state is present.

**Positive:**
- Pickup and destination are required.
- State and city are required.
- The selected service is carried into the booking.
- The UI distinguishes enabled areas from areas marked “Coming soon.”

**Gaps:**
- The service tiles need a one-line explanation of who each service is for and what may be transported.
- There is no verified map-pin/address confirmation step in the inspected booking form; free-text landmarks can be ambiguous.
- There is no clear pickup/destination review screen before submission.
- The vehicle/delivery selector combines different concepts. Its options include motorcycle, several car classes, van and truck, while the service categories include parcel and business delivery. The form should adapt its questions to the selected service instead of showing one generic selector.
- The default state is preselected, but a default selection can be mistaken for a confirmed location. Make the selected state and city obvious and require deliberate confirmation.
- The form asks for phone number only at booking time. It should explain whether the number is used for trip coordination and how it is protected.

### Step 5 — City availability
The client loads `service_cities` for Nigeria. Inactive city options are still selectable and labelled “Coming soon.” The client-side note says an inactive city can be submitted but a driver may not yet be available.

**Confirmed inconsistency:** the database trigger `validate_new_booking()` rejects a booking if the city is not active, with the error “This city is not currently available.” The client then displays a generic booking failure. Therefore, the friendly client-side statement that the request can be submitted in an inactive city does not match server enforcement.

The separate location-validation trigger checks that the state/city pair exists, but the active-city check in `validate_new_booking()` checks the city name and active flag without matching the state. The two validations should be reviewed together so that a city name cannot be accepted against the wrong state if names ever overlap.

**Recommendation:** mark inactive options as unavailable and prevent selection/submission, or provide a waitlist/notify-me path that does not create a ride booking. Never suggest a request was recorded when the server rejected it.

The current directory snapshot contains 37 Nigerian state/FCT entries, with 27 marked active. This is configuration data only; an active flag does not prove there are enough approved drivers, staffed support or safe operating arrangements in that area.

### Step 6 — Submit booking
The client first updates the signed-in passenger's profile phone number, then inserts a pending booking with the selected service, pickup, destination, city/state, vehicle type, NGN currency and no customer-entered fare. The database validates that the booking belongs to the authenticated customer and forces status to pending and driver_id to null. The app tells the passenger that no driver has been dispatched yet.

**Positive:**
- The booking is not falsely described as an automatic dispatch.
- The server derives ownership from the authenticated user and forces a pending, unassigned booking.
- The customer does not set the fare; drivers propose offers, consistent with the intended marketplace model.

**Critical gaps:**
- The client has no in-flight submission guard or idempotency key. Repeated taps or network retries may create duplicate requests.
- The phone profile update and booking insert are separate operations. If the phone update succeeds but booking creation fails, the passenger receives a failed booking after their profile has changed.
- There is no final review of trip details before submission.
- The client resets the booking form after a successful insert, which can make it harder for a first-time passenger to retain or verify their submitted details.
- The success message says a local driver “may respond when available,” but does not give a clear next action, expected wait guidance or a reliable way to know when an offer arrives.

### Step 7 — Wait for offers and choose
The passenger booking history loads bookings and related driver offers. The existing booking architecture is a request-and-offer marketplace: eligible drivers submit fares and the passenger chooses an offer.

Prior read-only booking audit findings remain relevant:
- No server-enforced booking expiry or offer deadline was verified.
- No complete booking-scoped realtime subscription or polling refresh was verified.
- A passenger may need to refresh manually.
- Repeated booking submission is not idempotent.
- The offer lifecycle needs explicit expiry, withdrawal and stale-offer handling.

**First-trip risk:** the passenger may interpret a pending request as an active dispatch or wait indefinitely without understanding whether any driver has seen it. The screen must distinguish “request submitted,” “offer received,” “offer accepted,” “driver assigned” and “driver approaching.”

### Step 8 — Driver arrival and first completed trip
Earlier passenger/driver safety and vehicle audits found:
- Passenger identity display does not yet provide the complete desired vehicle snapshot, including vehicle colour.
- The assigned vehicle information is not guaranteed to be an immutable booking-bound vehicle record.
- Stale map markers can remain visible and the map freshness state is not continuously updated.
- Offline/reconnect handling is incomplete.
- A safety report can create in-app notification rows, but this does not prove a human team member has acknowledged it.
- An emergency dialler is not a TIMOVO-operated emergency response service.
- The complete receipt, payment and refund lifecycle still needs to be reconciled before making payment promises.

These are first-trip trust issues, not cosmetic improvements.

## 3. Prioritised findings

| Priority | Finding | Passenger impact | Recommended direction |
|---|---|---|---|
| Critical | Duplicate booking submissions are not idempotent | Multiple requests, confusion and duplicate driver responses | Add server-side request idempotency and client in-flight guard |
| Critical | Inactive-city UI contradicts server rejection | Passenger is told they can submit, then sees failure | Align UI and server; inactive means unavailable or waitlist |
| Critical | Offer/booking expiry and reliable refresh are incomplete | Passenger can wait without a clear outcome | Add enforced expiry, status refresh and clear timeout state |
| Critical | Vehicle identity is not fully booking-bound | Passenger may not recognise the arriving vehicle | Snapshot and verify exact driver/vehicle per booking |
| High | Name and phone are collected late | More friction at the moment of booking | Introduce a clear, minimal profile-completion step |
| High | Service choices lack tailored guidance | Passenger may select the wrong service or vehicle | Explain each service and adapt form fields |
| High | No final trip review step | Pickup/destination errors can go unnoticed | Add a review/confirm screen before request creation |
| High | No clear first-time waiting guidance | Passenger may assume a driver is already assigned | Explain pending status, offers and next action |
| High | Location freshness/offline state is incomplete | Passenger may trust stale location data | Show last update and delayed/unavailable states |
| High | Support acknowledgement is not verified | Passenger may believe a human is responding | Build staffed case ownership and truthful status |
| Medium | Profile completion and privacy explanations are sparse | Uncertainty about why data is requested | Explain purpose, optional fields and controls |
| Medium | Accessibility and low-bandwidth behaviour not tested | Some passengers may be unable to complete the journey | Test with assistive technology and poor connectivity |

## 4. Recommended first-time passenger flow

1. **Welcome:** explain TIMOVO in one sentence and show only services actually available in the selected area.
2. **Create account:** email and password with clear confirmation and recovery guidance.
3. **Complete essentials:** ask for name and phone when needed, explain why, keep photo optional.
4. **Choose service:** show plain-language cards for ride, parcel and delivery options with availability labels.
5. **Enter journey:** pickup and destination with address/landmark and pin confirmation; adapt vehicle/parcel questions to service.
6. **Review request:** show service, route, location, passenger/parcel details and explain the driver-offer model.
7. **Submit once:** disable repeat taps and make server retries return the same booking.
8. **Wait transparently:** show pending status, last updated time, offer deadline and a clear cancel/edit option.
9. **Compare offers:** show total fare, driver details, estimated pickup and verified status accurately.
10. **Confirm driver:** display exact driver and booking-bound vehicle details before pickup.
11. **Track safely:** fresh/delayed location state, text fallback, trip sharing consent and clear emergency instructions.
12. **Complete:** show trip completion, a truthful receipt/payment status, rating, lost-property and support routes.

## 5. Implementation sequence

### P0 — Correctness before pilot
- Fix inactive-city messaging and server/client state alignment.
- Add idempotent booking creation and an in-flight submission guard.
- Add booking and offer expiry, plus reliable passenger refresh/status updates.
- Enforce one-active-trip and concurrency-safe acceptance/cancellation.
- Bind exact approved driver and vehicle to the booking.
- Make map freshness and offline/reconnect states truthful.
- Ensure support and safety reporting has staffed acknowledgement before promising a response.

### P1 — Reduce first-use friction
- Add a short profile-completion step with name/phone purpose explained.
- Add service-specific descriptions and conditional form fields.
- Add pickup/destination confirmation and a pre-submit review.
- Add clear email-confirmation return path and preserve passenger progress.
- Improve empty, loading, error and no-offer states with one clear next action.

### P2 — Validate usability
Test on real low-cost Android devices and iPhone, slow mobile data, interrupted connectivity, screen readers, enlarged text and keyboard navigation. Conduct moderated first-time tests with passengers who have never used TIMOVO. Measure completion and confusion rather than assuming a design is intuitive.

### P3 — First-trip retention
Only after a reliable completed-trip and financial record exists, test a small funded loyalty benefit. Do not introduce reward points to compensate for an unreliable booking journey.

## 6. Acceptance tests

A first-time passenger should be able to:
- Understand that creating an account is not the same as booking a ride.
- Complete or recover email confirmation without losing the journey details.
- Know which profile fields are required and why.
- Identify whether their selected city is operational before submitting.
- Understand the difference between a request, a driver offer and a confirmed assignment.
- Submit once even when tapping twice or reconnecting after a network failure.
- See a clear outcome when no driver responds or an offer expires.
- Compare offers using total fares and accurate driver information.
- Confirm the exact vehicle before entering it.
- Identify whether location is live, delayed or unavailable.
- Find a real support route and understand whether a human has acknowledged the case.
- Receive a truthful completion receipt and payment/refund status.

## 7. Scope and limitations

This audit inspected the development-branch frontend and selected live database metadata/functions. It did not submit a test booking, create a test account, inspect passenger personal records, send email, trigger payment, contact drivers or test production behaviour. It does not establish legal compliance, real-world driver availability, email deliverability, or the readiness of support staff.

No code, schema, user data, configuration or production deployment was changed.

## 8. Final recommendation

Do not spend effort adding passenger rewards or decorative onboarding animations before the core first-trip journey is dependable. The next engineering priority should be a controlled **Passenger Booking Reliability and Availability Fix Plan** covering idempotency, inactive-city consistency, expiry, status refresh and clear no-offer handling. Then validate the flow with synthetic accounts and test bookings before any public pilot.

**The first trip is TIMOVO's first promise. Make that promise clear, safe and reliable before asking passengers to come back.**
