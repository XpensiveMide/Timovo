# TIMOVO Android release readiness

Status: NOT READY FOR GOOGLE PLAY PUBLIC SUBMISSION.

## What exists today
- Capacitor 7 Android project with app ID `com.timovo.app`.
- A successfully compiled Android debug APK and unsigned Android App Bundle (AAB) from CI.
- The Android app currently loads the live TIMOVO website at `https://timovo.pages.dev/`; the local `www/` page is only an offline fallback.
- CI currently builds and checks Android only. iOS work is intentionally paused.

## Important limitations
A successful debug APK and unsigned AAB compilation prove that the Android project compiles. They do not prove real-device acceptance, production signing, Google Play upload readiness, or store approval. The app depends on the hosted website for its main experience and has not been verified offline-first.

## Required work before Google Play release
1. Confirm the canonical production URL and verify TLS, authentication callbacks, password recovery redirects, deep links and Supabase allow-list configuration. Do not change the production URL without confirming those values.
2. Test the Android app on real Android devices: login, email verification, password recovery, profile photo upload, location permissions, notifications, external links, back navigation and payment return URLs.
3. Confirm the hosted-app loading strategy and test the offline fallback. Do not present the fallback screen as the app's main experience.
4. Create a signed Android release AAB using protected signing credentials. Never commit keystores, passwords or signing keys.
5. Complete the Google Play listing, support contact, age rating, accurate Data safety disclosures, privacy policy and review credentials.
6. Run passenger and driver acceptance journeys with isolated test accounts and sandbox payments. Do not enable live payments or payouts as part of testing.
7. Submit the signed release to Google Play and wait for review approval before announcing public downloads.

## Deferred work
- iOS builds, Apple signing, TestFlight and App Store submission are paused. They must not delay Android or website work.

## Safety
- Preserve existing accounts, bookings and production data.
- Do not run unverified database migrations against production.
- Do not point test builds at live payment processing or enable live payouts.
- Do not treat CI success as real-device acceptance or store approval.
- Keep the existing TIMOVO website available throughout mobile preparation.
