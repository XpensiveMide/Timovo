# TIMOVO phone preview checklist

This checklist is for visual review of the current Cloudflare Pages feature preview from a phone. It is not a live-service or production test.

Preview URL: https://feat-passenger-saved-places.timovo.pages.dev

Source branch: `feat/passenger-saved-places-mainline`  
Validated feature commit: `e72a57c98b5a9398ee406787de97204932e50b4c`

## Latest verified preview deployment

The feature branch commit above was deployed successfully to the Cloudflare Pages preview on 25 December 2026. The branch alias above resolves to the latest feature preview. This is a frontend preview only; it does not create an isolated Supabase backend or change production.

## Safe preview boundary

- Use this preview for visual and navigation review only.
- Do not create an account, sign in, request a password reset, upload a document, submit a booking, send a driver offer, or attempt a payment.
- Do not enter real phone numbers, addresses, passwords, vehicle plates or identity details.
- A Cloudflare Pages preview does not by itself provide an isolated Supabase staging database or deploy Supabase Edge Functions. Backend workflows require a separately provisioned and validated staging environment.
- Do not treat a successful page deployment as proof that authentication, payments, dispatch, notifications or operational services are ready.

## Phone review

1. Open the preview URL in Safari or Chrome on the phone.
2. Confirm the page loads without a blank screen, broken layout or horizontal scrolling.
3. Check the TIMOVO name, “Every Move, Elevated” message, typography, contrast and primary navigation.
4. Review the public landing page at phone width; check that sections are readable and unnecessary whitespace is limited.
5. Open and close navigation and Quick Access. Quick Access should be collapsed by default.
6. Inspect ride, motorcycle parcel and delivery descriptions. Confirm the wording does not imply nationwide live dispatch where a city/service mode is not approved.
7. Inspect the location directory. Confirm states and towns are grouped clearly and inactive locations are labelled as coming soon.
8. Inspect the booking explanation and AI-assisted booking description. It must not claim a request is dispatched or a driver is confirmed unless the backend actually confirms it.
9. Check passenger and driver workspace navigation, saved places, booking-history filters and vehicle information display.
10. Check footer, support information and policy links for missing or broken destinations.

## What this preview cannot prove

- Passenger or driver sign-in, email confirmation, account recovery or role permissions.
- Driver onboarding, document uploads, administrator review or MFA.
- Live driver availability, fare offers, passenger acceptance, vehicle binding or GPS tracking.
- Secure in-app video calling or number-private calling.
- Push notifications or automatic scheduled-ride reminders.
- Paystack checkout, webhook processing, refunds, recipient registration or payouts.
- Actual service coverage, driver supply, permits, insurance, safety support or trip operations.

Those require an isolated hosted Supabase staging environment, test accounts, staging Edge Functions and Paystack test mode. Do not use the production database as staging.

## Reporting an issue

Record the page/section, what you tapped, what you expected, what happened, and a screenshot if available. Hide personal information and credentials before sharing screenshots.
