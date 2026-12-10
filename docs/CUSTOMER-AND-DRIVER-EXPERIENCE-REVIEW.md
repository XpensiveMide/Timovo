# TIMOVO Customer and Driver Experience Review

**Date:** 7 December 2026  
**Scope:** Static source review of the feature-branch web app and comparison with production main.  
**Reviewed branch:** `feature/timovo-live-trip-map`  
**Production status:** Main was not changed. No deployment or live user test was performed.

## Executive summary

The feature branch has the core screens for customer booking, driver onboarding, driver fare offers, trip progress, chat, live location, payment handoff, safety reports and admin review. The booking screen clearly states that the driver sets the fare, and it tells customers that submitting a request does not dispatch a driver.

The most important customer-experience risk is that several asynchronous form actions do not consistently disable their submit buttons or catch unexpected network exceptions. A failed network request can leave users uncertain whether a booking, vehicle registration, driver application or other action succeeded. The app is a responsive single-page web app, not a native iOS/Android app; it still needs real-device testing.

## What is present

### Customer
- Account registration, sign-in, password recovery and profile editing.
- Ride, Express, Logistics, Executive and Business service selections.
- Pickup, destination, state, city, vehicle/delivery type and contact number.
- Driver-set fare flow: the passenger submits a request without proposing a fare; driver offers a price and passenger accepts.
- Booking history, notifications, trip status, assigned-driver details, payment checkout, trip chat, safety reporting and trip reviews.
- A clear message that no driver is automatically dispatched on booking submission.

### Driver
- Driver application and pending-verification status.
- Operating state/city selection and vehicle arrangement.
- Vehicle registration and private verification document upload.
- Online/offline availability, local pending booking requests, driver-set fare offers, active trip controls, completed-trip ratings, chat and live-location sharing.
- The server independently checks driver eligibility and offer acceptance, as recorded in the earlier fare and driver verification audits.

### Admin
- Driver application/document review, safety report visibility and service-area activation controls.
- Sensitive operations call server-side RPCs or rely on admin-only RLS policies; hiding the dashboard alone is not the security boundary.

## Issues and recommendations

### 1. Booking submission needs stronger duplicate-submit and recovery handling — high priority
The customer booking handler updates the profile phone number and then inserts the booking. It does not disable the booking submit button during the request and does not wrap the complete operation in a try/catch. Repeated taps or a transient network failure can leave the customer unsure whether a request was created. Add an in-flight guard, restore button state in a `finally` block, use an idempotent request key or safe duplicate detection, and show a clear recovery path that checks booking history before the user retries.

### 2. Driver application and vehicle registration need resilient submission handling
The driver application and vehicle registration handlers do not consistently disable their buttons or catch thrown network exceptions. Add pending states, field validation, try/catch/finally and a refresh/reconciliation step after uncertain responses. Do not create duplicate vehicle rows on retries.

### 3. Driver offer submission has basic validation but needs safer retry behavior
The fare input enforces a minimum of ₦100 in the UI and the database validates offers. The send button is disabled during the request, which is good. However, add a maximum sensible fare policy or review workflow, clear currency formatting, explicit handling for an already-existing offer, and refresh the current booking/offer state after a timeout rather than inviting repeated submissions.

### 4. Driver verification uploads need clearer recovery
The UI validates PDF/JPG/PNG and a 10 MB maximum, but the Storage bucket itself currently has no size/MIME restriction (see the privacy review). The frontend attempts to delete an uploaded file if metadata insertion fails, but the inspected Storage policy set did not show driver object-delete permission. Add server-enforced bucket limits, a robust orphan cleanup path, upload progress, retry guidance, and clear document review status.

### 5. Error messages expose raw backend details
Several customer and driver paths append raw Supabase error messages to the interface. These can confuse users and sometimes reveal internal implementation details. Log technical details safely for administrators while presenting consistent, actionable messages to customers. Never log access tokens, signed URLs, identity document contents or payment secrets.

### 6. Mobile and accessibility details need a dedicated pass
The source has some accessible labels (for example trip chat and rating controls), but many visible labels are not explicitly associated with input IDs using `for`/ `id`; dynamic status messages do not consistently use live-region semantics. Add semantic labels, keyboard focus states, visible focus indicators, screen-reader announcements for asynchronous results, adequate tap targets, and support for zoom/text scaling. Test narrow iPhone Safari and Android Chrome layouts, including keyboard-open forms and long error messages.

### 7. Service coverage wording can be clearer
The customer form says an area may be enabled while driver availability varies, and it correctly warns that no driver has been dispatched. Keep that distinction prominent. Do not advertise nationwide ride availability until each area has approved drivers, vehicles, support coverage and operational readiness.

### 8. Service selection should not imply unsupported fulfilment
The screen offers several service categories and vehicle types, but a selectable category is not proof that dispatch, pricing, delivery tracking or operational support exists for that service. Before activation, define service-specific eligibility, vehicle matching, quote rules, cancellation and proof-of-delivery workflows. Hide or label services that are not yet operationally supported.

### 9. Admin dashboard should avoid unnecessary identifiers
The admin document review screen displays driver UUIDs and report/booking UUIDs. These are useful for troubleshooting but not needed for routine human review. Prefer a limited case reference and relevant operational context; keep raw identifiers in restricted technical logs.

### 10. No end-to-end usability evidence yet
The source review cannot establish that sign-up emails arrive, password recovery works on iPhone, GPS permission prompts behave correctly, realtime updates reconnect, map tiles load, Paystack test checkout returns correctly, or the driver/passenger flow completes on real devices. These require controlled test accounts and explicit end-to-end tests.

## Required test scenarios

1. New customer registration, email confirmation, login, logout, password recovery and password update on iPhone Safari and Android Chrome.
2. Booking form validation, network loss during submission, repeated tap, refresh after uncertain submission, inactive service area, and no-driver-available state.
3. Driver application, location setup, vehicle arrangement, vehicle registration, document upload, document rejection/resubmission and approval.
4. Driver goes online, sees only matching local requests, sends one fare, passenger accepts, competing driver loses, and both parties see the same agreed fare.
5. Trip accepted → arrived → in progress → completed, including cancellation, network loss and recovery.
6. Passenger/driver chat, live location permission denied, GPS stale, stop sharing, realtime disconnect/reconnect, completion cleanup.
7. Payment test-mode success, failure, duplicate click, delayed webhook, wrong amount/reference/currency, and retry after uncertain response.
8. Safety report, emergency assistance wording, notifications, review submission and admin review.
9. Keyboard-only navigation, VoiceOver/TalkBack, large text, contrast, narrow screens, and slow/unstable mobile network.

## Release gate

Do not merge or deploy based on this static review alone. First fix duplicate-submit/retry and exception handling, complete mobile accessibility work, test all critical flows on real devices, resolve the payment and privacy audit blockers, and verify a database plus Storage backup/restore. Keep the production main branch and live site unchanged until release approval.

## Limitations

This is a source-code usability review, not a browser automation run, native app test, accessibility certification, load test, or live payment test. The reviewed feature branch has not been merged or deployed. No user-facing code or production data was changed.
