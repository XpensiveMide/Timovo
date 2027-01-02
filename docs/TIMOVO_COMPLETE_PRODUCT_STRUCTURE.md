# TIMOVO — Complete Product Structure & Experience Blueprint

Status: implementation blueprint for the unified TIMOVO product.
Principle: one brand, one account, role-aware workspaces, one consistent design system.
Scope: responsive website and Android app. iOS distribution remains separate.
Non-negotiables: preserve existing accounts, profiles, bookings, messages, verification records and payment history; no destructive migrations; no live payments or dispatch activation without separate operational approval.

## 1. Product architecture

TIMOVO is a mobility and delivery platform with four connected workspaces:
- Public / discovery: explain services, recruit drivers, show coverage and trust information.
- Passenger: discover, book, track, pay when enabled, manage trips and get help.
- Driver: apply, verify, go online when approved, receive/accept requests, complete trips and track earnings.
- Operations / administrator: approve service areas, review drivers, monitor trips, manage support, safety, disputes and platform health.

A single authenticated account may hold more than one permitted role. The active role is explicit and switchable where the account is entitled to it. Never silently change a user's role or erase role-specific data.

## 2. Global navigation and shell

### Public website
Top bar: TIMOVO mark; Services; How it works; Drive with us; Coverage; Safety; Help; Sign in / Create account.
Primary CTA: Book a ride (if service is not live in the visitor's area, explain availability and allow interest registration; do not imply a confirmed booking).
Secondary CTA: Become a driver.
Public footer: service links, driver recruitment, safety, help/contact, legal, privacy, accessibility and social links.

### Passenger mobile navigation
Bottom tabs: Home | Trips | Activity | Safety | Account.
- Home: service selector, pickup/drop-off, map/area availability, fare/vehicle choices, schedule option, booking progress.
- Trips: active, upcoming/scheduled, completed and cancelled; each trip opens a full trip detail.
- Activity: notifications, messages, receipts and account activity.
- Safety: trusted contacts, share trip, emergency assistance, report issue and safety guidance.
- Account: profile, verification where required, payment methods when enabled, preferences, privacy, support, sign out.

### Driver mobile navigation
Bottom tabs: Home | Requests | Earnings | Safety | Account.
- Home: online/offline state, service-area status, verification status, today's activity and demand context.
- Requests: nearby and scheduled requests, route details, estimated distance/time, passenger trust signals, transparent driver-set fare, accept/decline and active trip.
- Earnings: daily/weekly/monthly totals, completed trips, fees, adjustments, payout status, downloadable statements and goals.
- Safety: emergency tools, trip sharing, passenger issue reporting, incident and support cases.
- Account: profile, vehicle(s), documents, availability, service types, preferences, help and sign out.

### Admin desktop/mobile navigation
Overview | Live Operations | Trips & Dispatch | Drivers | Passengers | Service Areas | Safety & Trust | Support | Payments & Reconciliation | Reports | Content & Communications | Access & Settings.
Admin navigation must be permission-gated and must not expose admin destinations to normal accounts.

## 3. Core passenger journeys

1. Discover service: choose ride, motorcycle ride where permitted, parcel/courier, or intercity where enabled. Show only services enabled in the actual area.
2. Set pickup and destination: map pin plus editable addresses, landmarks and saved places; validate service coverage before booking.
3. Choose time: ride now or schedule for later where supported.
4. Review: show vehicle class, fare estimate/confirmed fare, driver-set offer if applicable, route, pickup details, cancellation rules and payment method.
5. Confirm: create a pending request only when backend service-area and dispatch gates pass. Never present a pending request as a confirmed driver.
6. Match: show driver/vehicle identity, registration plate, rating, arrival estimate and contact options after a real driver accepts.
7. Pickup: secure pickup PIN/code where supported; passenger can verify driver and vehicle.
8. In trip: live location, route, ETA, share trip, safety assistance and support.
9. Complete: receipt, transparent fare breakdown, rating/review, tip only if legally and operationally supported, report issue.
10. Aftercare: trip history, refunds/disputes, support status and rebooking.

## 4. Core driver journeys

1. Driver recruitment landing page: vehicle types accepted, requirements, no-vehicle pathway if available, service-area status, transparent review process and application CTA.
2. Account: create/sign in; preserve existing account; show driver application intent.
3. Application: identity, phone/email verification, address, operating city, service types, licence and vehicle information; document uploads are private.
4. Review: submitted / needs information / approved / rejected with reason and appeal or resubmission path.
5. Activation: approved drivers see service-area availability and can go online only where operations are active.
6. Work: receive real requests, inspect route and fare, accept/decline, navigate, pickup verification, trip status, completion.
7. Earnings: ledger-based totals, fees, adjustments and payout status. No fabricated earnings or payout promises.
8. Quality: ratings, cancellations, complaints, safety and fair appeal history.
9. Retention: availability calendar, service preferences, goals and verified announcements.

## 5. Driver-set fare policy

TIMOVO retains the founder's chosen model: the driver sets the fare/offer. Do not switch to passenger bidding or copy inDrive's counter-offer model.
- Display the driver's fare clearly before passenger acceptance.
- Passenger can compare available driver offers and choose, subject to actual dispatch design.
- Explain what is included and any toll/waiting/extra charges before confirmation.
- Store fare snapshots with each request/trip; do not retroactively alter an agreed fare.
- Provide transparent cancellation, no-show, dispute and adjustment rules.
- Any platform fee or commission must be disclosed before the driver accepts.

## 6. Delivery and future service modules

Parcel delivery: sender, recipient, pickup/drop-off, parcel category/size, prohibited items policy, price, driver/vehicle details, live tracking, recipient OTP and proof of handover.
Intercity: origin/destination, date/time, seat/vehicle capacity where relevant, luggage rules, driver/vehicle verification, pickup points and route updates.
Vehicle categories and service modules are feature-flagged by region; hidden/disabled services must not appear as bookable.

## 7. Safety, identity and trust

- Passenger and driver identity verification appropriate to risk and local law.
- Driver licence, vehicle registration, roadworthiness/insurance checks as applicable.
- Pickup PIN/OTP; trip sharing; trusted contacts; emergency call/help; incident reporting.
- Driver and passenger ratings with moderation and appeal.
- Block/report flows, lost-property flow, harassment/unsafe-conduct escalation.
- Support case ID, status, timestamps and escalation route.
- Minimise sensitive data exposure; never reveal private phone numbers if masked calling is available.
- Admin actions audited; least-privilege roles; MFA for administrators.
- Do not claim 24/7 emergency response unless staffed and operationally verified.

## 8. Communication and support

In-app trip-linked chat with sent/delivered/read states; call option only when supported; attachments restricted and scanned; report/block; support case history.
No fake online indicators or fabricated message delivery. Keep booking and support communications separate but linked to trip IDs.

## 9. Payments and money

Payment methods, authorisation, charge, refunds, driver payouts, reconciliation and receipts must be distinct states. Clearly label test mode. No production charging or payouts until provider activation, webhook signature validation, idempotency, refund/reconciliation, fraud controls and support operations are verified. Never store raw card data.

## 10. Admin and operational control

- Approve service areas only after local operational/compliance evidence.
- Driver review queue and audit trail.
- Real-time trip board only from real backend events.
- Dispatch health, cancellations, completion and response metrics.
- Support case ownership, SLA and escalation.
- Safety incidents with restricted access.
- Payments/refunds/reconciliation with audit trail.
- Content, notifications and service announcements.
- Role-based access, MFA, admin audit log, feature flags and rollback.
- Reports must distinguish live, test, estimated and unavailable data.

## 11. Account, session and profile reliability

- One Supabase auth client per app shell; one canonical auth state listener.
- Login, signup, email confirmation, password reset, refresh and sign-out have explicit loading/success/error states.
- Sign-out awaits local sign-out, clears in-memory role/profile state, routes to public screen and prevents stale dashboard reappearance.
- Do not indiscriminately clear all local storage or sign out other devices without explicit product policy.
- Profile save must be confirmed by a fresh read after write; show persistent failure details and preserve entered values.
- Avoid redirect loops and duplicate listeners; handle expired/invalid refresh tokens gracefully.
- Test website Safari and Android WebView session behaviour separately.

## 12. Visual design system

Brand: premium, calm, trustworthy Nigerian mobility brand. Existing dark teal/obsidian, champagne-gold and warm ivory identity is retained, with accessible contrast and a restrained accent green for positive states.
- One source of truth for tokens: colour, spacing, typography, radii, shadows, elevation, focus and motion.
- Typography hierarchy: display, page title, section title, body, metadata, helper/error text.
- 8pt spacing scale; consistent cards and field heights; clear touch targets (minimum 44px).
- Mobile-first layouts; sticky top context where useful; bottom navigation for passenger/driver; responsive sidebar on admin desktop.
- Every screen has loading, empty, error, offline, permission-denied and success states.
- Avoid excessive stacked panels, duplicated navigation, tiny text, nested accordions and long scrolling forms.
- Forms are grouped into short steps with progress, save/resume where appropriate and clear validation.
- Use real maps/data only; skeletons while loading; never decorative fake live map pins or fake driver availability.
- Accessibility: semantic labels, keyboard/focus states, contrast, reduced motion, screen-reader status announcements.

## 13. Screen inventory to complete

Public: landing, services, how it works, coverage/service status, driver recruitment, safety, help/contact, terms, privacy.
Shared auth: sign in, sign up, email verification, forgot/reset password, session-expired state, role selection/switching.
Passenger: home/booking, offers/vehicle selection, booking status, live trip, scheduled trips, trip details/history, receipts, activity/messages, safety, profile, settings, support.
Driver: recruitment, application steps, application status, verification/documents, driver home, availability, requests/offers, active trip, trip history, earnings/ledger/payouts, ratings/quality, safety, profile/vehicle, settings, support.
Admin: overview, dispatch, trips, drivers, passengers, service areas, safety, support, payments/refunds, reports, communications, security/access, audit log.
Shared states: no network, location denied, service area inactive, no drivers, request expired, driver cancelled, passenger cancelled, payment pending/failed/refunded, verification pending/rejected, support case open/resolved.

## 14. Release and quality gates

Before public launch: complete end-to-end tests for signup/login/logout, session persistence, profile save/refresh, booking validation, driver application/review, driver accept/complete, notifications, support and safety. Test mobile Safari, Android Chrome and Android WebView.
Service-area approval and operational driver supply must be real. Do not launch ride booking in areas without approved operations. Driver recruitment and account creation may be public independently.
Use preview builds first; review diffs and tests; protect production data; take backups before schema changes; do not merge broad unrelated work as an auth fix.
