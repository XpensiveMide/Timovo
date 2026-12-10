# TIMOVO Existing Frontend Visual Audit and Screen-by-Screen Redesign Plan — 2026-12-08

## 1. Purpose and safety boundary

This is a read-only visual and frontend-structure review of `index.html` on `feature/timovo-live-trip-map`, followed by a design plan for a later, separately authorised implementation.

It does not authorise or perform:
- changes to application code, CSS, HTML, JavaScript, database schema, policies, stored records or user accounts;
- changes to Supabase, Cloudflare Pages, domains, environment variables, provider integrations or payments;
- deployment, merge to `main`, public launch or changes to existing booking behaviour.

The goal is to improve the presentation while preserving the working platform: existing authentication, profiles, booking requests, driver offers, driver onboarding, vehicle records, notifications, trip communications, safety reports and admin workflows.

## 2. Source inspected and current baseline

- Repository: `XpensiveMide/Timovo`
- Branch inspected: `feature/timovo-live-trip-map`
- Source file: `index.html`
- Inspected branch head: `1a68d1319812c770ba31ae92d3ac44cfbc875600`
- Production branch: `main`
- Branch comparison at inspection: feature branch 165 commits ahead, 0 behind.
- Frontend shape: one large HTML document with embedded CSS and JavaScript, Supabase JS loaded from CDN, and several dashboards inserted dynamically into the page.

The repository also contains a TIMOVO brand-board image, but this audit does not treat that file as an approved final design system. The existing CSS uses a navy/gold/cream direction; a proposed obsidian/champagne/warm-ivory direction remains a design proposal until the owner confirms it.

## 3. Existing screens and capabilities visible in the source

### Passenger / customer
1. Public landing hero and brand header.
2. Account creation, sign-in, password reset, confirmation resend and sign-out.
3. Profile details and profile photo.
4. Notification panel and unread count.
5. Service selector: Ride, Express, Logistics, Executive and Business.
6. Booking request form with pickup, destination, state, city, vehicle/delivery type and phone.
7. Booking history and manual refresh.
8. Booking updates and the passenger-side trip/offer experience implemented in JavaScript.
9. Trip messaging, safety/reporting and review-related experiences present in the wider frontend logic.

### Driver
1. Driver dashboard dynamically appended to the page.
2. Driver application and eligibility/readiness messaging.
3. Operating state and city selection.
4. Vehicle-arrangement selection.
5. Vehicle registration details.
6. Identity and safety document upload and review status.
7. Availability controls.
8. Local booking request list and driver-set fare offers.
9. Active trips, trip status and optional live-location sharing.
10. Completed trips and passenger-rating experience.
11. Driver vehicles and verification records.

### Administrator
1. Administrator access check.
2. Driver application review.
3. Private driver document review.
4. Passenger and driver safety report review.
5. Nationwide service-area activation/deactivation.

This is a meaningful functional base. The redesign should not replace these workflows with decorative mock screens or remove the existing controls.

## 4. Visual and interaction findings

### 4.1 What is already useful
- Brand name and slogan are consistently present.
- The current palette already has a recognisable navy-and-gold foundation.
- The landing hero clearly explains the core mobility and logistics proposition.
- Service choices are visible rather than hidden behind a long menu.
- Form labels, status messages and helper text make the basic flows understandable.
- The booking form explicitly explains that the driver proposes the fare.
- Driver, passenger and admin functions are present in the same app rather than being only static concept screens.
- Mobile CSS exists, including a breakpoint for narrow screens.

### 4.2 Main design limitations
- The experience is currently a long, vertically stacked single-page layout. It does not yet feel like a polished, task-focused mobile product with clear navigation between Home, Activity, Services, Wallet (only when enabled) and Account.
- Passenger, driver and administrator experiences share the same broad page structure. Role-specific navigation and visual hierarchy should be clearer.
- The hero and panel system are functional but visually generic; the current page has limited depth, spacing rhythm, illustration language, map-first context and service-specific visual identity.
- Service cards rely mainly on emoji. These are useful placeholders but are not a consistent production icon/illustration system.
- The current `.row` CSS defines two equal columns, while the booking form places three fields (state, city and vehicle/delivery) inside that row. The responsive layout should be intentionally designed for three fields on wide screens and one column on phones.
- The inspected booking-form markup appears to contain an unmatched closing `</div>` after the phone field. Browsers may repair malformed markup, but a redesign must include HTML validation and DOM regression checks rather than layering more CSS over uncertain structure.
- The interface relies heavily on inline styles and a small set of generic classes. A token-based component system should be introduced gradually, not by a risky all-at-once rewrite.
- The same visual treatment is used for ordinary information, important safety states and admin actions. Status severity and action hierarchy need more consistent treatment.
- The current header does not provide persistent role-aware navigation or a clear, accessible route to the AI booking assistant.
- The driver and admin dashboards are inserted at runtime. Their visual refresh must account for dynamically generated markup, not just the initial HTML.
- Some admin panels contain powerful actions. Visual redesign must make permissions, confirmation, irreversible consequences and audit context clear; it must not make dangerous actions easier to trigger accidentally.

### 4.3 Important non-visual dependencies
The visual work is coupled to existing functional contracts:
- Supabase Auth and profile reads/updates.
- Booking creation and booking-state display.
- Driver-offer creation and passenger offer selection.
- Driver application, operating area, vehicle and document workflows.
- Driver availability and trip lifecycle.
- Notifications and Realtime subscriptions.
- Trip messages, location sharing, safety reports and reviews.
- Admin role checks and privileged review actions.

The redesign must preserve element IDs, event handlers, expected form names/values, data attributes, Supabase calls and role-specific visibility until a separately reviewed migration plan authorises any change. Do not rename or delete an ID simply because a new component looks cleaner.

## 5. Proposed design direction

### 5.1 Design principles
1. Calm confidence: premium, clear and trustworthy rather than flashy.
2. Affordable luxury: polished typography and imagery without visual signals that make everyday rides feel expensive.
3. Map-first when location matters; form-first when a user must enter information.
4. One primary action per screen; secondary actions remain visible but quieter.
5. Clear service differences: Ride, Express, Logistics, Executive and Business must not look like five copies of the same card.
6. Respectful two-sided experience: passenger and driver interfaces should communicate equal dignity, clear expectations and fair treatment.
7. Safety is visible at the moment it matters, not buried in account settings.
8. Low-data and small-screen resilience: avoid heavy backgrounds, unnecessary animation and oversized image payloads.
9. Accessible contrast, readable type, large touch targets, visible focus states and clear error recovery.
10. Reuse established behaviour; visual change must not silently change booking or payment rules.

### 5.2 Palette proposal — pending owner approval
A possible palette to test:
- Obsidian: `#17191C`
- Graphite: `#252A30`
- Champagne: `#C9A66B`
- Warm ivory: `#F7F4EE`
- White: `#FFFFFF`
- Deep ink: `#20242A`
- Muted slate: `#68717D`
- Success: `#21865B`
- Warning: `#B97820`
- Danger: `#C43D3D`

The proposal should be tested against the existing navy/gold brand board before any final commitment. Light mode should be the initial default if approved; dark mode can follow after contrast and component tests. Champagne is an accent, not the colour for every button or every piece of text.

### 5.3 Background and graphic language
- Passenger home: warm ivory surface, subtle route-line motif, real map context and clean floating booking panel.
- Active trip: full map canvas with a stable bottom information sheet; no distracting animated background.
- Service hub: restrained service illustrations or consistent vector icons, each with a recognisable silhouette.
- Driver home: high-contrast availability state, clear request cards and earnings/work summary only where backed by real data.
- Admin console: neutral operational workspace with clear severity, filters and action audit context.
- Avoid large gradients behind forms, low-contrast glass panels, busy patterns, decorative map lines behind text and stock imagery that obscures the booking action.

## 6. Screen-by-screen target layout

### Screen A — Passenger Home
- Compact brand header, selected city/service availability and account/avatar control.
- Prominent pickup and destination entry.
- Map preview or map canvas when location permission and map data are available.
- Service tiles with consistent custom icons: Ride, Express, Logistics, Executive, Business.
- Visible “Ask TIMOVO” assistant entry point.
- Saved places and recent destinations only when backed by user data and consent.
- Active booking card when a booking exists.
- Bottom navigation: Home, Activity, Services, Account; Wallet appears only when payment/wallet capability is legally and technically enabled.

### Screen B — Booking details
- Pickup and destination in a compact route summary.
- Clear state/city coverage and service availability.
- Vehicle or delivery details appropriate to the selected service.
- Price explanation that distinguishes estimate from confirmed driver offer.
- Accessible edit/back action without losing entered information.
- One primary “Find offers” or “Request” action, matching the actual backend lifecycle.

### Screen C — Driver offers
- Comparable offer cards with driver identity, vehicle identity, fare, estimated pickup information only when available, and relevant verification indicators.
- Clear distinction between a driver's proposed fare and a final accepted fare.
- Passenger chooses an offer; the AI assistant must not choose or accept on the passenger's behalf.
- No invented driver ratings, ETA, distance or availability.

### Screen D — Driver and exact vehicle confirmation
- Driver name/photo and verification state.
- Exact approved vehicle make/model/type, colour, plate and photo when the verified data exists.
- A clear mismatch/report action.
- Pickup code or other booking verification step where supported.
- Do not allow an attractive card to conceal missing or unverified identity fields.

### Screen E — Active trip
- Map and route occupy the main canvas.
- Stable bottom sheet contains driver/passenger details, trip status, destination and essential actions.
- Safety/report/help controls are visible and labelled.
- Calls/messages/location sharing are shown only when the underlying feature is available and consent rules are met.
- Stale or unavailable location must be stated honestly; never imply the marker is live when it is not.

### Screen F — Activity and notifications
- Upcoming/current/completed/cancelled booking filters.
- Clear status labels and timestamps.
- Notification list with unread state, event category and safe deep link to the related booking.
- Empty, loading, error and offline states designed intentionally.

### Screen G — Passenger profile and account
- Profile, photo, phone, security and notification preferences.
- Privacy, data controls, support and account deletion pathways.
- Do not display a wallet or payment balance unless a real ledger and legally approved wallet product exist.

### Screen H — Driver dashboard
- Availability state is the visual anchor.
- Today's assigned work and eligible requests, with clear expiry/status.
- Driver fare proposal form with transparent minimum/validation messaging.
- Earnings summary only from reconciled, authoritative records.
- Operating area, vehicle and verification status.
- Active trip and safety actions remain easy to reach.
- No misleading earnings projections or guaranteed work claims.

### Screen I — Driver onboarding
- Step-by-step progress: profile, operating area, vehicle arrangement, vehicle details, required documents, review and activation.
- Explain why each document is required, accepted formats, privacy and review status.
- Clearly distinguish “submitted”, “under review”, “approved”, “rejected” and “eligible to go online”.
- Do not represent document upload as driver approval.

### Screen J — Services hub
- Each service has its own concise explanation, required details and service-specific booking form.
- Ride and Executive use passenger/vehicle language.
- Express uses package dimensions/weight, pickup/dropoff contact and handling instructions when supported.
- Logistics uses cargo/fleet requirements, load details and delivery windows when supported.
- Business offers organisational details and repeat-use controls only when supported.
- A service must be labelled “coming soon” or unavailable if the backend, operations or coverage is not ready.

### Screen K — TIMOVO AI booking assistant
- A conversational entry point available from Home and Services.
- Text-first interface with optional voice only after permissions and consent.
- Ask one missing detail at a time.
- Resolve pickup/dropoff, service type, passenger count or parcel/cargo details as relevant.
- Check actual city coverage and actual backend availability.
- Present a structured booking summary and price/offer explanation.
- Require the user to explicitly confirm before creating a booking.
- After creation, show the actual booking reference/status; do not fabricate an accepted driver, ETA or payment.
- Hand off to a human only when a staffed support channel is genuinely available.
- AI cannot accept a driver offer, spend money, alter a trip, change account data or send a message without an explicit user-confirmed action.

### Screen L — Operations / Admin
- Separate, role-gated workspace rather than an ordinary customer page.
- Overview, dispatch, driver onboarding, verification, safety/support, city readiness, payment reconciliation and audit history as distinct areas.
- Destructive or high-impact actions require explicit confirmation and clear scope.
- Show last-updated timestamps, filters, evidence links and reviewer identity.
- Sensitive identity documents and safety reports must remain private and never be included in public-facing UI.

## 7. Reusable visual component system

Build and test reusable components before redesigning every screen:
- BrandHeader and role-aware navigation.
- PrimaryButton, SecondaryButton, DestructiveButton and IconButton.
- TextField, SelectField, SearchField and FormSection.
- ServiceTile and ServiceStatus.
- BookingSummaryCard and DriverOfferCard.
- DriverIdentityCard and VehicleIdentityCard.
- TripStatusTimeline and ActiveTripSheet.
- NotificationRow and EmptyState.
- SafetyActionGroup and ReportStatus.
- VerificationStep and DocumentStatus.
- AIConversationPanel and BookingConfirmationSummary.
- AdminCaseCard and ConfirmActionDialog.

Each component needs states for default, pressed, focused, disabled, loading, success, warning and error where relevant. Components must use semantic HTML and accessible labels; colour alone must never communicate status.

## 8. inDrive and Bolt lessons to apply carefully

### Preserve useful patterns
- inDrive-style driver fare proposals and passenger choice are core TIMOVO product rules. Offer cards should make comparison easy without pressuring either side.
- Bolt-style map-first discovery and concise booking steps are useful for reducing friction.
- Both products demonstrate the importance of clear driver/vehicle identity, live-trip context and accessible safety actions.

### TIMOVO differentiation
- Bring Ride, Express, Logistics, Executive and Business into one coherent service hub.
- Make AI an assistant across services, not a chatbot disconnected from booking data.
- Show transparent estimates, actual driver proposals, fees and final confirmations.
- Treat drivers and passengers as equally important customers of the platform.
- Build accessibility, low-data resilience, clear support escalation and fair dispute handling into the visual experience.
- Do not copy competitor logos, proprietary artwork, exact screen layouts or trade dress. Use familiar interaction patterns but create TIMOVO's own visual identity.

## 9. Safe implementation sequence after approval

1. Confirm the brand direction and whether light mode is the launch default.
2. Capture a baseline of existing passenger, driver and admin flows and preserve their IDs/data contracts.
3. Create a design-token layer and reusable components in a separate feature branch or isolated preview.
4. Redesign the passenger Home and booking screens first, using the existing backend contract.
5. Validate booking creation, fare offers, selection, exact vehicle identity, notifications and trip status with test accounts.
6. Redesign driver onboarding and dashboard; validate document upload, eligibility, availability and fare offers.
7. Redesign active trip, messages, location and safety surfaces; validate privacy and degraded/offline states.
8. Redesign admin workspace only after role-gating and audit controls are confirmed.
9. Add the AI assistant as a separately gated feature using typed backend actions, real availability checks, idempotency and explicit confirmation.
10. Run mobile viewport, keyboard, screen-reader, contrast, HTML validation, regression, security and performance checks.
11. Compare the preview against the existing production experience; do not merge or deploy until the owner separately authorises it and release gates pass.

## 10. Required regression and acceptance gates

- Existing accounts can still sign in, register, reset passwords and sign out.
- Existing profiles and photos remain intact.
- Booking form creates the same valid booking data as before.
- Driver fare proposals remain driver-originated; passenger acceptance remains explicit.
- Driver onboarding, documents, vehicle records and operating areas remain functional.
- Exact vehicle identity is never substituted with an unverified vehicle.
- Notifications, trip messages, location sharing and safety reporting retain their existing permission boundaries.
- Admin-only actions remain inaccessible to ordinary users.
- No wallet or payment balance is shown without an authoritative ledger and legal approval.
- No AI booking is created until the user sees and confirms the full booking summary.
- Layout works at narrow phone widths, tablet and desktop; no horizontal overflow.
- Keyboard focus, screen-reader labels, contrast and touch targets pass review.
- Loading, empty, offline, permission-denied, stale-location and failed-request states are clear.
- No production deployment, database migration or user-data mutation is bundled into a visual-only change.

## 11. Decision required before visual implementation

The owner should confirm:
- whether to adopt the proposed obsidian/champagne identity with warm-ivory light mode, or retain/refine the existing navy/gold identity;
- whether the next deliverable should be an editable screen prototype or a static visual design board.

Until those decisions and explicit implementation approval are received, this document remains a design and migration plan only.
