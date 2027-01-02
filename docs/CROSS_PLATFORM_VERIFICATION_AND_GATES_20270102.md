# TIMOVO Cross-Platform Verification and Release Gates — 2 January 2027

## Product compatibility target

TIMOVO is one product across:
- Responsive public website and authenticated passenger, driver and administrator workspaces in desktop/laptop/tablet/mobile browsers.
- Android native application.
- iPhone/iPad native application.
- Shared Supabase authentication, active-session enforcement, database, storage, payment and dispatch services.

Do not fork business rules by platform. The native apps must use the same backend and web application bundle, with platform-specific native capabilities isolated behind Capacitor plugins.

## Automated CI coverage now configured

### Browser matrix
`.github/workflows/responsive-browser-compatibility.yml` runs Playwright on Chromium, Firefox and WebKit. Each engine checks the public homepage, privacy notice and terms of service at 1440×900 desktop, 1280×800 laptop, 820×1180 tablet, 390×844 iPhone-sized and 360×800 compact Android-sized viewports. Across all three routes it checks HTTP success, horizontal overflow, responsive viewport metadata, a main content landmark, a document title and uncaught page errors.

This is public-route browser-engine and viewport smoke coverage. It does not yet automate authenticated passenger/driver/admin journeys, maps, uploads, payment flows or every form. It is not proof of compatibility on every physical device, OEM browser, assistive technology or network condition.

### Android
`.github/workflows/native-app-build.yml` installs Capacitor, prepares the branch web bundle and native location service, runs security/configuration assertions, builds a debug APK, validates the APK artifact, then installs and launches it in a hosted Android emulator. The emulator smoke test is now part of the regular workflow rather than an optional manual-only job.

The Android native location service uses a foreground location service and persistent notification. Driver presence requests are bounded by freshness/accuracy checks and stop on invalid session/authentication conditions. Do not weaken these controls to make tests pass.

### iOS
`.github/workflows/native-ios-compatibility.yml` generates the iOS project, configures the foreground location permission purpose, runs `npx cap sync ios`, installs CocoaPods dependencies, builds using the CocoaPods-integrated Xcode workspace with `CODE_SIGNING_ALLOWED=NO`, and installs/launches the unsigned app in an available iPhone simulator.

This proves simulator build/launch readiness only. It does not sign, distribute, submit to TestFlight/App Store or validate a production provisioning profile. Those distribution steps remain deferred until Apple Developer membership is affordable.

## Known feature-parity limitation

iOS driver location sharing is foreground-only. The driver must keep TIMOVO open while sharing location. iOS background location tracking is not implemented and must not be represented as available. Android has a native foreground location service. Until iOS background location is implemented with platform permission UX, battery safeguards, clear disclosure, and simulator plus physical-device tests, the two platforms do not have full driver-location parity.

## Required release gates

1. Browser matrix passes for Chromium, Firefox and WebKit.
2. Android debug APK builds, artifact validation passes, and emulator install/launch smoke test passes.
3. iOS unsigned simulator build, install and launch smoke test passes.
4. Existing security, financial, active-session, booking/dispatch, driver application, payment/refund and account regression checks pass on the same commit.
5. No production deployment, production schema change or merge occurs without explicit user approval.
6. Physical-device acceptance is completed before public native distribution:
   - Android: at least one current Android phone; verify login/logout, one-active-session, passenger booking, driver application, foreground location notification, permissions denied/revoked, network loss/reconnect, battery/background behavior and app upgrade.
   - iPhone: at least one current iPhone; verify login/logout, one-active-session, passenger booking, driver application, foreground-only location disclosure, permission denied/revoked, app suspension/resume and network loss/reconnect.
   - Browsers: current Chrome, Edge, Firefox and Safari on desktop; Safari on iPhone; Chrome on Android; at least one tablet. Verify role-specific navigation, forms, modals, maps, uploads and account persistence.
7. Verify accessibility basics: keyboard navigation, visible focus, labels, text scaling, contrast, screen-reader labels and reduced-motion behavior.
8. Verify slow/intermittent network, offline/reconnect and low-memory behavior.
9. Store signing, TestFlight/App Store submission and production distribution are separate approval gates.

## Truthful status

A passing CI result on one commit is evidence for the tests actually run on that commit; it is not a guarantee for every device. A workflow still queued or in progress is not a pass. The production site and database remain untouched by this verification work.