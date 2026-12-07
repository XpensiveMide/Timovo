# TIMOVO mobile security, session, browser, and connectivity reliability audit

**Date:** 2026-12-07  
**Scope:** Read-only inspection of the feature branch's browser application, service-worker and web-app manifest files, plus selected database location/profile security functions. This is a source-code audit, not a physical-device test or a live security penetration test.  
**Change status:** Documentation only. No application code, headers, auth settings, device settings, user records, or production deployment was changed.

## Executive assessment

**TIMOVO has useful foundations for account authentication and server-validated trip location sharing, but real-phone reliability and production web hardening are not yet proven.** The current browser app asks drivers to keep TIMOVO open while sharing location. It does not implement a visible browser online/offline recovery flow or page-visibility lifecycle handling in the inspected source. A service-worker file exists, but the inspected app source does not register it. No repository-level `_headers` file was present in the branch tree, so security response headers were not established by this repository review.

This audit cannot confirm behavior on iOS Safari, Android Chrome, installed PWA mode, low-power mode, backgrounded tabs, or revoked permissions without real-device testing.

## Verified controls

### Authentication and session handling
- The app uses Supabase JS v2 and a public publishable key; no service-role key was found in the inspected client initialization excerpt.
- Sign-up uses email/password and enforces a minimum eight-character password in the browser UI.
- Sign-in uses Supabase email/password authentication.
- The app calls `auth.getUser()` when refreshing account state.
- An auth-state listener updates the current user and schedules an account refresh when authentication changes.
- Sign-out calls Supabase `auth.signOut()` and reports an error if sign-out cannot be confirmed.
- Client initialization does not explicitly configure `persistSession`, `autoRefreshToken`, or `detectSessionInUrl`; the Supabase JS library defaults therefore apply. This review did not inspect the live Auth dashboard settings for email confirmation, password policy, session lifetime, MFA, CAPTCHA, or rate limits.

**Required control:** explicitly document and test the intended session behavior, email confirmation, recovery, session revocation, MFA for administrators, and rate limiting. Never rely on a client-side password-length check as the only password policy.

### Location permission and sharing
- Driver location uses `navigator.geolocation.watchPosition`.
- The app tells the driver to keep TIMOVO open while sharing.
- Location is written no more often than approximately every five seconds.
- Browser options request high accuracy, allow a maximum cached age of five seconds, and use a 20-second timeout.
- A geolocation error clears the watch, clears the in-memory trip share set, attempts to delete the driver's saved location rows, and reports whether cleanup failed.
- A failed database location write removes that booking from the active in-memory share set and attempts to delete the stale saved point.
- A deliberate stop action attempts to delete the trip location and restores the in-memory share if deletion fails.

The database trigger `validate_driver_location_write` independently requires the authenticated user to publish their own location, an approved driver account, and an assigned active trip. The customer read policy was previously audited as limited to the matching passenger/driver booking during accepted, arrived, or in-progress status.

**Important limitation:** browser geolocation is not a guaranteed background tracking service. iOS and Android may pause or throttle browser activity when the screen locks, the app is backgrounded, the browser is closed, battery saving is active, or permission is revoked. The product must show the last update time and an explicit stale/not-sharing state; it must never imply that an old point is live.

### Web app and offline shell
- `manifests.webmanifest` declares a standalone display mode and app name.
- `sw.js` defines a cache containing the app shell and manifest.
- The inspected `index.html` does not contain a service-worker registration call, so this audit cannot establish that the service worker is active for users.
- The service worker fetch handler falls back to the network for uncached requests; it does not implement offline booking, dispatch, messaging, payments, or queued mutation synchronization.
- No `_headers` file was present in the inspected repository tree. Security headers may be configured elsewhere in hosting, but were not verified here.

**Required control:** keep booking, payment, dispatch, messaging and driver availability network-authoritative. Offline mode may display a clear read-only shell and last-known information, but must not queue unsafe booking/payment/driver-state mutations for automatic replay.

## Findings and required safeguards

### P0 — Physical-device and browser lifecycle behavior is unverified
The source explicitly warns drivers to keep the app open, and no `visibilitychange`, `pagehide`, or `online/offline` listener was found in the inspected page source.

**Risk:** the passenger may see a stale location without a clear warning after the driver's phone sleeps or loses connectivity.

**Required control:** implement server timestamps and a freshness threshold, show “last updated” and “location temporarily unavailable” states, and refresh authoritative booking state on foreground/reconnect. Do not claim background tracking unless a separately reviewed native capability actually supports it.

### P0 — Security response headers were not verified
No repository `_headers` configuration file was found in the branch tree. This does not prove headers are absent at the edge, but the repository does not establish them.

**Required control:** verify deployed HTTPS and configure/test appropriate Content-Security-Policy, Strict-Transport-Security, Referrer-Policy, X-Content-Type-Options, and a restrictive Permissions-Policy. Build CSP against the actual Supabase, map, payment and asset origins; do not blindly deploy a policy that breaks authentication or maps. Geolocation should be allowed only where needed. Do not expose camera/microphone by default.

### P1 — Service worker exists but is not registered by the inspected page
The service-worker file exists, but no registration call was found in `index.html`.

**Risk:** users may assume an installable/offline experience that is not actually activated. If later registered without versioning and update controls, stale app-shell code can remain in use.

**Required control:** either remove the unused worker or deliberately register it after testing, version its cache, handle activation/update prompts, and never cache authenticated API responses, private trip data, payment state, or personal location.

### P1 — Reconnect state handling is not explicit in the inspected page
No explicit browser online/offline listeners or visibility lifecycle handlers were found.

**Risk:** realtime subscriptions and local UI may not promptly recover after network loss or tab suspension.

**Required control:** show a persistent connection state; on reconnect, re-authenticate/refresh the session as appropriate, recreate realtime subscriptions safely, and fetch authoritative bookings/offers/messages. De-duplicate events and prevent stale data from overriding newer state.

### P1 — Authentication policy and admin MFA remain unverified
Client code implements email/password flows, but live Supabase Auth security settings were not inspected. Earlier admin review also could not establish MFA enforcement.

**Required control:** verify email confirmation, secure password policy, password reset, session expiry/revocation, abuse/rate limiting, CAPTCHA where needed, and mandatory MFA for administrators. Test account takeover and lost-device response.

### P1 — Camera/microphone calling features are not implemented in the inspected page
No `navigator.mediaDevices` usage was found in the inspected app source. This is consistent with earlier audits that voice/video calling and voice-note recording remain planned rather than live.

**Required control:** do not display call/recording controls as working until permission prompts, secure signaling, participant authorization, consent, abuse reporting, recording retention, and iOS/Android tests are complete. Ask permission only at the moment the user initiates the relevant feature.

### P1 — External script and dependency integrity needs review
The app loads Supabase JS v2 from a public CDN. This review did not establish a pinned exact version, Subresource Integrity hash, dependency inventory, or automated vulnerability scan.

**Required control:** pin a tested dependency version, evaluate SRI where compatible, maintain a dependency update process, and test updates in staging before production.

## Required real-device test matrix

Test current supported iOS Safari and Android Chrome, plus installed PWA mode only if deliberately supported:

1. Fresh sign-up, email confirmation, login, logout, password reset and session expiry.
2. Refresh page while signed in; confirm correct user state and no cross-account data leakage.
3. Revoke geolocation permission during an active trip.
4. Turn off location services and test denied, unavailable and timeout errors.
5. Lock screen, background app, switch apps, and return after several minutes.
6. Lose Wi-Fi/mobile data and reconnect; confirm stale location is clearly marked and server state is refreshed.
7. Force-close browser and reopen; confirm no false “live” status.
8. Switch from Wi-Fi to mobile data while realtime chat and trip updates are active.
9. Test low-power mode, low battery, weak signal and delayed GPS.
10. Verify passenger sees exact last-update time and never mistakes a stale point for current position.
11. Confirm location rows are removed or expire under the approved retention policy after trip end, including when client cleanup fails.
12. Test sign-out and account switching on a shared phone.
13. Verify browser back/forward, refresh and deep-link payment return do not duplicate or misrepresent payment state.
14. Verify camera/microphone permissions are not requested before the relevant feature is launched.
15. Verify deployed security headers with a browser/network inspection tool.

## Safe implementation order

1. Complete database and Storage backups and prove a restore.
2. Verify live Supabase Auth settings and production edge response headers.
3. Add visible connection and location freshness states; refresh authoritative state on reconnect/foreground.
4. Establish a server-side stale-location expiry/retention process independent of browser cleanup.
5. Decide whether the service worker is supported; if so, register and test a strictly static app-shell cache only.
6. Pin and audit third-party dependencies.
7. Complete iOS/Android real-device tests for permissions, sleep/background behavior, reconnects and session lifecycle.
8. Only then consider native background location or voice/video capabilities as separate, consent-driven features.

## Explicit non-changes

- No user sessions, auth settings, passwords, tokens, or profile records were accessed.
- No live GPS coordinates or location rows were queried.
- No device permissions were requested.
- No app code, service worker, manifest, hosting headers, or Supabase configuration was changed.
- No deployment or launch occurred.

## Release gate

**Do not claim reliable background tracking, offline booking, or production-ready mobile behavior until device tests, stale-location handling, reconnect recovery, session security, and deployed security headers are verified.**