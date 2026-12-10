# TIMOVO Visual Identity and Mobile App Screen System — Design Specification

**Date:** 2026-12-09  
**Status:** Design proposal for owner review; no application code, CSS, database, account, payment, storage, infrastructure or deployment changes  
**Repository:** `XpensiveMide/Timovo`  
**Branch:** `feature/timovo-live-trip-map`  
**Design constraint:** Mobile-first, low-data, accessible, no paid assets or services required

## 1. Design direction

TIMOVO should look like one modern Nigerian mobility and logistics platform—not a copy of Bolt or inDrive. Borrow familiar usability principles (clear booking, visible status, predictable navigation), but use original brand assets, layout, iconography and component styling.

This proposal deliberately moves away from the earlier obsidian/champagne/gold concept and the existing navy/gold-heavy treatment. It uses a fresh **Atlantic Teal** direction: confident deep teal, bright teal action colour, clean mist surfaces and a restrained citrus highlight. It should feel energetic, trustworthy, contemporary and affordable rather than overly formal or luxury-only.

**No large decorative background photographs.** The interface should rely on strong typography, map context when genuinely available, simple vector iconography, structured cards and whitespace. Service illustrations can be added later as lightweight original SVGs; do not block the first release on imagery.

## 2. Brand foundation

- Brand: **TIMOVO**
- Slogan: **Every Move, Elevated.**
- Brand character: dependable, active, fair, welcoming, locally useful and globally scalable.
- Promise: one account and a clear way to arrange supported movement and delivery services.
- Voice: plain language, calm and respectful. Avoid exaggerated claims such as “instant everywhere,” “cheapest guaranteed,” or “24/7 safety” unless proven.

The platform can be designed for national expansion, but the interface must show actual city and service availability. Never imply all Nigeria is currently live if only selected locations are enabled.

## 3. Atlantic Teal colour system

| Token | Hex | Usage |
|---|---|---|
| Deep Atlantic | `#103B3A` | Brand anchor, top bars, dark navigation |
| Teal | `#087F78` | Primary buttons, selected navigation, links |
| Bright Tide | `#16B8A6` | Small highlights, active map/route accents |
| Mist | `#EAF4F1` | Page background and quiet panels |
| Paper | `#FAFCFB` | Main cards and forms |
| Ink | `#172625` | Primary text |
| Slate | `#61716F` | Supporting text and metadata |
| Citrus | `#F2B84B` | Small attention accent, not a primary action |
| Success | `#18794E` | Confirmed/success state |
| Warning | `#9A5B08` | Pending/attention state |
| Danger | `#B42332` | Failed, urgent or destructive state |
| Border | `#D8E4E0` | Dividers, outlines and input borders |

### Colour rules

- Primary action buttons use Teal with white text; verify WCAG contrast before implementation.
- Deep Atlantic is for navigation and strong brand surfaces, not every card.
- Bright Tide and Citrus are accents, not large backgrounds.
- Mist and Paper create a calm light-mode experience.
- Status is always communicated with a text label and icon/shape as well as colour.
- Do not use colour alone to distinguish accepted, pending, rejected or urgent states.
- Dark mode is a later phase; first prove light-mode contrast and component states.

## 4. Typography and layout tokens

Use a legible system sans-serif stack to avoid paid font downloads and reduce page weight. Suggested stack: system UI, -apple-system, BlinkMacSystemFont, Segoe UI, sans-serif.

| Element | Target size |
|---|---:|
| Brand wordmark | 22–26 px |
| Screen title | 22–26 px |
| Section heading | 16–19 px |
| Body and form labels | 14–16 px |
| Button label | 15–16 px |
| Supporting text | 12–13 px |
| Essential legal/safety instruction | 14 px minimum where practical |

- Use an 8-point spacing rhythm.
- Standard page side padding: 16–20 px on phones.
- Card radius: 14–18 px; input radius: 10–12 px; button radius: 12–14 px.
- Minimum interactive target: 44 × 44 CSS px; prefer 48 px for primary mobile actions.
- Use visible focus states, clear field errors and persistent labels.
- Avoid tiny metadata, low-contrast placeholder-only labels, unnecessary shadows and long scroll walls.
- Use a single clear primary action per screen; secondary actions must not compete visually.

## 5. Shared navigation and app shell

One account, role-aware experiences. After sign-in, the application should select the correct home based on the user's approved role and permissions. If a person has more than one role, provide a clear role switcher without creating duplicate accounts.

### Passenger bottom navigation
1. **Home** — book a supported service.
2. **Activity** — current and previous bookings.
3. **Services** — Ride, Bike/Express, Parcel, Logistics, Executive and Business where enabled.
4. **Help** — support, safety guidance and case status.
5. **Account** — profile, preferences, verification and sign-out.

Do not show a Wallet tab until a real ledger, balance and payout/refund rules exist. Payment history may appear under Activity when actual payment records exist.

### Driver bottom navigation
1. **Work** — availability and eligible requests.
2. **Trips** — active and past trips.
3. **Earnings** — verified fare/payment/settlement records only.
4. **Vehicle** — vehicle records, status and documents.
5. **Account** — profile, support, safety and settings.

### Business navigation
1. **Overview**
2. **Requests**
3. **Deliveries**
4. **Team**
5. **Account**

### Admin desktop/tablet navigation
- Overview
- Live Operations
- Bookings
- People
- Driver & Vehicle Review
- Safety Cases
- Payments
- Business & Logistics
- Cities & Services
- Reports
- Staff & Permissions
- Audit Log

On phones, admin navigation becomes a compact menu with the current section and role scope always visible. The console must remain usable on an iPhone for basic review, but high-risk decisions should require sufficient screen space and deliberate confirmation.

## 6. Passenger screen specifications

### P01 — Welcome and sign-in
- Clear TIMOVO wordmark and short value proposition.
- Sign in / Create account as the primary choices.
- Explain the verification/contact method before sending an OTP or email link.
- Never ask for a password or OTP in support chat.
- Preserve existing authentication behaviour and account records.

### P02 — Passenger Home
- Compact header with greeting and selected pickup location.
- Large pickup/destination entry panel at the top.
- “Where are you going?” destination field and pickup confirmation.
- Small “Use current location” control only if location permission is granted.
- Service shortcuts in a two-column or compact list layout with original line icons, not emoji.
- Show only services available in the selected area; unavailable services can be labelled “Not available here yet.”
- A discreet AI booking entry: “Tell TIMOVO where you need to go.”
- Recent places only when user has opted into or reasonably expects saved history.
- Avoid giant hero photography and long marketing copy.

### P03 — Service selection
- Simple service tiles with icon, name, short explanation and availability.
- Ride, Bike/Express, Parcel, Logistics, Executive and Business categories.
- Show capacity/eligibility notes only when accurate.
- Selecting a service opens the correct service-specific request form.
- No fabricated prices, service coverage or driver availability.

### P04 — AI booking conversation
- Chat-like but task-focused panel with text and voice input when supported.
- AI asks for one missing detail at a time.
- Show structured booking summary: service, pickup, destination, timing, parcel/cargo details where applicable, passenger/contact requirements.
- AI may explain supported services but must query actual availability and approved tariff/driver-offer data.
- For rides, driver proposes the fare; passenger reviews and accepts. AI must not override driver-set pricing.
- Before creating a booking, show a complete summary and a clear **Confirm booking request** action.
- No booking is created from an ambiguous conversation or unconfirmed suggestion.
- If the AI feature is unavailable, show the manual form without blocking the user.

### P05 — Manual booking form
- One-column form on phone; grouped sections with clear progress.
- Pickup, destination, service/capacity, date/time if supported, and service-specific details.
- State/city selection must reflect active service areas; do not infer a city from an incomplete address.
- Explain the driver-proposed fare model before submitting a ride request.
- Inline validation and a review screen before submission.
- Keep existing booking fields and backend semantics intact until separately tested.

### P06 — Driver offers
- Each offer card shows driver identity, rating only if grounded in real reviews, offered fare, vehicle type and genuine availability/status.
- Compare offers in a clear list; no fake “recommended” badge without a defensible rule.
- Accept action explains the fare and cancellation/payment terms.
- Prevent duplicate acceptance and show the actual server response.

### P07 — Assigned driver and exact vehicle
- Prominent driver name and contact controls.
- Vehicle card must show the exact assigned vehicle: make/model, type, colour, registration plate and approved photo when available.
- State explicitly: “Check this vehicle before entering.”
- Passenger confirmation action before trip start.
- If the vehicle changes, show the replacement details and require fresh passenger confirmation.
- Never show the driver's latest registered vehicle as a substitute for the vehicle actually assigned to this booking.

### P08 — Active trip
- Map is the main context only when a valid map/location source is available.
- Stable bottom sheet: driver, exact vehicle, trip stage, destination and support.
- Live location includes last-updated time; stale location is labelled clearly.
- Voice/call/message actions appear only if implemented and permissioned.
- Safety/report control is visible without being confused with emergency dispatch.
- Emergency guidance must accurately state that the current emergency action opens the phone dialler; it does not dispatch TIMOVO responders.

### P09 — Completion, payment and review
- Show completed status only after authoritative backend confirmation.
- Payment status separated from trip status.
- Show receipt/reference only when a real payment record exists.
- Do not claim a refund has been issued until provider confirmation.
- Rating and feedback are optional and tied to the completed trip.
- Provide report/problem action.

### P10 — Activity, Help and Account
- Activity separates active, completed and cancelled requests.
- Help supports reference-based cases and clear status.
- Account includes profile, contact verification, preferences and sign-out.
- No false wallet balance, unsupported rewards or unimplemented subscription features.

## 7. Driver screen specifications

### D01 — Driver onboarding
- Short, staged checklist: profile, service area, vehicle, required documents, review status.
- Explain why each document is needed and who can review it.
- Save progress safely; do not imply approval before review.
- Show specific resubmission reason and appeal route.

### D02 — Driver Work home
- Clear availability toggle with a confirmation state from the server.
- Display active city and enabled service types.
- Show only eligible requests.
- Explain why a driver is ineligible (e.g. vehicle review pending, inactive city, expired document) without exposing internal risk signals.
- No fake demand heatmap or fabricated earnings estimate.

### D03 — Request and fare offer
- Booking details with pickup/destination summary, service type, requested capacity and any necessary cargo notes.
- Driver enters their proposed fare; show currency and clear validation.
- No passenger bidding model: driver sets the offer, passenger decides whether to accept.
- Show request expiry and actual server status.
- Driver chooses the specific approved vehicle for the offer once vehicle binding is implemented.

### D04 — Accepted trip
- Passenger pickup details and permitted contact actions.
- Exact vehicle used for this trip.
- Status sequence: accepted → arrived → in progress → completed, subject to backend-authorised transitions.
- Clear no-show/cancellation process and reason capture.
- Safety and support remain available.

### D05 — Earnings and payment history
- Separate trip fare, platform fee (only if approved and configured), payment collected, payable and payout state.
- Show pending versus settled clearly.
- Never invent a wallet balance or mark payout complete without a real ledger/settlement.
- Explain refunds, adjustments and disputed amounts.

### D06 — Vehicle and account
- Multiple vehicle records with individual approval state.
- Colour, make/model, type, plate and photo where captured.
- Active/inactive status and document expiry.
- Driver can request a correction or replacement review; cannot self-approve a vehicle.

## 8. Business and logistics screens

- Business overview with active requests, delivery status and exception queue.
- Team members with role-limited access.
- New request form with pickup, destination, time window, parcel/cargo dimensions, weight, handling instructions and contact details as applicable.
- Quote state: requested, assessing, quoted, accepted, scheduled, in transit, delivered, exception or cancelled.
- Delivery chain-of-custody and proof-of-delivery only when the evidence mechanism exists.
- Heavy equipment and oversized cargo require manual capacity/safety review before acceptance.
- Clear prohibited/restricted goods rules.
- Invoice and account statements only when real finance records support them.

## 9. Admin and city operations screens

### A01 — Operations overview
- Queue counts for pending bookings, active trips, overdue cases, verification and payment exceptions.
- City/service filters.
- Last-updated timestamp and degraded/unknown state for each data source.
- No global green status if data is stale or staff coverage is absent.

### A02 — Live operations
- Map/list switch; list remains usable when map data is unavailable.
- Show only authorised active trips and relevant driver location.
- Stale-location warning and last update time.
- City and service scope always visible.

### A03 — Verification queue
- Case-based document review with restricted evidence access.
- Approve/reject/request-resubmission decisions require reason and reviewer identity.
- Vehicle reviewed independently from driver identity.
- Appeal and audit history.

### A04 — Safety case desk
- Severity, case owner, acknowledgement, linked booking and escalation state.
- Restricted evidence access and event history.
- Allegation is not a finding; temporary restrictions need reasons and review.
- Display actual staffed hours and emergency instructions.

### A05 — Payments and reconciliation
- Payment attempt, provider reference, amount, currency and reconciliation status.
- Refund state only when supported by provider-confirmed workflow.
- No support-agent ability to mark payment successful.
- Dual approval for high-impact refund actions where feasible.

### A06 — Cities and services
- State/city/service activation status, operating hours, assigned city lead, eligible driver/vehicle supply and readiness gates.
- Draft, readiness review, pilot, active, paused and retired states.
- Pausing a service stops new bookings but preserves active-trip support.
- National ambition is not represented as nationwide live availability.

### A07 — Staff, permissions and audit
- Individual staff identities, role scope, expiry and access review.
- Least-privilege access and server-side checks.
- Every privileged action records actor, reason, target and outcome.
- No shared admin credentials or silent impersonation.

## 10. Reusable components and states

Shared components:
- App header and role-aware bottom navigation.
- Service tile.
- Address/pickup field.
- Searchable city selector.
- AI booking message and structured summary.
- Booking/offer card.
- Driver identity and vehicle card.
- Status pill with text and icon.
- Fare and payment summary.
- Confirmation sheet.
- Empty, loading, error and offline states.
- Safety/report entry.
- Support case card.
- Admin audit event.

Each data-driven component must support:
- Loading.
- Empty/no matching result.
- Success/confirmed.
- Pending/awaiting another party.
- Failed with recovery action.
- Offline/degraded.
- Stale data with timestamp.
- Permission denied.

Do not use skeleton loaders indefinitely. If a request fails, preserve safe user input and explain whether it was saved.

## 11. Mobile-first and low-data requirements

- Design first for 360–390 px wide phones, then tablet and desktop.
- Keep primary action within easy thumb reach where practical.
- Avoid heavy background video, autoplay, large stock photos and unnecessary animation.
- Use CSS/vector icons and small compressed assets.
- Lazy-load noncritical images.
- Keep forms short and progressively disclose optional fields.
- Support keyboard navigation and screen readers.
- Ensure controls remain usable with enlarged text.
- Handle poor connectivity: preserve draft inputs locally only where privacy-safe; show pending submission state and avoid duplicate booking creation.
- Do not claim live tracking when the last location update is stale.

## 12. Motion, icons and graphic language

- Use a consistent original line-icon family with rounded joins and consistent stroke weight.
- Do not use emoji as permanent service or navigation icons.
- No decorative animated gradients or moving backgrounds.
- Use brief state transitions only when they communicate a real change.
- Use an original route-line motif sparingly in onboarding or empty states, never behind dense form text.
- Map visuals must reflect a real map provider/source; do not draw a fake map and present it as live navigation.
- Any future illustrations should be original, lightweight SVGs and optional—not a blocker for functionality.

## 13. Accessibility and quality gates

- Verify text/background contrast to WCAG AA.
- Minimum 44 × 44 px touch targets.
- Labels persist when fields are filled; placeholder is not the only label.
- Error messages identify the field and how to fix it.
- Status has text and icon in addition to colour.
- Screen reader names for icons and controls.
- Focus is visible and logical.
- Respect reduced-motion preferences.
- Test narrow phones, low-end Android, iPhone Safari, large text and poor network.

## 14. Implementation and preservation rules

This is a design specification only. Do not treat it as permission to edit `index.html`, CSS, JavaScript, database schema, RLS, Edge Functions, Storage, secrets, accounts, payment configuration, Cloudflare or Supabase.

When implementation is separately authorised:
1. Work on `feature/timovo-live-trip-map`, never directly on `main`.
2. Inspect current branch head and diff before edits.
3. Preserve existing authentication, profiles, booking requests, driver offers, vehicles, notifications, trip messages, safety reports and admin workflows.
4. Build one screen/flow at a time and keep existing backend contracts unless a reviewed additive migration is required.
5. Run static checks and synthetic end-to-end tests in an isolated environment.
6. Do not deploy or merge to production until full database/Auth/Storage backup and isolated restore are proven.
7. Require explicit approval for any production change or deployment.

## 15. Known implementation blockers

The design is not proof that all screens or backend features exist. Important dependencies remain:
- Full database, Auth and Storage backup and isolated restore are incomplete.
- Authorization test matrix is written but not executed in an isolated environment.
- Exact vehicle binding to a booking is not implemented in the reviewed schema/flow.
- Successful-payment cancellation and refund execution/status workflow is incomplete.
- Real-time map/location freshness and communications must be tested.
- Safety case staffing, support hours and response capacity are not established.
- City-by-city supply and service readiness must be proven.

Therefore, the first visual implementation should prioritise a clean, role-specific shell and existing working actions, while clearly labelling unavailable features. Do not create fake buttons or demo data in the live experience.

## 16. Owner review and acceptance

The proposed direction is **Atlantic Teal**, replacing the previous dark gold direction. It intentionally avoids large decorative photographs and keeps the screens functional, bright and easy to scan.

Approval should cover:
- Atlantic Teal palette and light-mode default.
- Passenger and driver navigation structure.
- AI booking entry and manual fallback.
- Exact assigned-vehicle presentation and confirmation.
- Admin role and permission separation.
- No photos as decorative page backgrounds.
- Mobile-first and low-data principles.

Until approved, treat these as design decisions proposed for review, not final production styling.
