# TIMOVO Technical Dependency and Zero-Cost Architecture Audit
**Date:** 2026-12-09  
**Repository:** `XpensiveMide/Timovo`  
**Reviewed branch:** `feature/timovo-live-trip-map`  
**Review type:** Read-only source and configuration inspection  
**Changes made:** Documentation only; no application, database, account, payment, storage, secret, infrastructure or deployment changes.

## 1. Executive summary

TIMOVO currently has a lightweight static-web architecture: one large `index.html` file hosts the interface and most client-side JavaScript; the browser loads Supabase's JavaScript client from jsDelivr; Supabase provides authentication, database, file storage, Edge Functions and realtime; OpenStreetMap is embedded for a driver's shared location; and Paystack is called server-side by two Supabase Edge Functions for trip checkout and payment verification.

This is a reasonable low-cost prototype architecture, but it is not independent of its providers. The most important runtime dependency is Supabase: account access, booking writes and reads, driver offers, profiles, notifications, trip chat, location updates and most dashboards depend on it. If Supabase or the browser's connection is unavailable, the application cannot complete its core workflows. Realtime has a manual refresh fallback in some screens, but that does not make booking or dispatch work offline.

No AI booking endpoint, voice recognition, voice synthesis, in-app voice/video calling, route engine, geocoder, SMS provider, push-notification service or dedicated mapping SDK was found in the inspected active front-end. These remain future capabilities, not current dependencies.

The repository and code inspection found no package manifest, lockfile, build configuration, CI workflow, or checked-in deployment configuration in the root listing. The site is a static front-end, and the existing Supabase client is fetched from a floating major-version CDN URL rather than an exact version. The service worker file exists but is not registered by the page and contains a manifest filename mismatch; it currently cannot be relied on for offline operation.

**Overall conclusion:** Keep the present architecture simple and free while stabilising it. Do not add paid mapping, AI, SMS, KYC, video, analytics or hosting dependencies now. Prioritise provider-independent manual fallbacks, a pinned Supabase client release, verified backup/restore, reliable error handling, and isolated tests before adding features or launching.

## 2. What was inspected

- Full `index.html` on `feature/timovo-live-trip-map` (approximately 95 KB / 1,979 lines).
- Root repository listing and the `supabase/` and `supabase/drafts/` directories.
- `manifests.webmanifest` and `sw.js`.
- Existing README and the six HTML design prototypes.
- Live Supabase Edge Function inventory and source for `trip-payment-checkout` and `paystack-webhook`.
- Existing project-specific backup, security, payment, AI-readiness and mobile-resilience audit findings already recorded in the project documentation.

This was static inspection only. No live booking, authentication, payment, webhook, location-sharing, file-upload or realtime test was run. No secrets or secret values were read.

## 3. Current dependency map

| Layer | Observed dependency | Current purpose | Failure effect |
|---|---|---|---|
| Web hosting | Cloudflare Pages, `timovo.pages.dev` | Serves the static web app | Site may not load if hosting/DNS is unavailable; already-open browser content may remain visible but cannot complete server-backed work |
| Browser library delivery | jsDelivr, `@supabase/supabase-js@2` | Loads the Supabase browser SDK | If the CDN request fails, `window.supabase` is unavailable and the page's client initialisation fails; account and data workflows stop |
| Application backend | Supabase project `xgtqeoeuxlvqwyqyolki` | Auth, Postgres API, Storage, Edge Functions and Realtime | Core account, booking, offer, profile, chat, notification and trip workflows are unavailable |
| Database | Supabase Postgres | Users' app records, service areas, bookings, offers, trip data and payment attempts | No authoritative booking/dispatch state can be read or changed |
| File storage | Supabase Storage | Public profile photos and private driver documents | Uploads and document viewing fail; other database-backed workflows may continue |
| Realtime | Supabase Realtime | Booking, offer, notification, location and chat refresh events | Live updates stop; some screens tell the user to refresh manually |
| Map display | OpenStreetMap website embed | Displays the latest shared driver coordinates in an iframe | Map view fails or is delayed; coordinates may still be stored/read through Supabase |
| Payment provider | Paystack API | Initialises checkout and verifies successful transactions | Online payment cannot complete or be confirmed; do not treat a browser return as proof of payment |
| Device/browser | HTTPS browser APIs | Geolocation watch, file picker, UUID generation, local navigation and native telephone links | Location sharing, photo upload, or device handoff may be unavailable on unsupported/permission-denied devices |

### Dependency flow

1. The browser downloads `index.html` from Cloudflare Pages.
2. The page downloads the Supabase JS SDK from jsDelivr.
3. The page creates a Supabase client using the project URL and publishable key embedded in the front-end. The publishable key is intended for browser use; access control must come from correct database grants, RLS and server-side checks. It is not a secret key.
4. The client communicates with Supabase Auth, PostgREST/database, Storage, Realtime and Edge Functions.
5. For an accepted trip, the browser invokes `trip-payment-checkout`; that function calls Paystack's transaction-initialisation API using a server-side secret.
6. Paystack sends a webhook to `paystack-webhook`; that function validates the signature and independently verifies the transaction with Paystack before marking the payment attempt successful.
7. For active-trip maps, the browser reads stored driver coordinates and embeds an OpenStreetMap map centred on the latest point.

## 4. Front-end and repository findings

### 4.1 Single-file static application

- `index.html` contains the main page structure, inline CSS and most application JavaScript.
- The only external script tag in the active page is `https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2`.
- No front-end package manager or bundler is declared in the inspected root: no `package.json`, npm/yarn/pnpm lockfile or build configuration appeared in the root listing.
- No root `wrangler.toml`, `netlify.toml`, or GitHub Actions workflow appeared in the inspected listing. This does not prove that no settings exist in the hosting dashboard; dashboard configuration is separate from repository files.
- The active root contains `index.html`, `manifests.webmanifest`, `sw.js`, `README.txt`, design prototypes, documentation, a brand-board image and a Supabase draft SQL file. No `supabase/migrations/` directory was present in this branch's inspected tree.

**Risk:** A large single file is easy to host, but harder to review, test and change safely. A future modular build can improve maintainability, but should not be introduced as a disruptive rewrite. Preserve the existing working app and migrate incrementally after backups and tests.

### 4.2 CDN version pinning

The front-end loads `@supabase/supabase-js@2`, which selects the current compatible v2 release rather than an exact patch version. This reduces setup but means the code delivered by the CDN can change without a repository commit.

**Recommendation:** When the team next changes the front-end, pin a tested exact v2 release and record the chosen version in a small dependency register. Do not change the production page solely for this audit. The Edge Functions also import `npm:@supabase/supabase-js@2`; keep the browser and server SDK upgrade process explicit and test it before release.

### 4.3 Progressive web app and offline behaviour

- The page links to `manifests.webmanifest`.
- The service worker file's precache list refers to `./manifest.webmanifest` (singular), which does not match the actual plural filename.
- No `navigator.serviceWorker.register(...)` call was found in `index.html`.
- The service worker is therefore not activated by the inspected page. Even if registered later without fixing the filename, its install precache can fail.
- Its fetch handler only returns a cache hit or calls the network; there is no designed offline fallback screen or robust failed-request handling.

**Recommendation:** Treat the site as online-only today. Later, add a safe cached information shell only after correcting the filename and testing install/update behaviour. Never queue a booking, payment, cancellation, safety report or driver location write silently while offline. Show a clear connection state and require the user to retry a critical action.

### 4.4 Maps, routes and location

- The page uses the browser's `navigator.geolocation.watchPosition` for driver location sharing.
- It stores coordinates through Supabase in `driver_locations`.
- The passenger's map is an OpenStreetMap website iframe and a link to the larger map.
- No mapping SDK, route-planning engine, turn-by-turn navigation, distance matrix, geocoding API or address autocomplete provider was found in the active page.
- The map displays a point from the latest stored coordinate; it is not proof of continuous GPS, route calculation, road snapping, traffic-aware ETA or navigation.
- Browser permission, HTTPS, device location settings, background-tab behaviour, battery, weak data and network availability affect location sharing. The UI itself tells drivers to keep TIMOVO open while sharing.

**Zero-cost direction:** Keep manual pickup/destination entry as the fallback. Use browser geolocation only with clear permission and visible sharing state. Do not promise route ETA, turn-by-turn directions or automatic address lookup until a tested provider and its terms/costs are selected. OpenStreetMap's public map embed should not be assumed to provide unlimited guaranteed production capacity.

### 4.5 Voice, video, AI, messaging and notifications

- Trip chat is implemented using Supabase database records and Realtime subscriptions.
- No browser audio/video capture, `MediaRecorder`, `getUserMedia`, `RTCPeerConnection`, speech recognition or speech synthesis API was found in the active front-end.
- No AI provider request, AI endpoint or AI Edge Function invocation was found in the active front-end or active Edge Function inventory.
- No SMS/OTP gateway, push-notification integration or separate email-delivery vendor was identified in the inspected source. Signup/confirmation/password-reset email flows call Supabase Auth; actual SMTP/provider configuration was not verified.
- Emergency calling uses a native telephone link; it does not demonstrate that TIMOVO contacts emergency services or dispatches a responder.

**Conclusion:** AI booking, voice notes, voice/video calls, SMS and push alerts are not part of the verified current runtime architecture. Do not market these as live features until built and tested. A manual booking form and ordinary trip chat are the available fallbacks today.

## 5. Supabase and payment architecture

### 5.1 Supabase is the central runtime dependency

The inspected page accesses these principal tables or Storage buckets: `profiles`, `service_cities`, `bookings`, `notifications`, `trip_reviews`, `trip_messages`, `driver_offers`, `trip_payment_attempts`, `driver_locations`, `drivers`, `vehicles`, `driver-documents`, `driver_verification_documents`, `trip_safety_reports`, `admin_users`, and `profile-photos`.

It also invokes database functions for booking acceptance/cancellation, driver availability and service area, trip status, reviews, safety reports, assigned-driver details and administrative workflows.

A Supabase outage therefore affects much more than login. It interrupts the authoritative data and coordination layer. Realtime failure alone is less severe: some screens provide manual refresh, but refresh still depends on Supabase's database API.

### 5.2 Edge Functions and Paystack

The live project inventory returned two active functions:

- `trip-payment-checkout`: version 3, JWT verification enabled.
- `paystack-webhook`: version 2, JWT verification disabled as expected for a provider webhook endpoint; the inspected handler validates Paystack signatures and independently verifies the transaction with Paystack before updating the payment attempt.

The checkout function requires server-side configuration including the Paystack secret and Supabase service credentials. Those values were not read. If payment configuration is absent, the function returns a not-configured response rather than silently pretending payment succeeded.

**Payment dependency:** Paystack is optional to the basic concept of requesting a ride, but it is required for the currently implemented online checkout path. If Paystack is unavailable, payment cannot be completed or verified. Do not accept a screenshot or return URL as proof of payment.

Previously recorded payment review findings remain release blockers: cancellation after a successful payment is not yet connected to a complete refund workflow; checkout attempt idempotency and concurrent requests need hardening; and the app lacks a clear canonical booking-level payment summary. This dependency audit does not retest those findings.

### 5.3 Authentication email

The browser uses Supabase Auth for signup, sign-in, confirmation resend and password reset. No independent SMTP provider is declared in the front-end. Whether confirmation emails reliably arrive depends on Supabase Auth email configuration and deliverability settings, which were not verified in this read-only source audit. Do not assume Gmail is the sending provider simply because users read mail in Gmail.

## 6. Zero-cost operating model

This section distinguishes what the source shows from what must be checked in provider dashboards. It is not a claim about the user's current plan, usage or remaining quota.

| Capability | Current choice | Zero-cost position | Practical limit / caution |
|---|---|---|---|
| Static web hosting | Cloudflare Pages | Keep the existing static site and current free-eligible workflow; no paid hosting change proposed | Check actual account limits and usage in the dashboard; do not assume unlimited traffic |
| Database and Auth | Supabase | Continue the existing project and avoid adding another backend | Free-tier quotas, pausing/limits and backup constraints apply; full backup and restore are still incomplete |
| Realtime | Supabase | Reuse existing subscriptions | Connection/message limits and outages can affect live updates; retain manual refresh |
| File storage | Supabase Storage | Reuse existing buckets; minimise unnecessary uploads | Storage and egress quotas apply; keep private driver documents private and avoid storing duplicate media |
| Map | OpenStreetMap embed | No separate paid map key or routing service was found in the page | Public embed/service availability and acceptable use are not an unlimited commercial SLA |
| Payments | Paystack | No monthly payment gateway dependency was identified in the inspected function source | Transaction processing is not free when real payments occur; transaction fees and settlement terms must be budgeted before live payment launch |
| AI | None in current runtime | No AI API spend is currently evidenced by the inspected active page/functions | Do not add paid AI until a sustainable budget or a genuinely free, tested alternative exists |
| SMS / OTP | None identified in source | Avoid SMS dependency in the first controlled test; use verified email and in-app notices where appropriate | Phone OTP, bulk SMS and high-volume email may incur charges; current Auth mail delivery configuration remains unverified |
| Voice/video | None identified in source | Do not add paid calling/RTC services now | Reliable calling, recording, moderation and data usage need design and testing |
| Geocoding / routing | None identified in source | Keep manual address entry and basic point display | No route ETA or automatic address lookup can be promised without a provider |
| CI/build tooling | No package/build workflow found in root | Static files avoid a build service | Add automated checks only when they can run on an existing free allowance and do not require paid runners |

A ₦0 prototype is possible only while usage stays within the providers' free allowances and the team avoids fee-bearing operations. A commercial transport platform cannot responsibly promise lifetime zero operating cost: payment fees, data, support, insurance, compliance, safety operations and possibly mapping or communications costs must be planned before public launch.

## 7. Failure-mode and fallback plan

| Failure | What should happen | Safe fallback |
|---|---|---|
| Supabase unavailable | Block writes and clearly show service temporarily unavailable | Let users keep entered route details locally on their device only if implemented safely; do not claim a booking exists |
| Supabase Auth/email unavailable | Do not create a local fake account or bypass sign-in | Show retry/help message; preserve account recovery controls |
| Realtime disconnected | Mark live status as delayed | Manual refresh; show last-updated timestamp |
| OpenStreetMap embed unavailable | Map panel reports map unavailable | Show last coordinate and timestamp as text, if still available from Supabase |
| Device GPS denied/unavailable | Stop claiming live location | Driver can continue only if the product's safety rules permit a manual operational fallback; otherwise do not start a trip requiring tracking |
| Paystack unavailable | Do not claim payment success | Clearly show payment pending/failed and provide safe support path; no duplicate checkout without idempotency safeguards |
| CDN SDK unavailable | App should show a friendly service-load error rather than an uncaught blank failure | Consider a locally bundled, pinned SDK only as a later tested maintenance improvement |
| Weak or lost mobile data | No silent queue for critical operations | Retry only after showing the user whether the action was saved or not |

## 8. Prioritised recommendations

### P0 — before any public pilot

1. Complete a real database backup, Auth export and Storage-file backup, then prove restore in an isolated project. Current Dropbox backup folders are empty; backup and restore remain incomplete.
2. Create a separate verified test environment or an isolated restored copy. Do not test destructive or role-sensitive paths against real customer data.
3. Resolve the payment/cancellation/refund release blockers and test duplicate/concurrent checkout and webhook replay safely.
4. Fix the service-worker/manifest mismatch and either implement and test a safe offline shell or explicitly keep the app online-only. Do not imply offline booking works.
5. Test Supabase outage, Realtime outage, CDN outage, weak network, GPS permission denial and Paystack outage on actual iPhone and Android devices.
6. Keep the emergency feature's wording honest: the dialler opens; TIMOVO does not currently dispatch emergency responders.

### P1 — stability improvements, still compatible with a no-cost approach

1. Pin an exact tested Supabase JS v2 release instead of floating on `@2`.
2. Add a visible global connection/backend status and consistent retry behaviour. Do not retry booking/payment writes blindly.
3. Add explicit timestamps and stale-location labels to every location/map view.
4. Keep manual pickup/destination entry and manual booking as permanent fallbacks even if future AI booking is added.
5. Maintain a small dependency register containing owner, purpose, URL, failure impact, version, credentials location (name only, never values), free-tier assumptions and fallback.
6. Add lightweight static checks (HTML/JavaScript syntax, broken local paths, manifest/service-worker consistency) using an existing free workflow only if available. No paid runner or hosting change is needed for this audit.

### P2 — future features, only after budget and safety gates

1. AI booking: use a provider-neutral server-side interface, strict confirmation before booking writes, usage limits and manual fallback. No provider is currently connected.
2. Voice notes/calls/video: decide whether a low-cost peer-to-peer design is feasible, then add consent, abuse controls, data protection and network fallback before launch.
3. Maps/geocoding/routing: choose a provider only after comparing terms, coverage in Nigeria, attribution, quota, reliability and total cost. Do not assume a free map embed is a free routing API.
4. SMS/push: add only if a verified user need justifies the operational and delivery costs.

## 9. Release and change-control boundaries

- This audit is documentation only.
- No source code, database schema, rows, users, bookings, payment attempts, Storage objects, Auth settings, secrets, Edge Functions, Cloudflare settings, billing, infrastructure or deployments were changed.
- No live payments, test bookings, location writes, uploads, webhook replay or load tests were performed.
- Continue all development on `feature/timovo-live-trip-map`; do not merge to `main` or deploy as part of this audit.
- Existing accounts, profiles, bookings, messages and verification records must be preserved.
- Public launch remains blocked until backup/restore, security and authorization tests, payment/refund readiness, vehicle identity confirmation, safety staffing, city readiness and explicit release approval are complete.

## 10. Evidence and confidence

**Directly observed:** single-file front-end; Supabase JS CDN dependency; Supabase project URL and publishable browser key reference; Supabase tables/RPC usage; OSM iframe; browser geolocation watch; two active Supabase payment functions; Paystack API calls in those functions; no service-worker registration in the inspected page; manifest filename mismatch; no AI/audio/video APIs in the inspected page; root repository listing without package/lock/build/deployment files.

**Not established by this audit:** current Cloudflare/Supabase quota consumption or plan status; actual email SMTP provider and deliverability; provider uptime guarantees; whether dashboard-only configuration or external integrations exist outside the inspected source; real-world iPhone/Android behaviour; traffic capacity; legal/commercial operating costs.

**Final assessment:** TIMOVO can continue as a lean static web app backed by the existing Supabase project, with an OpenStreetMap display and optional Paystack checkout. The best ₦0 strategy is not to add more vendors now. It is to make the existing dependencies observable, resilient, tested and recoverable before increasing service scope or users.
