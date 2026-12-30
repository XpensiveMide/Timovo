# TIMOVO phone preview checklist

This checklist is for visual review of a Cloudflare Pages preview from a phone. It is not a live-service test.

## Current preview

- URL: https://76988276.timovo.pages.dev
- Cloudflare Pages project: `timovo`
- Environment: Preview (not production)
- Branch: `product/complete-workspace-structure`
- Source commit: `d06bfd64bc9f98ccdf4123f7f860f408da3bace9`
- Deployment: successful on 2026-12-30.
- Production branch remains `main`.

Use a fresh Cloudflare Pages preview generated for the current pull request after later commits. Do not use Netlify, an old preview URL, or the production site as a substitute if a preview is unavailable.

## Safe preview boundary

- This Deploy Preview is for visual/code review only.
- Do not create an account, sign in, request a password reset, upload a document, submit a booking, send a driver offer, or attempt a payment in this preview.
- Do not enter real phone numbers, addresses, passwords, vehicle plates or identity details.
- A Cloudflare Pages preview does not by itself provide an isolated Supabase staging project or deploy staging Edge Functions. Treat authentication and all data-changing actions as unavailable unless an isolated staging backend and test credentials have been explicitly configured and verified.

## Phone review

1. Open the preview URL in Safari or Chrome on the phone.
2. Confirm the page loads without a blank screen, broken layout or horizontal scrolling.
3. Check the TIMOVO name, “Every Move, Elevated” message, typography, contrast and primary navigation.
4. Scroll through the public landing page and check that sections are readable at phone width.
5. Open and close the navigation/menu controls. Confirm they are easy to tap and do not cover important content.
6. Inspect the ride, bike and delivery service descriptions. Confirm the wording does not imply nationwide live dispatch where a city is still coming soon.
7. Inspect the location directory. Confirm states and towns are grouped clearly and inactive locations are labelled as coming soon.
8. Inspect the booking explanation and AI-assisted booking description. It must not claim that a request is dispatched or a driver is checked in real time unless those services are actually connected.
9. Check footer, support information and policy links for missing or broken destinations.

## What this preview cannot prove

- Passenger or driver sign-in and email confirmation.
- Account recovery, profile persistence or role permissions.
- Driver onboarding, document uploads, admin review or MFA.
- Live driver availability, fare offers, passenger acceptance, vehicle binding or GPS tracking.
- Phone/video calls, push notifications or automatic scheduled-ride reminders.
- Paystack checkout, webhook processing or refunds.
- Actual service coverage, driver supply, safety support or trip operations.

Those require an isolated hosted Supabase staging environment, test accounts, staging Edge Functions and Paystack test mode. Do not use the production database as staging.

## Reporting an issue

Record the page/section, what you tapped, what you expected, what happened, and a screenshot if available. Hide personal information and credentials before sharing screenshots.
