# TIMOVO release integration

Target: one TIMOVO transport platform with the existing Cloudflare Pages website and Android app using the same Supabase project and account system.

## Current verified state
- Production website: https://timovo.pages.dev/ — latest production deployment was confirmed successful.
- Public driver registration CTA is present on production main.
- Android debug APK and unsigned AAB compile successfully with Java 21 in GitHub Actions.
- Android app ID: `com.timovo.app`; the current Capacitor shell loads `https://timovo.pages.dev/`.
- Integration branch: `integration/full-release-candidate`; draft PR #135 is not merged.
- All 18 workflows on the Android build commit passed. The subsequent integration validation passed its Paystack helper, source regression and isolated parcel database checks.
- No production database migrations or Edge Function deployments were performed.
- iOS development, signing and App Store preparation are paused.

## Work sequence
1. Keep the Cloudflare Pages production site available and preserve existing accounts and data.
2. Finish Android app loading, authentication, profile, driver registration, booking and location acceptance on a real Android device.
3. Create a signed Android release AAB using GitHub Actions secrets; run internal testing in Google Play Console.
4. Complete website and Android operational/legal acceptance before enabling real rides or live payments.
5. Review each candidate database migration against the actual production schema before any separately approved production migration.
6. Merge and deploy only after the full candidate is reviewed and production compatibility is established.

## Store and operations gates
- Unsigned CI artifacts are not Play Store submissions.
- Android requires a signed AAB, real-device testing, store listing and Google Play review.
- Driver registration is not the same as approval to dispatch. Verify drivers, vehicles, insurance, permits, support and emergency response before enabling rides in any city.
- Keep live payment processing and driver payouts disabled until separately verified and approved.
- Do not claim public ride operations or app-store availability until the corresponding approvals and evidence exist.

## iOS
Paused. Do not run iOS builds, request Apple signing credentials, or let iOS work delay Android or website completion.
