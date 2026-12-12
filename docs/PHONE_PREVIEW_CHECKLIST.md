# TIMOVO phone validation boundaries

> This document replaces the old preview checklist. TIMOVO is hosted on Cloudflare Pages, not Netlify. Do not use or share preview URLs as a substitute for a working app test.

## Current validation rule

- A static or browser-smoke deployment is not a functional staging environment.
- Do not enter real credentials, personal details, vehicle information, identity documents, or payment details into a preview deployment.
- Do not attempt sign-in, signup, password recovery, document upload, bookings, driver offers, GPS sharing, messaging, or payments in a preview.
- The current feature branch has automated mobile browser smoke coverage, but that does not validate authenticated journeys against Supabase.

## What requires real isolated staging

1. Passenger and driver signup/sign-in, email confirmation and recovery.
2. Driver identity/licence submission, private document access, administrator MFA review and vehicle approval.
3. Driver availability, location updates, nearby-driver eligibility and service-area checks.
4. Passenger booking, driver-set fare offer, passenger acceptance and exact vehicle binding.
5. Scheduled pickup timing and Nigeria WAT dispatch window.
6. Trip arrival/start/completion, participant-only messaging and location privacy.
7. Paystack test checkout, signed webhooks, duplicate delivery, refunds and settlement reconciliation.
8. Failure recovery, support escalation and safety-report handling.

## Safe phone review after staging exists

- Use only staging credentials and synthetic records.
- Confirm the passenger and driver accounts are separate and use a dedicated staging administrator.
- Confirm all uploaded documents are synthetic and stored in staging-only private buckets.
- Test each journey at phone width, then repeat critical authorization checks through the database/API test suite.
- Record the screen, action, expected result and actual result. Redact all credentials, phone numbers, addresses, tokens, plates and document contents before sharing evidence.

## Current limitation

No separate hosted Supabase staging project is currently available. The organization already uses its two active Free-plan project slots for TIMOVO and EquipMarket. Do not use EquipMarket as staging, do not add test records to production, and do not create or upgrade a project without explicit owner approval.

Until isolated staging is available, continue with branch-only automated tests and read-only production audits. Do not claim that a real passenger-to-driver journey has been tested.
