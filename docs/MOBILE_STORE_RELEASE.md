# TIMOVO mobile store release checklist

This guide covers the final release path for the existing TIMOVO app. The iOS and Android apps must continue to use the same Supabase project and authentication accounts.

## Current verified state

- The native Capacitor projects generate successfully in CI.
- On the latest verified branch commit (`f626c3f4d8a39599d93055e079e5a6fe9731d5a4`), Android debug APK and unsigned release AAB generate successfully.
- The iOS simulator job for that same commit is queued; no iOS artifact has been produced for that commit yet. An earlier successful iOS simulator build belongs to an older commit and does not verify the current branch.
- The app bundle ID is `com.timovo.app`.
- The native callback URL is `com.timovo.app://auth/callback`.
- These outputs are development artifacts, not store-submittable signed releases.

## Accounts required

1. **Apple Developer Program** membership for App Store distribution and TestFlight.
2. **Google Play Console** developer account for Play testing and release.

Do not put account passwords, certificates, keystores, private keys, or service-account JSON in the repository or in chat.

## Signed release workflow status

A manual GitHub Actions workflow is prepared for signed Android AAB and iOS IPA builds. It checks for the required signing secrets before attempting signing and uploads release artifacts only; it does not submit apps to either store. The workflow has not been executed because the developer accounts and signing credentials are not yet available. Do not add credentials until the relevant developer accounts are ready.

## Android signing prerequisites

Create an upload/release keystore and keep a secure offline backup. Add these GitHub Actions repository secrets:

- `ANDROID_KEYSTORE_BASE64`: base64-encoded keystore file.
- `ANDROID_KEYSTORE_PASSWORD`: keystore password.
- `ANDROID_KEY_ALIAS`: key alias.
- `ANDROID_KEY_PASSWORD`: key password.

The release workflow must decode the keystore only in its temporary runner, configure the generated Gradle release signing configuration, build the signed AAB, and upload it as a protected workflow artifact. Never commit the keystore.

## iOS signing prerequisites

In the Apple Developer account, register the explicit App ID `com.timovo.app`, create an App Store distribution certificate, and create an App Store provisioning profile for that App ID. Add these GitHub Actions repository secrets:

- `APPLE_CERTIFICATE_BASE64`: base64-encoded distribution `.p12`.
- `APPLE_CERTIFICATE_PASSWORD`: certificate export password.
- `APPLE_PROVISIONING_PROFILE_BASE64`: base64-encoded App Store provisioning profile.
- `APPLE_TEAM_ID`: Apple Developer Team ID.

A signed iOS archive must use the matching certificate, profile, and Team ID. Uploading to App Store Connect requires a separately configured App Store Connect API key or authenticated Transporter workflow. Keep all signing materials in GitHub Actions secrets and temporary runner keychains only.

## Supabase native authentication

Before enabling native sign-in for real users, add the exact callback URL `com.timovo.app://auth/callback` to the Supabase Auth redirect URL allowlist. This is a production authentication setting and must be reviewed and explicitly approved before it is changed. Then test:

- Existing account sign-in on iPhone and Android.
- New account creation on both platforms.
- Password recovery and return to the app.
- Session persistence after closing and reopening the app.
- Signing in on one platform and using the same account on the other.

Do not create a separate mobile user database.

## Store submission checklist

- Create App Store Connect and Google Play app records for TIMOVO.
- Confirm app name, bundle/package ID, support contact, privacy policy, terms, and account deletion process.
- Complete Apple privacy disclosures and Google Play Data safety declarations accurately, including location, contact details, account data, and any analytics or diagnostics actually collected.
- Prepare required phone screenshots, store descriptions, age/content ratings, and reviewer instructions.
- Test signed builds on real devices before external testing.
- Use TestFlight and Google Play internal testing before public release.
- Do not announce store availability until both stores approve and publish the apps.

## Safety boundary

CI builds and unsigned artifacts do not prove real-device behavior or store approval. Do not merge this release work into production, change production Supabase authentication settings, enable live payments, or submit a public release without explicit approval.
