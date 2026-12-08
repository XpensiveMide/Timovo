# TIMOVO Design System and Navigation Blueprint

**Status:** Design proposal — not approved as final visual direction  
**Date:** 8 December 2026  
**Repository:** `XpensiveMide/Timovo`  
**Working branch:** `feature/timovo-live-trip-map`  
**Scope:** Design and navigation guidance only. No production code, database, deployment, user data, payment or infrastructure changes.

---

## 1. Purpose

Create one coherent design system for TIMOVO across passenger, driver, business customer, and operations experiences. The product should feel like one trusted platform, not a collection of unrelated mini-apps.

The design goals are:

1. **Clarity:** people should understand what to do next without searching.
2. **Trust:** show real booking state, assigned vehicle, fare, payment status and support options clearly.
3. **Fairness:** driver and passenger experiences should be equally considered.
4. **Affordability:** avoid design choices that force heavy data use, expensive devices or unnecessary steps.
5. **Accessibility:** readable text, strong contrast, large touch targets and assistive-technology support.
6. **Consistency:** shared patterns across all service types while allowing service-specific fields.
7. **Resilience:** make loading, offline, delayed GPS, failed payment and unavailable-service states understandable.

This is a design proposal, not a statement that all capabilities already exist.

## 2. Visual direction — draft, not final

The prototypes currently explore a premium, calm palette. It must be reviewed before adoption.

| Token | Draft value | Intended use |
|---|---|---|
| Obsidian | `#17191C` | Primary navigation, high-emphasis surfaces |
| Graphite | `#252A30` | Secondary dark surfaces |
| Champagne | `#C9A66B` | Accent, selected states, highlights |
| Warm ivory | `#F7F4EE` | Main application background |
| White | `#FFFFFF` | Cards and input surfaces |
| Deep ink | `#20242A` | Main text |
| Muted slate | `#68717D` | Supporting text |
| Success | `#21865B` | Confirmed/success states |
| Warning | `#B97820` | Pending/attention states |
| Danger | `#C43D3D` | Destructive or urgent states |

### Visual principles

- Champagne is an accent, not a substitute for readable contrast.
- Do not communicate status by colour alone; pair colour with text and an icon/shape.
- Use a restrained icon family with consistent stroke weight. Avoid emoji as permanent product icons.
- Use real, licensed vehicle and service photography only where it improves recognition.
- Avoid copying Bolt or inDrive logos, proprietary illustrations, exact layouts or trade dress.
- Keep surfaces calm. Reserve strong visual emphasis for the next action, safety status or important booking state.
- Do not use decorative animation that slows down low-end devices or distracts from trip information.

### Typography

Use a legible system sans-serif stack initially. Define a small type scale:
- Display: 32–40 px, responsive, used sparingly.
- Page title: 24–30 px.
- Section title: 16–20 px.
- Body: 14–16 px.
- Supporting: 12–13 px.
- Metadata: 11–12 px, never for essential instructions.

Essential controls and warnings must remain readable at the user's chosen text scaling.

## 3. Shared component library

Build reusable components before restyling every screen independently.

### Navigation and structure
- App header with service/city context and account access.
- Role-aware primary navigation.
- Bottom navigation on narrow mobile layouts.
- Sidebar or compact navigation on larger screens.
- Breadcrumbs for deep business and operations workflows.
- Consistent page title, description and contextual action.

### Booking and mobility
- Pickup/destination field pair.
- Place suggestion list with explicit selection.
- Service selector card.
- Fare and price breakdown.
- Driver offer card and passenger accept/decline controls.
- Assigned driver identity card.
- Assigned vehicle identity card.
- Booking status timeline.
- Trip map container with map loading/error states.
- Pickup verification panel.
- Trip completion and receipt summary.

### Communication and trust
- Message thread and composer.
- Notification row and unread indicator.
- Safety centre entry point.
- Report concern flow.
- Trusted-contact sharing control, only where supported and consented.
- Support case status and human handoff state.
- Rating and review form with abuse prevention.

### System feedback
- Loading skeleton.
- Empty state with useful next action.
- Inline validation.
- Success, warning and error banners.
- Retry control.
- Offline and reconnecting state.
- Permission explanation for location, camera, microphone and notifications.
- Confirmation dialog for consequential actions.

Every component needs documented states: default, hover/focus, pressed, disabled, loading, error, empty and success where applicable.

## 4. Role-based navigation

The same account should retain one identity while the interface presents the tools appropriate to the active role. Role switching must not create duplicate accounts or silently alter permissions.

### Passenger

1. **Home** — service discovery and Ask TIMOVO.
2. **Bookings** — upcoming, active and completed.
3. **Messages** — booking-linked communication.
4. **Notifications** — trip, account and service updates.
5. **Account** — profile, preferences, privacy, verification where relevant and help.

### Driver

1. **Dashboard** — availability, operating city and readiness.
2. **Requests** — eligible incoming jobs and fare proposals.
3. **Active trip** — navigation, trip state and safety.
4. **Earnings** — completed trip summaries, fees and payout status only when reconciled.
5. **Account** — vehicle, documents, profile, privacy, support and appeals.

Driver availability must only become operational when eligibility and dispatch checks succeed. A visual toggle must never imply the backend accepted the state if it did not.

### Business customer

1. **Overview** — company activity and quick actions.
2. **Book transport** — staff journeys, deliveries or logistics requests.
3. **Orders and trips** — live and historical work.
4. **Team and permissions** — authorised bookers and cost centres.
5. **Invoices and payments** — only verified provider/accounting states.
6. **Reports** — downloadable, access-controlled summaries.
7. **Company settings** — company profile, billing contacts and access policy.

Business features should be released only after role permissions, billing controls and support workflows are verified.

### Operations and support

1. **Live operations** — only authorised operational information.
2. **Bookings** — search and investigate by permitted identifiers.
3. **Driver and vehicle review** — verification workflow and audit history.
4. **Safety cases** — priority, assignment, response and escalation.
5. **Customer support** — queue, ownership, response and resolution.
6. **Service areas** — city and service availability controls.
7. **Reports and audit** — role-gated operational metrics and traceability.

Operations interfaces must enforce server-side role checks. Hiding a button in the browser is not authorisation.

## 5. Unified service catalogue

The service catalogue should be one system with configurable service definitions, not hard-coded separate booking journeys.

Initial proposed service families:
- Ride
- Bike delivery
- Parcel delivery
- Logistics / goods movement
- Business transport
- Executive travel

Each service definition should describe:
- Service name and customer-facing description.
- City/area availability.
- Vehicle or capacity requirements.
- Required pickup and destination information.
- Additional job-specific questions.
- Permitted fare/quote model.
- Scheduling support, if implemented.
- Dispatch eligibility.
- Cancellation and refund rules.
- Support and safety requirements.

A service must be shown as bookable only if its backend configuration and operational coverage say it is available. A disabled service should explain why and, where appropriate, allow a notification request without pretending a booking exists.

## 6. AI booking experience

TIMOVO AI should be an assistant across the service catalogue, not a separate booking system with its own authority.

### Conversation flow

1. Identify the likely service from the customer's request.
2. Ask one clear question for the most important missing detail.
3. Resolve pickup, destination or delivery addresses using an approved place-resolution source.
4. Gather service-specific details such as passenger count, parcel size or goods dimensions.
5. Check live service coverage and dispatch availability.
6. Retrieve an actual quote or driver offer state from the authorised backend.
7. Present a complete draft summary.
8. Obtain explicit confirmation.
9. Submit the booking through a typed, permission-checked backend action.
10. Display the booking reference and actual returned status.

### Non-negotiable boundaries

- Never invent prices, availability, drivers, vehicles, routes, delivery ETAs or booking references.
- Never claim a booking exists before the backend confirms creation.
- Never charge, tip, cancel, change destination or share location without the appropriate explicit consent.
- Never bypass authentication, role checks, RLS or payment-provider verification.
- Never let a model issue arbitrary SQL or unrestricted database commands.
- Clearly distinguish an estimate, a quote, a driver-proposed fare and an agreed fare.
- Offer a human support route only when a staffed route actually exists.
- If a service is unavailable, explain that fact and do not manufacture an alternative booking.

### Driver-proposed fare

For services using driver proposals:
- Driver submits a fare proposal through the authorised flow.
- Passenger sees the proposed fare and relevant trip details.
- Passenger can accept or decline.
- The system records the accepted fare and booking state.
- AI can explain the offer but must not accept on the passenger's behalf.

## 7. Responsive layouts

### Mobile-first

- Prioritise one primary action per screen.
- Use bottom navigation for the main role sections.
- Keep map controls and booking sheets reachable with one hand.
- Avoid placing critical trip controls behind a menu.
- Respect safe areas and keyboard overlap.
- Use large, clear touch targets (aim for at least 44 × 44 CSS pixels).
- Provide a text alternative to map-only information.

### Tablet and desktop

- Use a persistent sidebar where it improves navigation.
- Use two-column layouts for map plus booking details.
- Use wider tables for business and operations work, with responsive card alternatives.
- Keep primary actions in consistent locations.
- Avoid simply stretching the phone layout to fill a desktop screen.

### Low-data and weak-network mode

- Load essential text and booking state before optional imagery.
- Compress and lazily load photos.
- Avoid autoplay video.
- Make retry and last-updated time visible.
- Clearly label cached/stale trip information.
- Queue only safe, idempotent actions for retry; never blindly replay a payment or booking mutation.
- Do not represent stale GPS as live location.

## 8. Accessibility and inclusive use

- Meet WCAG 2.2 AA as the design target.
- Ensure text/background contrast is sufficient.
- Support keyboard navigation and visible focus.
- Use semantic headings, labels and accessible control names.
- Announce important status changes to assistive technology.
- Do not rely on colour, sound or map position alone.
- Support text zoom and dynamic text.
- Provide clear language and avoid unexplained technical terms.
- Keep essential instructions concise and test local language translations with real users before launch.

## 9. Safety and trust design

Safety must be a real operational capability, not a decorative button.

- Show exact assigned vehicle details and a clear change-of-vehicle approval process.
- Make pickup verification understandable to both parties.
- Keep emergency and report actions distinct.
- State what happens after a safety report and whether support is staffed.
- Show whether location sharing is active and who can see it.
- Provide clear stop-sharing and trip-end behaviour.
- Do not promise emergency response until contacts, staffing, escalation and service hours are verified.
- Apply mutual conduct rules: no threats, harassment, discrimination, intimidation or violence toward drivers or passengers.
- Provide fair review, appeal and dispute paths.
- Avoid exposing sensitive trip details in lock-screen notifications.

## 10. Design and engineering integration plan

The existing product has a large, embedded frontend and established IDs, handlers, Supabase calls and role-gated experiences. The redesign must be incremental.

### Phase A — Baseline and mapping
- Preserve current production and feature-branch states.
- Map every existing screen, DOM ID, event handler and backend contract.
- Identify duplicate UI patterns and accessibility gaps.
- Record current screenshots and regression scenarios.
- Confirm all existing accounts, bookings, messages and verification paths remain intact.

### Phase B — Tokens and shared components
- Add design tokens in a separately reviewable layer.
- Build shared buttons, fields, cards, status labels, navigation and dialogs.
- Verify focus, contrast, responsive and disabled states.
- Avoid replacing working forms or changing database behaviour in this phase.

### Phase C — Role navigation
- Introduce navigation behind feature flags or isolated routes.
- Keep existing destinations and handlers reachable.
- Test passenger, driver and admin permissions independently.
- Provide a rollback path for each screen migration.

### Phase D — Screen migration
Suggested order:
1. Passenger service home.
2. Passenger booking and offers.
3. Driver dashboard and requests.
4. Shared active trip.
5. Messages and notifications.
6. Account and verification.
7. Business experience.
8. Operations experience.

### Phase E — AI integration
- Define typed service actions and response schemas.
- Connect to real coverage, quote and dispatch sources.
- Add consent and confirmation boundaries.
- Test ambiguity, unavailable services, malformed inputs and tool failures.
- Add human handoff only after staffing is proven.

### Phase F — Release gates
- Functional regression across all current workflows.
- RLS and role-permission tests.
- Accessibility review.
- Mobile device and browser coverage.
- Weak-network and stale-data tests.
- Payment and booking idempotency tests.
- Monitoring, support ownership and rollback readiness.
- Backup and restore evidence before risky schema changes.

## 11. Quality gates and acceptance criteria

A screen is not ready merely because it looks finished.

### Visual
- Consistent spacing, typography, iconography and component states.
- Responsive at small phone, large phone, tablet and desktop widths.
- No clipped controls, overlapping keyboard, horizontal overflow or unreadable text.

### Functional
- Every visible action has a real, tested outcome or is clearly marked as unavailable.
- No dead buttons or false success messages.
- Loading, error, empty and offline states are tested.
- Existing workflows and deep links remain functional.

### Security and privacy
- Server-side authorisation and RLS are tested.
- No secrets in frontend code.
- Location, messages and identity documents follow least-privilege access.
- No sensitive details leaked through notifications or analytics.
- Consent and retention behaviour is documented.

### Operations
- Support and safety actions have an accountable owner.
- Notification delivery and acknowledgement are observable.
- Incident escalation and rollback procedures are tested.
- City/service activation is tied to operational readiness, not just a UI toggle.

## 12. Prototype inventory

The following standalone design prototypes are on the feature branch:

- `design-prototypes/passenger-home-and-booking-preview.html`
- `design-prototypes/driver-dashboard-preview.html`
- `design-prototypes/shared-active-trip-preview.html`
- `design-prototypes/unified-services-ai-booking-preview.html`

These are design references only. They do not establish production readiness or live service functionality.

## 13. Decisions still requiring product-owner review

Before treating this as the approved design system, review:
1. Whether the obsidian / champagne / warm ivory palette is the final direction.
2. Which service families are genuinely launch-ready in each city.
3. Which passenger and driver navigation labels are clearest.
4. Whether business transport belongs in the first public release or a later phase.
5. Which local languages and accessibility needs to support first.
6. What support and emergency services are actually staffed and available.
7. Which AI actions are permitted at launch and what explicit confirmation each requires.

## 14. Safety of this work

This document is a proposal committed only to `feature/timovo-live-trip-map`. It does not modify `index.html`, Supabase schemas or data, payment configuration, Cloudflare settings, production branch, user accounts, bookings, or live deployments. No merge or deployment is authorised by this document.
