# TIMOVO Android release checklist

Status: Android compilation passes. Google Play public submission is not ready yet.

## Verified current state
- Android debug APK and unsigned AAB compile successfully on GitHub Actions with Java 21.
- Package ID: `com.timovo.app`.
- Capacitor currently loads the live TIMOVO website at `https://timovo.pages.dev/`; `www/` is only the offline fallback.
- The debug APK is a development build. The unsigned AAB is not upload-ready for Google Play.
- Real-device acceptance has not yet been recorded. CI source checks are not device testing.
- iOS builds, signing and App Store work are paused and must not delay Android or website work.

## Android signing workflow
The manual workflow `.github/workflows/native-signed-android.yml` builds and uploads a signed AAB only. It does not publish to Google Play.

Before running it, create a secure Android upload keystore and keep an offline backup. Add these GitHub Actions repository secrets:
- `ANDROID_KEYSTORE_BASE64`: base64-encoded keystore file.
- `ANDROID_KEYSTORE_PASSWORD`: keystore password.
- `ANDROID_KEY_ALIAS`: key alias.
- `ANDROID_KEY_PASSWORD`: key password.

Never commit or paste signing materials into source code, issues, or chat. The workflow checks that all four secrets exist, uses them only on its temporary runner, builds the signed AAB, uploads the artifact, and removes the temporary keystore.

## Device acceptance required
Install the debug APK on a real Android phone and test:
- Existing account sign-in and sign-out.
- New account registration and email verification.
- Password recovery and return to TIMOVO.
- Session persistence after app close/reopen.
- Profile edits and avatar upload, including refresh/reopen persistence.
- Passenger booking flow, booking status refresh and cancellation.
- Driver registration, document upload and application status.
- Location permission, map/location behavior and denial/retry.
- Back navigation, external links, keyboard layout and weak/offline network behavior.
- Payment return URL in test mode only; do not enable live payments or payouts.

The app uses the live hosted website, so these tests must verify that native WebView behavior works correctly and does not bypass existing authentication/security checks. Do not use real passenger trips or production payment transactions for acceptance.

## Google Play submission
1. Create the Google Play Console app record for TIMOVO.
2. Complete store description, screenshots, support contact, privacy policy, age rating, account deletion route and accurate Data safety declarations.
3. Add the four signing secrets to GitHub Actions, then run the signed Android workflow manually.
4. Verify the resulting signed AAB and upload it to Play Console internal testing.
5. Complete internal testing and Play review before public release.

## Safety boundaries
- Preserve existing accounts, bookings and production data.
- Do not change production Supabase auth redirects or run unverified migrations as part of Android signing.
- Do not enable live payments or payouts during testing.
- Do not announce Play Store availability before approval.
- iOS remains paused.
