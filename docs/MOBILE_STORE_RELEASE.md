# TIMOVO mobile store release checklist

This guide covers the release path for the existing TIMOVO app. The iOS and Android apps must continue to use the same Supabase project and TIMOVO account system.

## Current verified state

- Latest native build commit: `3157d6ced6cfc4730393bcc79e36464f49710699`.
- Latest verified GitHub Actions run [52147351252](https://github.com/XpensiveMide/Timovo/actions/runs/52147351252) completed successfully: Android debug build and iOS simulator build both succeeded.
- Latest iOS simulator artifact: [TIMOVO-iOS-Simulator-unsigned](https://github.com/XpensiveMide/Timovo/actions/runs/52147351252/artifacts/17990887536), 1,866,753 bytes.
- Latest Android debug APK: [TIMOVO-Android-debug](https://github.com/XpensiveMide/Timovo/actions/runs/52147351252/artifacts/17991700159), 4,090,511 bytes.
- Latest Android unsigned release AAB: [TIMOVO-Android-AAB-unsigned](https://github.com/XpensiveMide/Timovo/actions/runs/52147351252/artifacts/17991650979), 3,143,805 bytes.
- These are unsigned development artifacts. The iOS simulator app is not an iPhone-installable signed IPA; the Android AAB is not Play Store-ready.
- The iOS simulator artifact is a compile/package check only; it is not a signed, iPhone-installable IPA. The Android AAB is unsigned and not Play Store-ready.
- App bundle ID: `com.timovo.app`.
- Native callback URL: `com.timovo.app://auth/callback`.
- These are unsigned development artifacts. The iOS simulator app is not an iPhone-installable signed IPA.

## Accounts required

1. **Apple Developer Program** membership for App Store distribution and TestFlight.
2. **Google Play Console** developer account for Play testing and release.

Do not put account passwords, certificates, keystores, private keys, or service-account JSON in the repository or in chat.

## Signed release workflow status

The manual GitHub Actions workflow at `.github/workflows/native-signed-release.yml` is prepared for signed Android AAB and iOS IPA builds. It accepts a platform choice (Android, iOS, or both), checks for the required signing secrets before attempting signing, and uploads release artifacts only. It does not submit apps to either store.

The workflow has **not** been run: signing credentials and developer-account assets are not yet available. A signed release cannot be truthfully reported until the workflow completes successfully and its signed artifacts are verified.

## Android signing prerequisites

Create an upload/release keystore and keep a secure offline backup. Add these GitHub Actions repository secrets:

- `ANDROID_KEYSTORE_BASE64`: base64-encoded keystore file.
- `ANDROID_KEYSTORE_PASSWORD`: keystore password.
- `ANDROID_KEY_ALIAS`: key alias.
- `ANDROID_KEY_PASSWORD`: key password.

The release workflow decodes the keystore only on its temporary runner, configures the generated Gradle release signing configuration, builds the signed AAB, and uploads it as a workflow artifact. Never commit the keystore.

## iOS signing prerequisites

In the Apple Developer account, register the explicit App ID `com.timovo.app`, create an Apple Distribution certificate, and create an App Store provisioning profile for that App ID. Add these GitHub Actions repository secrets:

- `APPLE_CERTIFICATE_BASE64`: base64-encoded distribution `.p12`.
- `APPLE_CERTIFICATE_PASSWORD`: certificate export password.
- `APPLE_PROVISIONING_PROFILE_BASE64`: base64-encoded App Store provisioning profile.
- `APPLE_TEAM_ID`: Apple Developer Team ID.

A signed iOS archive must use the matching certificate, profile, and Team ID. Uploading to App Store Connect requires a separately configured App Store Connect API key or authenticated Transporter workflow. Keep signing materials in GitHub Actions secrets and temporary runner keychains only.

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
