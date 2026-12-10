# TIMOVO Mobile Reliability, Offline Behaviour and Accessibility Review

Date: 2026-12-09  
Scope: Static review of the development-branch `index.html`, `sw.js` and `manifests.webmanifest`. No source code, deployment, database or user records were changed.

## Executive summary

TIMOVO is responsive at a basic layout level: it includes a viewport meta tag, changes the five service tiles to two columns on narrow screens, and collapses two-column form rows to one column. However, its current offline/PWA setup is not functional, and the page has accessibility gaps that should be addressed before a public pilot.

The most concrete defect is a service-worker filename mismatch: `index.html` references `manifests.webmanifest`, while `sw.js` attempts to precache `manifest.webmanifest`. The latter file does not exist in the reviewed branch. In addition, no service-worker registration call was found in `index.html`, so the worker is not activated by the current page code even if its cache list were corrected.

## Findings

### P0 — Service worker is not registered by the page

The reviewed `index.html` contains a manifest link but no `navigator.serviceWorker.register(...)` call. The `sw.js` file therefore is not registered by the current page code.

**Impact:** The app's intended offline caching and service-worker fetch handling are not active through this page. Users should not be promised offline access or reliable background behaviour.

**Recommendation:** Decide whether TIMOVO needs installable/offline support for the pilot. If yes, add deliberate registration with update/error handling, and test it on supported iOS Safari and Android browsers. Do not cache authenticated/private API responses or location/chat data in a shared offline cache.

### P0 — Service-worker precache references a missing manifest filename

The page links to `manifests.webmanifest` (plural), which exists. The worker's `FILES` list instead includes `./manifest.webmanifest` (singular), which returned not found in the reviewed branch. The install handler calls `cache.addAll(FILES)`; a failed fetch in that list can reject the install event and prevent the worker from installing.

**Impact:** If the worker is later registered without correcting this mismatch, installation may fail rather than providing a partial cache.

**Recommendation:** Use the exact existing manifest filename consistently, and make the cache install resilient to optional assets. Add a test that checks every precache URL returns a successful response before release.

### P1 — Manifest has no application icons

The current `manifests.webmanifest` contains name, short name, start URL, display mode, background/theme colours and description, but no `icons` array.

**Impact:** Home-screen/app installation presentation may be incomplete or browser-dependent; the manifest alone does not provide a complete branded app icon experience.

**Recommendation:** Add properly sized, maskable icon assets and validate manifest requirements across target browsers. Use the approved TIMOVO brand assets; do not invent a new logo during a technical fix.

### P1 — Many form labels are not programmatically connected to inputs

The page contains visible labels, but many are written as plain `<label>TEXT</label>` without a matching `for` attribute and without wrapping the related control. A screen reader may not reliably announce the intended label when the input receives focus. Some dynamically created controls do set `aria-label`, but this is not consistent across the main booking, profile and driver forms.

**Recommendation:** Give each input/select/textarea a stable ID and connect its label with `for`. Add clear required/optional indications and associate help/error text using `aria-describedby`. Test with VoiceOver on iPhone and TalkBack on Android.

### P1 — Muted text may not meet normal-text contrast requirements

The CSS uses `--muted:#718096` on white or pale backgrounds for helper text and statuses. This colour is relatively low contrast for small 11–12px text and should be measured against each actual background rather than assumed accessible.

**Recommendation:** Run WCAG contrast checks for every text/background pair and darken muted text where required. Do not rely on colour alone to convey status or errors.

### P1 — Dynamic status feedback is not consistently announced

Some dynamic areas use text updates and a few components include `aria-live="polite"`, but there is no consistent live-region strategy for authentication errors, booking outcomes, quote updates, report submission, payment state, and driver availability.

**Recommendation:** Add persistent, appropriately scoped live regions for important asynchronous status and error messages. Use assertive announcements sparingly for urgent errors, and do not announce sensitive private details unnecessarily.

### P2 — Responsive layout is basic and needs real-device testing

The CSS changes service tiles to two columns and collapses form rows below 650px. The viewport tag does not disable zoom, which is good. But source inspection cannot confirm that every modal, long message, table-like list, map, keyboard, and dynamic panel works on the actual range of iPhone and Android screen sizes.

**Recommendation:** Test small iPhones, larger iPhones, common Android phones, portrait/landscape, browser text scaling, on-screen keyboard, slow connections and interrupted network. Verify no horizontal overflow, clipped buttons, hidden form errors or blocked modal controls.

### P2 — Keyboard focus and reduced-motion behaviour need explicit review

No dedicated focus-visible styling or reduced-motion media query was found in the reviewed stylesheet. Native browser focus may remain, but it should be deliberate and visually clear across custom buttons and service tiles.

**Recommendation:** Add a strong visible focus indicator, verify logical keyboard order, and respect `prefers-reduced-motion` if animations/transitions are introduced. Ensure every clickable tile/button works with keyboard and assistive technology.

### P2 — Offline fallback and stale-data policy are not defined

The worker's fetch handler attempts cache-first matching and otherwise fetches the network, but there is no explicit offline fallback page, cache version migration strategy, or user-facing explanation of which actions require connectivity.

**Recommendation:** If offline support is implemented, show a clear offline state and allow only safe read-only shell access. Booking creation, driver availability, live tracking, messaging, payment, identity verification and emergency reporting must clearly require a live connection unless a separately designed, secure queue is implemented. Never show stale driver location as live.

## Recommended release gates

- Fix and test service-worker registration and exact precache paths, or remove the unused worker until it is correctly implemented.
- Add valid app icons and validate the manifest.
- Connect every visible form label to its control.
- Verify colour contrast and visible focus.
- Add consistent accessible status/error announcements.
- Test VoiceOver and TalkBack.
- Test real iOS Safari and Android Chrome on slow/interrupted networks and small screens.
- Define offline behaviour explicitly; do not imply that live trips, payments, messaging or emergency support work offline.

## Evidence reviewed

- `index.html`: viewport meta tag, manifest link to `manifests.webmanifest`, responsive CSS breakpoint at 650px, labels and controls, dynamic UI elements and absence of a service-worker registration call in the reviewed source.
- `sw.js`: cache list includes `./manifest.webmanifest`; install uses `cache.addAll(FILES)`; fetch handler serves cache match or network.
- `manifests.webmanifest`: contains app name, short name, start URL, display mode, theme/background colours and description; no icon entries.
- Repository path check: `manifests.webmanifest` exists; `manifest.webmanifest`, `_headers` and `_redirects` were not found at repository root in the reviewed branch.

## Limitations

This is a source inspection, not a browser/device test or formal WCAG audit. No iPhone or Android device automation was run; no Lighthouse, axe, VoiceOver or TalkBack test was performed. No service worker was registered, no cache was installed, and no user data was accessed. The absence of root `_headers`/`_redirects` files does not rule out headers configured elsewhere in hosting infrastructure.
