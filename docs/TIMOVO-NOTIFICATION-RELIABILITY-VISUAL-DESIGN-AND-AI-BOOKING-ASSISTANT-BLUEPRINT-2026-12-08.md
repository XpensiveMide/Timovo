# TIMOVO Notification Reliability, Product Design System and AI Booking Assistant Blueprint

**Date:** 8 December 2026  
**Repository:** `XpensiveMide/Timovo`  
**Branch:** `feature/timovo-live-trip-map`  
**Status:** Read-only technical audit and product/design blueprint  
**Change boundary:** Documentation only. No code, database, notification provider, AI provider, user data, staff accounts, hosting, payment, or deployment changes.

---

# Part A — Notification reliability and delivery truth

## 1. Executive decision

TIMOVO has a working in-app notification foundation, but the current implementation does not prove that notifications are actively delivered to a user's device or that urgent alerts reach a staffed human. The next implementation should add a reliable, observable delivery pipeline while preserving the existing `notifications` table and all existing user and booking records.

**Do not treat database insertion, Realtime publication, provider acceptance, device delivery, user reading and human acknowledgement as the same event.** They are distinct stages and must be shown truthfully.

## 2. Read-only findings

The review examined the development-branch `index.html`, Supabase table metadata, RLS policy metadata, notification trigger definitions and Realtime publication membership. No notification body records, user message content or personal data were queried.

### 2.1 Confirmed foundation

- `public.notifications` exists with `id`, `user_id`, optional `booking_id`, `notification_type`, `title`, `body`, optional `read_at` and `created_at`.
- RLS is enabled.
- The inspected policies permit users to read their own notifications and mark their own notifications as read.
- `notifications` is included in the `supabase_realtime` publication.
- A booking status trigger creates notifications for the customer and assigned driver on selected status changes: accepted, arrived, in progress, completed and cancelled.
- A trip-message trigger creates a generic notification for the other trip participant.
- A safety-report trigger creates a receipt notification for the reporter and an alert notification for each user in `admin_users`.
- The browser loads the latest 30 notifications for the signed-in user, calculates unread count and provides a mark-as-read action.
- A Realtime subscription was found for trip messages; the inspected frontend did not show an equivalent notification-table subscription.
- No browser push registration, push permission flow, device-token registry, SMS/email delivery service, delivery-attempt ledger or provider delivery receipt was demonstrated in the inspected frontend/database metadata.

### 2.2 Important distinctions

- Realtime publication membership means the table can be published; it does not itself subscribe a client or guarantee an alert appears.
- A database trigger inserting a notification does not prove an external push was sent.
- A push provider accepting a request does not necessarily prove the operating system displayed it.
- A notification being marked read does not prove the user saw it at the moment it mattered.
- An admin notification row does not prove a safety case handler has acknowledged the case.
- The current safety receipt says the team will review the report; that wording must not imply a staffed human has received it unless a human acknowledgement is recorded.

## 3. Notification classes and priority

| Class | Examples | In-app | Push | SMS/voice fallback |
|---|---|---|---|---|
| P0 safety | Immediate danger report, critical safety duty alert | Yes | Required if device registration and consent/legal basis exist | Only through a verified, staffed and approved escalation process |
| P1 urgent operations | Serious incident, identity mismatch, urgent stranded user | Yes | Yes | Based on risk, staffing and consent |
| P2 trip-critical | Driver accepted, driver arrived, trip started, cancellation, pickup change | Yes | Yes | Optional fallback for critical events |
| P3 service | Booking receipt, routine update, payment status | Yes | User preference | No default SMS |
| P4 engagement | Promotions, tips, loyalty, service discovery | In-app | Opt-in only | No |

Safety notifications must never be suppressed by marketing preferences where the notification is necessary and lawful for safety operations. Marketing must never be disguised as a safety notification.

## 4. Delivery state machine

Each delivery attempt should move through explicit states:

1. `created` — business event exists.
2. `queued` — durable delivery job is waiting.
3. `claimed` — a worker has acquired the job with a lease.
4. `provider_accepted` — provider accepted the send request.
5. `device_delivered` — only where the provider/platform supplies a reliable delivery receipt.
6. `opened` — only where a supported client signal exists.
7. `human_acknowledged` — a named human has accepted a safety/operations case.
8. `retry_scheduled` — transient failure with next retry time.
9. `failed_permanent` — invalid token, revoked permission or non-retryable response.
10. `expired` — event is no longer useful and must not be delivered late.
11. `cancelled` — explicitly superseded or cancelled with a reason.

Never use `delivered` as a synonym for provider accepted. Never use `read_at` as a substitute for provider delivery. Keep the original event timestamp and deadline through retries.

## 5. Recommended architecture — additive and idempotent

Preserve `notifications` as the user's in-app inbox and historical record. Add a durable event/outbox pipeline only after code review, migration provenance, backup and test-environment verification.

Potential additive entities (design candidates, not a mandate to create all):
- `notification_events`: canonical business event ID, event type, aggregate reference, recipient, created time, deduplication key and safe payload reference.
- `notification_delivery_jobs`: event ID, recipient, channel, priority, state, attempt count, next attempt, lease, expiry and last error code.
- `notification_delivery_attempts`: job ID, provider, provider request ID, attempt time, response class, accepted/delivered timestamps and sanitized error.
- `user_notification_preferences`: per-channel opt-in, quiet hours, language and accessibility preferences; separate mandatory safety policy.
- `user_devices`: opaque device identifier, platform, push token encrypted at rest, app version, permission state, last seen, revocation timestamp.
- `staff_alert_acknowledgements`: case/event ID, duty owner, acknowledgement time and escalation history.

The current `notifications` table should remain the user-facing in-app record. A notification event and multiple channel attempts may map to one inbox row. Avoid duplicate inbox rows when a job retries.

### 5.1 Outbox and worker

- Create the business event and outbox record atomically in the same database transaction.
- Use a worker/Edge Function to claim jobs using a lease and process them.
- Use a stable idempotency key per event, recipient and channel.
- Retry transient errors with bounded exponential backoff and jitter.
- Stop retrying invalid tokens and revoke them.
- Enforce expiry for time-sensitive trip events.
- Record provider references and sanitized failure classes.
- Do not include full trip location or sensitive safety-report narratives in push payloads.
- A client should fetch authorized details after opening the notification.
- Dead-letter repeated failures and alert operations for P0/P1.
- Reconcile stuck leases and jobs after worker restarts.

### 5.2 Event correctness

- Booking status notifications should be emitted only for valid state transitions.
- Duplicate trigger invocation or worker retry must not create duplicate alerts.
- A cancellation event should identify the correct booking and authorized recipient.
- A trip-message alert should not expose message content on a lock screen.
- Safety report notifications must avoid disclosing the reported person's identity or confidential allegation.
- Admin safety alerts must go to the currently authorized, on-duty case queue, not indiscriminately to every dormant admin account.
- If no safety handler is on duty, the interface must say so and use the verified emergency guidance; it must not claim that a human is watching.

## 6. Realtime and foreground experience

- Subscribe the authenticated client to INSERT events on `notifications` filtered by the signed-in user's ID.
- Reconnect with backoff and resynchronize the latest inbox after reconnect.
- Use a single shared subscription per signed-in session; remove it on logout/account switch.
- Handle duplicate/out-of-order events by notification ID and creation timestamp.
- Keep polling or explicit refresh as a fallback if Realtime is disconnected.
- Show an unobtrusive in-app toast for normal events; reserve prominent interruption for truly urgent events.
- Use accessible screen-reader labels, vibration/haptics only with platform support, and respect OS focus/quiet settings except for legally permitted critical alert entitlements.
- Provide notification preferences for non-critical channels and event categories.
- Show unread count and last update without blocking the booking screen.

## 7. Push, SMS and email controls

Push:
- Request permission at a meaningful moment with a clear explanation.
- Do not request permission immediately at first launch before value is shown.
- Support token rotation, logout revocation, reinstall and multiple devices.
- Never put personal data, exact pickup coordinates, sensitive allegation details or full payment details in a push payload.
- Test iOS and Android separately; browser push is not equivalent to native mobile push.

SMS:
- Use only verified providers and sender identities approved in each country.
- Consent, opt-out and transactional-message rules must be reviewed locally.
- Limit content to a safe event summary and authenticated deep link/reference.
- Avoid SMS for sensitive safety details.

Email:
- Use for receipts, case updates and non-urgent account notices where verified.
- Verify sender domain, SPF, DKIM and DMARC.
- Keep sensitive evidence out of email attachments.

## 8. Security, privacy and abuse resistance

- RLS must ensure users can read only their own inbox.
- Clients must not insert notifications for arbitrary recipients.
- Delivery jobs and device tokens must not be exposed through public client APIs.
- Use server-side authorization for device registration, revocation and staff alerts.
- Restrict staff alert visibility by role, assignment and duty status.
- Encrypt device tokens and restrict secret/provider credentials.
- Rate-limit notification creation and delivery.
- Prevent push-token enumeration and notification spam.
- Audit staff access to safety notifications.
- Apply retention limits and data minimization to device and delivery metadata.
- Avoid third-party analytics payloads that disclose exact routes or sensitive case categories.

## 9. Observability and service levels

Measure by event class, channel, platform, city and provider:
- Event-to-queue latency.
- Queue wait time.
- Provider acceptance rate.
- Device delivery receipt rate where supported.
- Open rate where supported.
- Permanent token failure rate.
- Retry and dead-letter rate.
- Duplicate notification rate.
- P0/P1 duty alert-to-human acknowledgement.
- Realtime disconnect duration.
- Time to recover after provider outage.

Proposed internal pilot targets, subject to load test and provider capability:
- P2/P3 in-app inbox event visible after refresh within 5 seconds at p95 when backend healthy.
- P2/P3 push provider submission within 15 seconds at p95 when device token is valid and provider healthy.
- P0/P1 staff alert created and placed into durable queue immediately; a human acknowledgement target may be published only when a staffed rota is active.
- No lost event after a worker crash; outbox reconciliation must recover it.
- No duplicate user-visible event after retries.

These are design targets, not measured current performance or guarantees.

## 10. Failure and recovery playbooks

- **Push provider down:** retain queued jobs, use bounded retries, show in-app inbox on next refresh, invoke SMS fallback only for approved critical events.
- **Realtime disconnected:** reconnect, backfill missed events from inbox and show last-sync status.
- **Device token invalid:** mark token invalid; do not retry indefinitely; ask user to re-enable notifications in settings.
- **No staff on duty:** do not send an alert into a black hole; record unstaffed state and show honest emergency guidance.
- **Database unavailable:** preserve external emergency guidance; queue only through a separately approved durable mechanism if available; do not claim report submission succeeded until acknowledged.
- **Duplicate event:** idempotency key and unique constraint prevent duplicate user-facing delivery.
- **Worker outage:** lease expiry and reconciliation recover queued jobs without losing deadlines.

## 11. Launch gates

- [ ] End-to-end tests for booking, cancellation, driver arrival, trip start, completion, trip messages and safety reports.
- [ ] iOS and Android device-token registration, rotation and revocation tested.
- [ ] Realtime subscription, reconnect and backfill tested.
- [ ] Push provider acceptance distinguished from device delivery.
- [ ] Retry, deduplication, expiry and dead-letter handling tested.
- [ ] Notification RLS and recipient authorization tested.
- [ ] P0/P1 alert acknowledged by a real on-duty human in a live rota exercise.
- [ ] Out-of-hours wording and emergency fallback verified.
- [ ] No sensitive data exposed in lock-screen previews.
- [ ] Provider, privacy, legal and country-specific messaging review completed.
- [ ] Monitoring and incident ownership active.

---

# Part B — TIMOVO visual identity, interface and service experience

## 12. Design objective

TIMOVO should feel like a premium, dependable mobility and services platform while remaining affordable, welcoming and fast on ordinary phones and mobile data.

The interface should not look like a clone of Bolt or inDrive. Learn from their useful patterns:
- inDrive: transparent choice, clear offers, user agency, flexible service categories and a marketplace feel.
- Bolt: focused booking steps, map-first orientation, clear driver/vehicle information, strong hierarchy and safety tools close to the active trip.

TIMOVO's design signature should be **calm confidence**: clean maps, generous spacing, readable type, strong contrast, carefully controlled motion, recognizable service illustrations and simple language.

## 13. Brand and visual system

### 13.1 Brand promise

**TIMOVO — Every Move, Elevated.**

A single account and a consistent experience across rides, courier, freight/logistics, executive transport and approved business services.

### 13.2 Proposed palette

Use the premium obsidian/champagne direction already established for the brand, with a restrained operational accent for status and map information.

| Token | Proposed colour | Purpose |
|---|---|---|
| Obsidian | `#17191C` | Primary brand/background surfaces |
| Graphite | `#252A30` | Cards, navigation and dark surfaces |
| Champagne gold | `#C9A66B` | Brand highlights, premium actions and selected states |
| Warm ivory | `#F7F4EE` | Main light background |
| Pure white | `#FFFFFF` | Cards and form surfaces |
| Deep ink | `#20242A` | Primary text on light surfaces |
| Muted slate | `#68717D` | Secondary text |
| Success green | `#21865B` | Confirmed/success status only |
| Warning amber | `#B97820` | Caution/pending |
| Danger red | `#C43D3D` | Destructive/urgent status |

Gold is a brand accent, not the only way to communicate status. Use text, icon and contrast together. Maintain WCAG AA contrast for normal text and test the actual palette.

### 13.3 Typography

- Use a highly readable system sans-serif for the app interface.
- Use a distinctive display face sparingly for marketing/brand moments, not dense booking forms.
- Use tabular numerals for fare, ETA, distance and driver earnings.
- Avoid tiny grey text, all-caps labels everywhere and decorative scripts.
- Support dynamic text sizing and screen readers.

### 13.4 Iconography and illustration

- Use one consistent rounded line-icon family with consistent stroke weight.
- Use custom service illustrations for Ride, Express, Logistics, Executive and Business.
- Avoid mixing emoji, unrelated clip-art and multiple icon styles in the production UI.
- Use real, permissioned photography for vehicle classes and driver onboarding.
- Use illustrations for empty states, onboarding and service explanation; never use decorative images that obscure booking controls.
- Keep driver and vehicle photographs authentic and current; never use generated images as proof of a real driver or vehicle.

### 13.5 Background design

The background must support the task, not compete with it:
- Home screen: clean warm-ivory surface with a restrained map occupying the upper area and a solid booking sheet.
- Active trip: full map with high-contrast route and a stable bottom sheet.
- Service hub: subtle abstract route-line pattern or faint geometric texture behind service cards, low opacity and no interference with text.
- Dark mode: obsidian/graphite surfaces, warm ivory text, champagne highlights.
- Avoid full-screen busy gradients, high-noise textures, glass effects that reduce legibility, and large background photos behind forms.
- Use motion only to explain a transition, route, status or progress; respect reduced-motion preferences.

## 14. Navigation and information architecture

One account, clear role modes, consistent service discovery.

**Passenger bottom navigation**
1. Home
2. Activity
3. Services
4. Wallet (only when supported and legally approved)
5. Account

A persistent AI assistant entry is available from Home and Services, but it must not cover the main booking action.

**Driver bottom navigation**
1. Requests
2. Active trip
3. Earnings
4. Performance
5. Account

Safety/help is accessible during every active trip, not buried in account settings.

**Operations dashboard**
- Live operations overview.
- Bookings and dispatch.
- Drivers and verification.
- Safety and support queue.
- Notifications/delivery health.
- Service areas and city readiness.
- Payments/reconciliation (restricted roles).
- Audit and analytics.

Role-specific information must not be mixed in ways that expose passenger data to drivers or driver-sensitive records to passengers.

## 15. Passenger home screen

Recommended composition:
1. Top greeting and current city/location status.
2. Main destination field: **Where are you going?**
3. Pickup selector with a visible location-accuracy indicator.
4. Compact service cards with clear labels and accessible illustrations.
5. Saved places and recent journeys.
6. AI assistant card: **Tell TIMOVO what you need.**
7. Current booking card, if one exists.
8. Bottom navigation.

Do not place advertising or promotional carousels above the primary booking field. Show availability honestly; never imply that a driver is nearby if no verified availability data exists.

## 16. Booking design

### 16.1 Standard ride journey

1. Enter or speak destination.
2. Confirm pickup pin and pickup notes.
3. Select service/vehicle class.
4. Show estimated route, fare guidance and availability.
5. Passenger reviews booking details.
6. Driver proposes fare under the TIMOVO fare model.
7. Passenger compares driver offers with fare, ETA, vehicle, verification and rating context.
8. Passenger selects an offer and confirms.
9. Show exact assigned driver and vehicle details.
10. Use a pickup verification code where enabled.
11. Show active route, trip status, safety and support.
12. Complete, receipt and mutual review.

The passenger does not directly set the driver's offer under the current product rule. Do not quietly reverse that rule through AI.

### 16.2 Driver offer card

Show:
- Pickup and destination summary.
- Approximate pickup distance and time.
- Trip distance/duration estimate.
- Service type and vehicle requirement.
- Passenger's booking context and relevant safety instructions.
- Driver's proposed fare and any platform fee disclosure.
- Accept/decline controls with clear tap targets.

Avoid clutter, tiny text and high-pressure countdowns. Drivers should not need to read paragraphs while moving; request details should be glanceable and interaction should be restricted when the vehicle is moving.

### 16.3 Driver identity and vehicle display

Before pickup, show:
- Driver's verified profile name and current photo.
- Vehicle type, make, model, colour and plate.
- Vehicle photo if verified and available.
- Pickup point and arrival estimate.
- Pickup code where enabled.
- One-tap report/help access.

If a key identity or vehicle field is unavailable, say so and do not falsely label the details verified.

## 17. Service hub and service-specific journeys

The service catalogue should be expandable by country/city and legal readiness.

| Service | Core journey | Key information |
|---|---|---|
| TIMOVO Ride | Local passenger trip | Pickup, destination, vehicle, fare offer, ETA |
| TIMOVO Express | Small parcel delivery | Sender/recipient, package size, prohibited items, handoff code, tracking |
| TIMOVO Logistics | Freight, truck and larger cargo | Load dimensions/weight, vehicle class, loading help, insurance/terms, delivery proof |
| TIMOVO Executive | Higher-comfort transport | Vehicle class, scheduled pickup, service inclusions, clear price |
| TIMOVO Business | Business mobility and delivery | Company account, authorized bookers, team rides, invoices and controls |
| Future services | Only after validation | Home/field services or other local providers, each with vetting and category-specific safety |

Do not present a service as bookable in a city until supply, provider verification, support and local requirements are ready. Keep unavailable services visible only with an honest "coming soon / not available in this area" state.

## 18. AI booking assistant — TIMOVO AI

### 18.1 Product role

A conversational assistant inside TIMOVO that helps users discover, plan and prepare bookings across every enabled service. It should understand natural language, local place names, multilingual expressions and voice input where supported.

Example:
- "Take me from FUTA to the airport."
- "Send this parcel to my office."
- "I need a truck for building materials tomorrow."
- "Book an executive car for 7:30 in the morning."
- "Show me the cheapest available ride that meets my needs."

The assistant translates the request into a structured draft, asks only for missing essential details and presents a clear confirmation screen.

### 18.2 Core rule: AI prepares; the user confirms

AI must not:
- Create a paid booking without explicit confirmation.
- Accept a driver offer on behalf of a passenger unless the user explicitly authorizes that specific action.
- Change a confirmed pickup, destination, fare or service without confirmation.
- Claim a driver, vehicle or courier is available without a live verified response.
- Promise a pickup time or price unsupported by the dispatch/quote system.
- bypass identity, vehicle, payment, safety or eligibility controls.
- make emergency decisions or represent itself as a human responder.
- invent service categories, locations, drivers, prices or discounts.

Before booking, display a structured summary: service, pickup, destination, date/time, package/vehicle details, fare/quote basis, payment method, cancellation terms and any special instructions. The user taps **Confirm booking**. For payment, require a separate explicit confirmation where applicable.

### 18.3 AI workflow

1. **Understand:** classify intent and identify service type.
2. **Clarify:** ask one essential missing question at a time.
3. **Resolve:** use authorized place search/geocoding for pickup and destination; ask the user to confirm ambiguous places.
4. **Validate:** check city service availability, account status, service restrictions and required fields.
5. **Quote:** call the actual TIMOVO quote/dispatch service; never fabricate price or ETA.
6. **Present:** display a reviewable booking draft.
7. **Confirm:** obtain explicit user confirmation.
8. **Create:** invoke the existing authorized booking flow with idempotency protection.
9. **Track:** summarize actual booking state from the source of truth.
10. **Support:** route safety or human-support requests to the actual staffed workflow.

### 18.4 AI for every service

**Ride**
- Natural-language route, saved destinations, scheduled trip request, vehicle preferences and accessibility notes.
- AI proposes a booking draft; actual driver offers remain visible and the passenger chooses.

**Express**
- Ask what is being sent, package dimensions/weight, pickup and recipient details.
- Explain prohibited items and handoff verification.
- Never infer that an item is permitted if policy is unclear.

**Logistics**
- Ask cargo type, dimensions, weight, loading/unloading needs, route, schedule and truck class.
- Escalate complex freight to a human quote when automated pricing is not reliable.

**Executive**
- Ask schedule, passenger count, luggage, vehicle class and service expectations.
- Show verified vehicle categories and real availability.

**Business**
- Help an authorized booker create a team trip or delivery, choose cost centre and prepare an invoice request.
- Enforce company permissions, spend limits and approval workflow.

**Future services**
- Use a plug-in service catalogue with typed forms and category-specific provider vetting.
- Do not let a general-purpose AI invent or enable an unapproved service.

### 18.5 Voice and language

- Text first, with optional speech-to-text and text-to-speech where platform support is available.
- Support English and Nigerian English initially; add Yoruba and other local languages after human review and real-world testing.
- Confirm critical addresses, numbers, dates, fares and recipient phone numbers visibly before submission.
- Provide a keyboard alternative to every voice action.
- Do not record or retain voice audio by default; disclose any recording/transcription retention and obtain required consent.
- Handle noisy streets, accents, code-switching and low connectivity with a clear correction path.

### 18.6 AI transparency and handoff

- Label AI responses as AI-generated assistance.
- Offer **Talk to support** only when a real staffed channel is available.
- Show when information is uncertain or availability could not be checked.
- Provide a visible cancel/back/edit route at every booking stage.
- Give the user a transcript or summary of the booking request, with privacy controls.
- Do not train models on private trip messages, safety reports, identity documents or precise location histories by default.
- Keep AI provider access server-side; never expose provider API keys in the app.
- Minimize data sent to a model and redact identifiers not required for the task.
- Log tool calls and booking confirmations for audit, without retaining unnecessary conversation content.

## 19. AI architecture and guardrails

Recommended service boundary:
- Mobile/web UI → TIMOVO authenticated backend → AI orchestration service → narrowly scoped typed tools.
- AI model receives only the minimum context necessary.
- Tools perform actual authorized reads and writes.
- Backend validates user identity, role, service city, booking parameters and all business rules.
- AI cannot issue arbitrary SQL or bypass RLS.
- Booking creation is an idempotent server-side action.
- Human approval is required for unusual/high-value freight, complex business arrangements, safety restrictions and policy exceptions.
- Provider outage falls back to the normal structured booking form.

Initial tools should be read-heavy:
- search enabled services/cities;
- resolve place candidates;
- retrieve saved places with consent;
- obtain a live fare/availability estimate;
- create a booking draft;
- submit booking only after explicit confirmation;
- retrieve booking status;
- open support case through authorized workflow.

## 20. Graphics, responsive layouts and accessibility

- Design for narrow Android phones first, then iPhone and desktop.
- Test low-end devices, weak networks, daylight glare and one-handed use.
- Use large touch targets (aim for 44–48 CSS px or platform equivalent).
- Keep map controls reachable and never cover the pickup pin with a sheet.
- Use skeletons and stable placeholders rather than jumping layouts.
- Compress images and lazy-load nonessential photography.
- Use vector icons/illustrations where possible.
- Respect reduced motion, font scaling, screen readers and colour-vision differences.
- Ensure fare, status, safety and vehicle identity are not communicated by colour alone.
- Provide a consistent light/dark theme and high-contrast mode where feasible.

## 21. Design system component inventory

Reusable components:
- Top app bar and city selector.
- Destination/pickup search fields.
- Map canvas and pickup pin.
- Service category cards.
- Fare/ETA estimate card.
- Driver offer card.
- Driver/vehicle identity card.
- Booking status timeline.
- Safety/help action.
- AI conversation panel and booking summary.
- Notification inbox row and unread indicator.
- Empty/error/offline states.
- Accessible confirmation sheet.
- Driver request card and earnings summary.
- Operations priority queue and case detail.

Define spacing, typography, radius, elevation, icon size, motion, colour tokens and states once. Avoid one-off styling per screen.

## 22. Research and competitor synthesis

### inDrive patterns worth learning from
- Driver choice and fare negotiation.
- Clear presentation of offers.
- Service verticals beyond city rides, including intercity, courier and freight.
- User agency in choosing a provider.
- Ability to explain the terms of an agreed service.

### Bolt patterns worth learning from
- A direct map-first booking flow.
- A clear "Where to?" destination action.
- Focused ride choice and booking confirmation.
- Visible driver/vehicle identity and pickup verification.
- Safety tools accessible in the active trip.
- A driver interface optimized for glanceability.

### TIMOVO's opportunity
- One coherent service hub across mobility and delivery.
- A consistent AI assistant across all enabled services.
- Transparent driver offers and fare rules.
- Premium but calm visual design with strong accessibility.
- Reciprocal driver/passenger respect and visible support.
- Truthful real-time availability and notification delivery.
- Low-data, resilient booking with structured fallback.
- Business and logistics workflows without making everyday ride booking complicated.

Sources reviewed:
- inDrive driver workflow: https://blog.indrive.com/en-ng/article/drivers-101-how-to-use-our-app
- inDrive delivery flow: https://indrive.com/delivery
- inDrive platform verticals and bid model: https://indrive.com/en-ng/legal
- Bolt interface screen inventory: https://pixlpin.com/apps/bolt
- inDrive interface screen inventory: https://pixlpin.com/apps/indrive
- Ride-hailing screen and driver UX patterns: https://www.floow.design/blog/how-to-design-a-ride-sharing-app

These sources are design/product references, not proof that every feature is available in every country or app version. TIMOVO must validate local behavior and conduct its own user testing.

## 23. Implementation sequence and release gates

### Phase 1 — Notification reliability
- Add a real client Realtime notification subscription and reconnect/backfill.
- Verify all existing notification trigger paths in test.
- Define event deduplication and recipient rules.
- Establish notification delivery telemetry.

### Phase 2 — Device delivery
- Select and review push provider architecture.
- Implement secure device registration and token lifecycle.
- Test iOS and Android delivery, permission denial, token rotation and uninstall.
- Add retry and failure handling.

### Phase 3 — OCC alerts
- Connect P0/P1 alerts to the actual duty queue.
- Add human acknowledgement, escalation timers and rota awareness.
- Run staffed and out-of-hours drills before claiming live monitoring.

### Phase 4 — Visual foundation
- Create design tokens and reusable components.
- Prototype passenger home, service hub, booking, active trip and driver requests.
- Test with real users in the first pilot city.
- Preserve existing accounts, bookings and workflows.

### Phase 5 — AI assistant
- Start with natural-language service discovery and booking drafts.
- Add live availability/quote tools only after backend contracts are tested.
- Add explicit confirmation and idempotency.
- Pilot one service in one city; expand only after accuracy, privacy and conversion testing.

### Phase 6 — Multi-service intelligence
- Add Express, Logistics, Executive and Business workflows in order of operational readiness.
- Add voice and local languages after human quality review.
- Expand country-by-country with local policy, language and provider controls.

## 24. Mandatory decisions before implementation

1. Confirm the visual direction: premium obsidian/champagne with warm ivory as the main light theme, or a brighter high-energy palette.
2. Confirm whether the AI assistant should be named **TIMOVO AI**, **Ask TIMOVO**, or another name.
3. Confirm whether the AI should be voice-first or text-first (recommended: text-first with optional voice).
4. Confirm which service is the first AI booking pilot (recommended: Ride, then Express).
5. Approve push provider and notification channel strategy only after cost, reliability, privacy and country support review.
6. Confirm actual operating hours and human safety-alert staffing before activating P0/P1 push escalation.

## 25. Final standard

TIMOVO should be instantly understandable to a first-time passenger, efficient for a working driver, trustworthy for a business customer and helpful to someone who prefers speaking instead of filling forms.

The interface must make the next step obvious. The AI must make complex services easier without taking control away from the user. Notifications must be observable and honest. The brand must be unmistakably TIMOVO.

**Implementation status:** Blueprint only. No application, schema, data, notification provider, AI provider, payment, infrastructure or production deployment changes were made.
