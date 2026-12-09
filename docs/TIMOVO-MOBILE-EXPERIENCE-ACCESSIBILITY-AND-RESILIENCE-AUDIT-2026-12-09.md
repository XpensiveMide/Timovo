# TIMOVO Mobile Experience, Accessibility and Resilience Audit — 2026-12-09

## Scope
Read-only static review of `index.html`, `manifests.webmanifest`, `sw.js`, and the existing mobile visual-system specification on `feature/timovo-live-trip-map`.

No live browser/device session, screen reader, network throttling, iPhone Safari or Android test was run. No app code, manifest, service worker, database, account, payment, storage, infrastructure or deployment was changed. Findings below distinguish source-confirmed issues from items requiring real-device validation.

## Executive summary
The current page has a responsive foundation and a basic web-app manifest, but the inspected files do not establish a working installable/offline mobile experience.

Most important discoveries:
1. The HTML links to `manifests.webmanifest` (plural), and that file exists.
2. A service worker file `sw.js` exists, but the inspected `index.html` contains no service-worker registration. Therefore the worker is not activated by this page as currently written.
3. The worker precaches `./manifest.webmanifest` (singular), which does not match the existing manifest filename. If registered as-is, the install cache operation is expected to fail because one precache URL is missing.
4. The worker's fetch handler has no offline fallback or network-error handling. It only returns a cache hit or calls `fetch()`.
5. The booking form is generic across multiple service types and does not adapt its required fields to the selected service.
6. Many visible labels are not associated with their controls using `for`/matching IDs; only the profile-photo label is explicitly associated in the inspected static markup.
7. No explicit online/offline/reconnection handling is present in the page source. Realtime subscriptions show a manual-refresh message on channel error/timeout, but automatic recovery is not demonstrated.

## Findings

### MOB-01 — Service worker is not registered by the page
**Priority: High for offline/PWA readiness.**

The HTML links the manifest but contains no `navigator.serviceWorker.register(...)` call. A `sw.js` file exists in the branch, but merely storing the file does not register or activate it.

**Recommendation:** After backup and feature-branch implementation approval, register the worker over HTTPS with a controlled update strategy, versioned cache names, and safe activation/cleanup. Test install, update, rollback and first-visit behavior on iOS Safari and Android Chrome. Do not cache authenticated API responses or private user data in a shared shell cache.

### MOB-02 — Service-worker precache path does not match the actual manifest filename
**Priority: High; likely prevents worker installation if registration is added without correction.**

The existing manifest path is `manifests.webmanifest`, and the HTML references that plural filename. The worker's precache list contains `./manifest.webmanifest` (singular). The inspected branch has no matching singular file. Since installation uses `cache.addAll(FILES)`, a missing resource can reject the install event and prevent activation.

**Recommendation:** Use one canonical manifest filename consistently in the HTML and worker. Validate every precache URL against deployed paths before release; add a worker-install test that fails clearly if any asset is missing.

### MOB-03 — Offline fallback and reconnect behavior are incomplete
**Priority: High for mobile reliability.**

The worker's fetch handler returns a cached response or calls `fetch(request)`; it does not catch network failures or show an offline fallback. The page has no `navigator.onLine` check and no online/offline event listeners. Booking and live data rely on Supabase network requests, so a disconnected user may receive raw network errors or an unhelpful blank state. No offline booking queue should be inferred.

**Recommendation:** Add an explicit connection banner and retry affordances. Keep offline mode read-only: never queue a booking, driver offer, cancellation, payment or safety report for automatic later submission without an explicit review/confirmation step. Provide a lightweight cached help/status shell, not cached private records. Test airplane mode, weak 2G/3G, captive portals, reconnect, duplicate retry and app background/resume.

### MOB-04 — Service form is not service-specific
**Priority: High for task completion and usability.**

The current service selector offers Ride, Express, Logistics, Executive and Business, but all selections use the same pickup, destination, state, city, vehicle/delivery and phone fields. The page changes the form title, but the inspected code does not render service-specific required fields. This leaves key details unavailable for parcels, freight and business transport.

**Recommendation:** Use separate progressive forms for each service while preserving the existing booking workflow until an additive migration is safely tested. Ask only fields relevant to the selected service. Show a review summary before submission and make service, pickup, destination and coverage status explicit.

### MOB-05 — Form labels are not programmatically associated
**Priority: High for screen-reader accessibility.**

Most static form labels do not use `for` with the matching input ID and do not wrap the control. The profile-photo field is explicitly associated, but the main booking fields, account fields, and many driver fields are not. Screen readers may not announce their visible labels reliably when focusing the inputs.

**Recommendation:** Add unique control IDs and matching `for` attributes, or wrap each input in its label. Add accessible names and descriptions for dynamically created controls. Test with VoiceOver on iPhone and TalkBack on Android.

### MOB-06 — Small text and mobile touch/focus states need refinement
**Priority: Medium.**

The CSS uses 11px labels, 12px service names, and 12px supporting text. The mobile breakpoint only changes the service grid, row layout and hero padding. No explicit `:focus-visible` style or reduced-motion preference is defined. Some browser defaults may help, but they are not a documented design system.

**Recommendation:** Bring essential labels and instructions closer to the design specification's 14–16px target, keep secondary metadata readable, preserve visible keyboard focus, and ensure all interactive targets are at least 44×44 CSS pixels. Validate contrast for text, buttons, status colours and selected states. Respect `prefers-reduced-motion` if motion is introduced.

### MOB-07 — Manifest is minimal and lacks app icons
**Priority: Medium for install experience.**

The manifest has name, short name, start URL, standalone display, colours and description, but no icon entries, screenshots, shortcuts or orientation metadata. Browser install behavior varies, but the manifest alone does not establish a complete branded install experience.

**Recommendation:** Add original lightweight app icons in standard sizes and verify the installed experience on supported iOS and Android versions. Do not block core service use on installation; the website must remain fully usable in a browser.

### MOB-08 — Live updates expose a manual fallback but recovery is not proven
**Priority: Medium.**

The page subscribes to user-scoped realtime channels for bookings, notifications and driver-related changes, and shows a message when a channel reports `CHANNEL_ERROR` or `TIMED_OUT`. This is a useful fallback. The inspected code does not establish a robust retry/backoff strategy, connection-state banner or recovery after app suspension and network changes.

**Recommendation:** Implement bounded exponential reconnect with jitter, avoid duplicate channels, refresh authoritative state after reconnect, and retain a clear manual refresh control. Test long background suspension, expired sessions, reconnect storms and stale trip status.

### MOB-09 — Real-device and accessibility acceptance tests remain outstanding
**Priority: High before public pilot.**

Static source review cannot verify layout clipping, keyboard overlap, tap accuracy, browser compatibility, screen-reader behavior, geolocation permission prompts, file uploads, camera access, push notifications, battery use or map performance.

**Recommendation:** Use a no-cost device test matrix covering iPhone Safari, Android Chrome, small and large screens, portrait/landscape, VoiceOver/TalkBack, 200% text zoom, reduced motion, poor network, offline/reconnect, denied permissions and app background/resume. Record screenshots and pass/fail evidence before a pilot.

## Recommended implementation order
1. Preserve current production and finish database/Auth/Storage backup plus isolated restore.
2. Fix the manifest/service-worker path and registration on a feature branch only.
3. Add safe offline shell, connection status and reconnect behavior; do not queue sensitive actions silently.
4. Make forms service-specific with review-before-submit.
5. Correct labels, accessible names, text sizing, focus and contrast.
6. Test on actual iPhone and Android devices, including low-network and assistive technology.
7. Re-run booking, driver, payment, privacy and safety tests after mobile changes.
8. Obtain explicit owner approval before any production deployment.

## Status
- Static source audit only; no real-device or browser automation test.
- Service worker file exists but is not registered in the inspected page.
- Manifest path mismatch in the worker precache list.
- No app, database, user, payment, storage, infrastructure or deployment changes.
- Full backup/Auth/Storage backup and isolated restore remain incomplete.
- All changes are recommendations, not implemented fixes.
