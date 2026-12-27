# TIMOVO iOS and Android release readiness

Status: NOT READY FOR PUBLIC STORE SUBMISSION.

## What exists today
- Capacitor 7 dependencies and app ID `com.timovo.app`.
- An Android debug APK plus unsigned Android App Bundle compilation job, and an unsigned iOS simulator build job.
- A web app shell in `www/`, with the current native configuration loading the hosted TIMOVO website.
- CI now runs both native build jobs on pull requests that touch the app package or web entry points.

## Important limitation
A successful Android debug build or unsigned iOS simulator build is only a compilation check. It is not a signed installable release, an iPhone device test, a Google Play AAB, an App Store IPA, or store approval. The current configuration also relies on the hosted web app; it is not a verified offline-first native bundle.

## Required work before release
1. Confirm the single canonical production URL and verify its TLS, authentication callback, password recovery redirect, deep-link and Supabase allow-list configuration. Do not change the production URL until those values are confirmed.
2. Decide and implement the supported native loading strategy. Test login, email verification, recovery, profile photo upload, location permissions, notifications, external links, back navigation and payment return URLs inside both native apps.
3. Replace the placeholder `www/index.html` with a deliberately packaged, tested app bundle or document why a hosted app shell is necessary. Do not ship the current placeholder offline screen as the app's primary experience.
4. Create signed Android release builds (AAB) with protected signing credentials and test on real Android devices.
5. Configure Apple signing, bundle identifier, capabilities and provisioning; archive and upload a signed iOS build using an authorized Apple developer account; test through TestFlight on real iPhones.
6. Complete store listing assets, accurate privacy disclosures, support contact, age rating, data-safety/privacy labels, review credentials and policy checks.
7. Run the full passenger and driver acceptance journeys on real devices using isolated test accounts and sandbox payments.
8. Obtain store review approval before announcing public downloads.

## Safety
- Never commit signing keys, keystores, passwords, API secrets or provisioning profiles.
- Do not point test builds at live payment processing or enable live payouts.
- Do not treat a CI green check as device acceptance or store approval.
- Keep the existing website available during mobile app preparation.
- Public launch remains NO-GO until both platform release and operational/legal gates pass.
