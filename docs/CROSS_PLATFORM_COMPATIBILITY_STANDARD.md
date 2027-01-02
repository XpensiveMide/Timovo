# TIMOVO Cross-Platform Compatibility Standard

**Scope:** responsive website/PWA, Android phones and iPhone. Desktop and laptop browsers are first-class clients, not afterthoughts.

## Architecture rule

- One TIMOVO product, Supabase backend, account identity, role model, session policy, service-area rules, trip/parcel lifecycle and financial source of truth.
- The website remains the responsive primary web client and must work on mobile, tablet, laptop and desktop browsers.
- Android and iOS native shells consume the same web application bundle and backend contracts through Capacitor. Native-only features must be implemented behind platform adapters, not duplicated business logic.
- Do not point development native builds at the live production website as a shortcut. Bundle the exact branch web assets into each native build.
- No platform may weaken server-side authorization, active-session enforcement, MFA/AAL2, document verification, payment idempotency or dispatch safety.

## Current platform status

| Platform | Current foundation | Current verification | Known limitation |
|---|---|---|---|
| Website | Responsive single-page web client and web manifest | Existing web/security/regression workflows | Must continue browser-width and Safari/WebKit checks |
| Android | Capacitor 7 shell, local bundled assets, native foreground location service | Android debug APK build and APK smoke test; optional emulator workflow | Background GPS requires explicit driver consent and persistent Android notification |
| iPhone | Capacitor iOS dependency/configuration is present; this branch adds generated iOS project simulator build | Unsigned iOS Simulator build in macOS CI | Driver presence currently uses WebKit browser geolocation while the app is foregrounded; native iOS background location service, physical-device permission checks and signing remain outstanding |

## iPhone work before Apple Developer membership

Do now:
1. Keep iOS project generation and unsigned simulator compilation in CI.
2. Keep shared screens, API contracts, auth/session behavior, account roles and service workflows platform-neutral.
3. Configure and test the iOS foreground location permission explanation.
4. Add WebKit/Safari compatibility checks and verify responsive layouts at iPhone and iPad sizes.
5. Add native iOS adapters for features that cannot safely rely on browser APIs, with permission-first behavior and clear user-facing status.
6. Keep app identifiers, privacy disclosures, icon assets, deep-link routing and build metadata consistent.

Defer until the membership is affordable:
- Apple Developer Program enrollment, distribution certificates/profiles, App Store Connect, TestFlight and App Store submission.
- Any signing or release upload requiring the paid membership.

Apple documents that local development and personal-device testing through Xcode do not require paid membership; TestFlight and App Store distribution do. A free Personal Team has short-lived provisioning limits, so it is not a substitute for production distribution.

## Release gates

- Shared contract tests pass for web, Android and iOS.
- Android APK build and smoke test pass.
- iOS unsigned simulator build passes; physical iPhone Safari/WKWebView checks are completed when hardware access is available.
- Browser checks cover current Chrome, Safari/WebKit, Firefox and Edge on desktop and mobile-sized viewports.
- Location permissions, foreground/background behavior, notification behavior and stale-location cleanup are verified per platform.
- No platform-specific workaround bypasses Supabase RLS or server-side policy.
- Store publication is a separate approval and is never implied by a successful CI build.

## Engineering policy

“Works on every device” means progressive enhancement and graceful fallback, not a promise that every browser exposes identical hardware APIs. Use feature detection, accessible controls, responsive layouts, secure HTTPS, bounded network retries and clear permission/error states. Treat background GPS, push notifications, payments and native sharing as platform capabilities requiring separate verification.
