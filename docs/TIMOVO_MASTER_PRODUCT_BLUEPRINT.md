# TIMOVO — Master Product Blueprint
Version: 1.0
Status: Canonical product and implementation contract
Scope: Nigeria-first mobility and delivery platform, designed for controlled national and later international expansion.

This document is the single product-level source of truth for what TIMOVO must contain. The existing product structure, product architecture completion standard, and build tracker remain supporting implementation documents. If implementation conflicts with this blueprint, preserve production data and working behaviour first, then reconcile the code and documents through a reviewed change.

## 1. Product promise and non-negotiable principles

TIMOVO is one platform, one brand, and one account system for passengers, drivers, delivery customers, delivery partners, and authorised operations staff. A person may hold more than one permitted role; role switching must be explicit and must not create duplicate accounts.

Brand promise: **Every Move, Elevated.** The product should feel premium, dependable, simple, accessible, and affordable for everyday Nigerian mobility.

Non-negotiables:
- Upgrade, do not destroy: retain existing accounts, profiles, bookings, messages, verification records, payment history, and valid identifiers.
- Driver sets the fare. The passenger sees the driver's offered price and chooses; do not replace this with passenger bidding or counteroffers.
- No fake supply, driver availability, ratings, demand heat, ETAs, completed trips, support coverage, service-area approvals, payment success, or safety response claims.
- Separate driver recruitment from permission to receive live trip requests. A person can apply while a city or service is not yet operational.
- Fail closed for safety-critical or compliance-gated actions; explain the reason and next step.
- Test in preview first. Production deployment, destructive migrations, live payment collection, payouts, and public store release require explicit release approval.
- Mobile-first, low-bandwidth tolerant, responsive web, Android, and iOS experiences must share consistent product rules.

## 2. People, roles, and workspaces

### Public visitor
Can explore services, coverage, safety information, pricing principles, help, and driver opportunities; create or access an account.

### Passenger
Can manage a profile, request and schedule rides where enabled, compare driver offers, track an accepted trip, contact support, manage safety settings, view trip history and receipts, and rate or report a completed trip.

### Driver
Can apply, submit identity and vehicle evidence, track verification, manage vehicles and availability, receive and respond to eligible requests, set/submit an offer price, navigate an accepted trip, communicate safely, record trip milestones, view earnings and payout status, and access driver protection/support.

### Delivery customer
Can request an eligible parcel delivery, enter sender and recipient details, review the delivery offer, track progress, and confirm handover using a recipient code or approved proof.

### Delivery partner
Can apply and verify, manage availability, receive delivery requests, record collection and handover milestones, and view delivery earnings and support.

### Operations/admin
Can only access capabilities granted by role and permission. Sensitive actions require audit logging and, where appropriate, re-authentication or MFA.

### Role and permission rules
- One authenticated identity and profile; roles are entitlements, not separate accounts.
- Role changes must be explicit, visible, reversible, and validated server-side.
- A driver must not access another driver's private documents, trips, earnings, or profile controls.
- Passengers must only access their own bookings, payment records, support cases, and safety contacts.
- Admin access must use a least-privilege permission matrix; no client-side role flag is sufficient authority.
- Every privileged change records actor, action, target, timestamp, reason, and outcome.

## 3. Information architecture and navigation

### Public website
Primary: Home, Ride, Delivery, How TIMOVO Works, Drive With Us, Coverage, Safety, Help.
Actions: Book a Ride, Send a Parcel, Become a Driver, Sign In / Create Account.
Footer: About, Contact, Terms, Privacy, Safety, Driver Terms, Passenger Terms, Refund/Cancellation Policy, Accessibility, social channels only when real.

### Passenger workspace
Mobile primary navigation: Home | Trips | Activity | Safety | Account.
Secondary destinations: Saved Places, Scheduled Rides, Payments, Receipts, Support Cases, Notifications, Preferences, Privacy & Security, Invite/Benefits (only if implemented).

### Driver workspace
Mobile primary navigation: Home | Requests | Earnings | Safety | Account.
Secondary destinations: Driver Application, Verification, Vehicles & Documents, Trip History, Availability, Performance, Support, Notifications, Payout Settings, Privacy & Security.

### Operations workspace
Overview; Live Operations; Trips & Dispatch; Drivers; Passengers; Delivery; Service Areas; Safety & Trust; Support; Payments & Reconciliation; Refunds & Disputes; Reports & Analytics; Content & Communications; Access & Settings; Audit Log; Launch Readiness.

Navigation requirements:
- Every visible item opens a real screen or a clearly labelled unavailable/coming-soon state; no dead buttons.
- Navigation reflects authenticated role and permissions, not merely CSS visibility.
- Preserve deep links and browser back behaviour.
- Mobile navigation respects safe areas, keyboard, screen readers, and 44px minimum touch targets.
- Menus close with Escape and outside click; focus is returned to the trigger.
- Loading, empty, error, offline, permission-denied, and success states are designed for each major destination.

## 4. Passenger experience

### Discovery and account
- Explain available ride and delivery products before asking for unnecessary data.
- Sign up, email confirmation, login, logout, password reset, session expiry, and account recovery must be predictable.
- Profile: legal/display name as required, verified phone/email status, profile image, emergency preferences, and privacy controls.
- Persist profile changes to the database and confirm with a read-after-write check; do not rely on temporary UI state.

### Ride request
- Pickup and destination search with map pin adjustment and clear address confirmation.
- Support current location only with permission; allow manual entry.
- Ride type and passenger/route details; schedule later where enabled.
- Show fare rules and the driver's offered price transparently.
- Show vehicle class, make/model, colour, registration plate, driver identity/photo, rating (only if earned), and relevant verification state before pickup.
- Passenger reviews available offers and chooses one; no misleading countdown or fabricated availability.
- Booking confirmation includes pickup, destination, offer, driver/vehicle, cancellation terms, and support access.

### Trip lifecycle
Requested → Searching/Offering → Driver Accepted → Driver En Route → Arrived → Pickup Confirmed → In Progress → Completed.
Terminal/exception states: Cancelled by Passenger, Cancelled by Driver, Expired, No Match, Safety Hold, Disputed.
- Use a pickup PIN/OTP or equivalent confirmation before starting a trip.
- Show trip progress, verified live location when available, ETA only when supported by actual location/routing data, and clear connectivity state.
- Passenger can share trip status with chosen contacts and access emergency/help controls.
- Completion generates a receipt and allows rating, feedback, report, and support follow-up.
- Cancellation reasons and any fee must be transparent and policy-driven.

### Passenger account
Profile, saved places, preferences, trip history, receipts, payment methods/tokens, notifications, safety contacts, privacy/security, support history, account closure request, and data/privacy request flows.

## 5. Driver recruitment and driver workspace

### Recruitment funnel
Public driver information → eligibility and service-city selection → account/login → application → identity evidence → licence and vehicle evidence (as applicable) → review → decision with reason → onboarding → activation for approved service → availability.
- Application status is visible and understandable.
- Save/resume application; show required documents, accepted formats, upload progress, expiry dates, and resubmission.
- Review decisions: Submitted, Under Review, More Information Required, Approved, Rejected, Suspended, Expired.
- Rejection/suspension includes a reason and appeal or support route.
- Approval alone does not imply live dispatch access where city/service compliance is not approved.
- Driver recruitment remains open independently of ride activation.

### Driver home and requests
- Clear online/offline state with confirmation and eligibility reason.
- Request card shows pickup/destination context, estimated distance/time only if grounded, service type, passenger-provided details allowed by privacy policy, and driver-set price/offer action.
- Driver can accept/decline within clear rules; no hidden penalties.
- Prevent conflicting active trips and stale/double acceptance with server-side transaction/locking.
- Clear pickup, arrived, start-trip PIN, in-progress, complete milestones.
- Offline, location denied, GPS stale, no requests, service disabled, and account restriction states must explain what to do.

### Driver earnings and protection
- Daily/weekly/monthly summaries sourced from completed trips and ledger entries.
- Per-trip gross, platform fee, adjustments, refunds/chargebacks where relevant, net, payout status, and downloadable statements.
- Distinguish estimated earnings from settled/available balance.
- Driver can review cancellation, no-show, passenger conduct, safety, and fare disputes.
- Appeals and support cases show reference ID, status, updates, and evidence submission.
- Never promise instant payout or guaranteed demand unless operationally supported.

### Driver profile and quality
Vehicle records, insurance/inspection where required, document expiry reminders, service areas, ratings/reviews with moderation/appeal, trip performance, availability schedule, communication preferences, and account security.

## 6. Delivery product

- Parcel category, size/weight restrictions, prohibited items, pickup/drop-off, recipient details, contact preferences, delivery offer, and transparent price.
- Driver/partner eligibility and vehicle fit checks.
- Collection confirmation, in-transit status, recipient OTP, proof of handover, failed delivery reason, return workflow, support and dispute.
- Live tracking only while location is available and consent/legal basis exists.
- Delivery-specific prohibited goods, claims, liability, cancellation, and refund policy must be published before launch.
- Delivery is separately feature-gated by city and operational readiness.

## 7. Pricing, matching, dispatch, maps, and service areas

- Driver-set fare remains the core marketplace mechanic.
- Fare offer must be explicit, timestamped, attached to a booking, and immutable in the audit history; revisions create a new offer/version.
- Matching considers eligibility, service type, vehicle, service area, driver status, and existing active workload. Do not silently rank by invented demand or quality.
- Server is authoritative for acceptance, assignment, trip transitions, and conflict prevention.
- Maps: pickup/drop-off geocoding, route display, driver location, and ETA only from a real routing/location provider.
- Service area model must define city, boundaries, enabled services, operating status, compliance evidence, owner, effective date, and review date.
- A service city listed for recruitment is not necessarily approved for live trips.
- Service area states: Proposed, Evidence Required, Under Review, Approved for specified services, Paused, Rejected, Retired.
- No booking dispatch until service-specific operational/compliance gates are satisfied.
- Manual dispatch and support overrides must be permissioned, reasoned, and audited.

## 8. Safety, identity, trust, and incident response

Passenger and driver safety controls:
- Identity, phone/email, driver licence, vehicle ownership/authorisation, and relevant vehicle documents.
- Pickup PIN/OTP and trip state integrity.
- Trip sharing and trusted contacts.
- In-trip emergency action with accurate local instructions and clear limits.
- Report a safety issue, lost item, misconduct, collision, harassment, fraud, or suspicious activity.
- Safety case priority, acknowledgement, escalation, evidence retention, restricted access, and outcome communication.
- Driver/passenger block and risk review where legally and operationally appropriate.
- Ratings and reports must be protected from retaliation and abuse.
- Emergency features must never imply that police/ambulance or a staffed response centre has been contacted unless that integration/action actually succeeded.
- Publish realistic safety/support hours and response commitments; do not claim 24/7 if unstaffed.

## 9. Communication and support

- In-app trip-linked messaging with sender/recipient authorisation, timestamps, delivery/read state where supported, abuse reporting, and retention rules.
- Mask personal phone numbers where feasible; never expose private contact data by default.
- Notifications: in-app and push/email/SMS only when configured and delivery status is known.
- Support case lifecycle: Open → Acknowledged → In Progress → Waiting for User/Partner → Resolved → Closed; Reopened where allowed.
- Each case has reference number, category, priority, linked booking/trip, assigned team where staffed, updates, attachments, and appeal/escalation.
- Do not display a fake live-chat presence or support agent.
- Provide FAQs and self-service for login, bookings, cancellations, driver applications, verification, payment/refunds, safety, and account access.

## 10. Payments, refunds, payouts, and financial controls

- Payment provider integration must use server-side secrets, signed webhooks, idempotency, and provider verification.
- Payment states: Created, Pending, Successful, Failed, Reversed, Refunded, Partially Refunded, Disputed.
- Separate booking price, driver earnings, platform fees, taxes/levies where applicable, adjustments, and settlement.
- Refund workflow records request, evidence, approval, provider action, webhook confirmation, ledger adjustment, and customer communication.
- Payout workflow records eligibility, available balance, destination verification, initiation, provider status, settlement, failure/retry, and reconciliation.
- Maintain immutable double-entry or equivalently auditable ledger; never infer balances from UI labels.
- Reconcile provider transactions, internal ledger, refunds, and payouts; surface unmatched items to finance operations.
- Test mode first. Do not activate live payments, payouts, or claim a transaction is complete without provider-confirmed status and reconciliation.
- No storing raw card details; use provider tokens/hosted checkout.

## 11. Operations and admin control plane

- Role/permission matrix for support, verification reviewers, dispatch, safety, finance, content, and super-admin.
- Operations dashboard reports actual live counts with timestamps and source; empty state if no live activity.
- Driver/passenger lookup with masked sensitive fields and access logging.
- Application and document review with approve/reject/request-more-info and reason codes.
- Trip lookup, exception queue, cancellations, disputes, service area gating, incident management, support triage.
- Finance reconciliation, refunds, payout exceptions, fee configuration with approvals.
- Content management for service notices, coverage, FAQs, policies, and maintenance banner.
- Analytics: acquisition, conversion, booking funnel, match rate, completion, cancellations, driver activation, retention, support response, safety, revenue/ledger, and city readiness.
- Export controls, retention, audit trail, and data access limits.
- Admin screens must work on mobile for critical review/incident tasks, while complex control-plane tasks may be desktop-optimised.

## 12. Account, identity, session, and data reliability

- Use one Supabase client singleton and one coherent auth/session listener.
- Signup, email confirmation, login, logout, reset, refresh, and expiry must have deterministic states.
- Logout must disable repeat taps, call the correct sign-out scope, handle errors visibly, clear in-memory private state, and route to public screen only after confirmed result. Do not clear all browser storage indiscriminately.
- Avoid duplicate listeners, stale cached profiles, role confusion, redirect loops, and session resurrection.
- Profile save must persist permitted fields, handle image upload and storage path correctly, update database row, then re-fetch/verify persisted values.
- All private reads/writes must be protected by RLS and server-side authorisation.
- Validate all user input on server; use rate limits and anti-abuse controls for auth, booking, messaging, uploads, and support.
- Uploads: private buckets for identity/driver documents, strict owner/admin policies, signed URLs with short expiry; public listing/profile assets only when explicitly intended.
- No secrets in client bundles, logs, source control, or error messages.
- Provide account export/deletion request process and privacy policy aligned to applicable Nigerian and other target-market privacy laws.

## 13. Data domains and canonical records

The schema should evolve through reviewed additive migrations, not destructive replacements. Existing tables and IDs must be mapped before any rename/drop.

Core domains:
1. Identity: auth users, profiles, role grants, sessions/security events.
2. Driver onboarding: applications, verifications, review decisions, documents, vehicles, service eligibility.
3. Marketplace: service catalogue, cities/areas, availability, fare offers, bookings, assignments.
4. Trip execution: trip events, location pings with retention, pickup verification, trip completion.
5. Delivery: parcels, delivery assignments, handover proofs, recipient confirmations.
6. Communication: conversations, messages, notification preferences, delivery attempts.
7. Trust and safety: safety contacts, incidents, reports, blocks, risk reviews, appeals.
8. Support: cases, case events, assignments, attachments, macros/FAQs.
9. Finance: payment intents, provider events, ledger accounts/entries, refunds, payouts, reconciliation.
10. Operations: service-area approvals, admin permissions, audit logs, content, feature flags.
11. Analytics: consent-aware event definitions, aggregates, retention, reporting.

Every domain needs documented ownership, access policy, retention, state transitions, indexes, idempotency, and audit requirements. Prefer additive migrations, compatibility views, backfills with validation, and reversible rollout plans.

## 14. Design system and interaction quality

- Premium, calm, confident TIMOVO identity; maintain established dark teal/obsidian, champagne-gold, and warm ivory direction.
- Clear hierarchy and concise language; avoid crowded dashboards and excessive long-scroll pages.
- Consistent spacing, typography, buttons, form fields, status chips, cards, bottom sheets, dialogs, maps, tables, and empty states.
- Accessible contrast, visible focus, semantic labels, keyboard support, reduced motion, and screen-reader announcements.
- Minimum 44px touch targets; responsive breakpoints for small iPhones through desktop.
- Forms show validation beside fields; preserve entered data after recoverable errors.
- Destructive/financial actions require confirmation and clear consequence.
- Every interactive element must work; disabled actions explain why.
- Performance: compressed responsive images, lazy loading, minimal blocking scripts, graceful low-bandwidth mode, and resilient retry.

## 15. Product extensions and future modules

Design extension points, but do not present unbuilt modules as live:
- Corporate/business accounts, employee rides, invoicing, travel policy, and monthly billing.
- School/parent transport with authorised guardians and child-safety controls.
- Accessible transport and special assistance.
- Intercity and scheduled routes.
- Fleet and business driver management.
- Subscription/loyalty/rewards and referral programmes with fraud controls.
- Driver vehicle rental/lease partners and maintenance.
- Airport, events, and tourism transport.
- Merchant/logistics integrations and business parcel APIs.
- Multi-country, multi-currency, language, tax, and localisation support.
Each extension requires a product brief, legal/operational review, feature flag, data model, support plan, and acceptance tests before launch.

## 16. Launch readiness and release gates

A service can launch only when its own gates pass; recruitment and public information can operate before live dispatch if clearly labelled.

Gate A — Product integrity:
- No dead buttons, broken routes, duplicate screens, or misleading claims.
- Signup/login/logout/reset/profile persistence verified on real supported devices.
- Passenger and driver navigation, role permissions, and deep links tested.
- Responsive/accessibility and low-bandwidth checks passed.

Gate B — Marketplace:
- Driver application/review/activation works end-to-end.
- Service area and service type explicitly approved.
- Driver availability, fare offers, matching, acceptance, and conflict handling verified.
- Pickup PIN, live trip state, cancellation, completion, receipt, and support verified.

Gate C — Trust and operations:
- Identity/document access and RLS tested.
- Safety escalation and incident ownership staffed.
- Support workflows and published hours accurate.
- Admin permissions, MFA, and audit log verified.

Gate D — Financial:
- Provider test transactions, webhook signature, idempotency, refunds, ledger and reconciliation tested.
- Live collection and payouts separately approved and operationally supported.

Gate E — Distribution:
- Android signed release, store listing, privacy/data safety disclosures, permissions, crash reporting, and review assets complete.
- iOS signing and App Store distribution require Apple Developer membership; until affordable, continue iOS code and simulator/static checks without claiming App Store readiness.
- Website production deploy only after preview acceptance, backup/rollback plan, and explicit approval.
- Public launch announcement only after the corresponding city/service gates are passed.

## 17. Build sequence and completion definition

Build and verify in this order, without deleting or destabilising existing functions:
1. Stabilise account/session/logout and profile persistence.
2. Make all navigation and public/driver calls-to-action functional.
3. Complete passenger and driver responsive workspaces and all empty/error/loading states.
4. Complete driver recruitment, document review, and service eligibility.
5. Complete booking, driver-set fare offers, matching, and trip state integrity.
6. Complete maps, location permissions, trip sharing, and safety workflows.
7. Complete communication, notifications, and support cases.
8. Complete operations control plane and service-area approvals.
9. Complete delivery workflow and future modules behind feature flags.
10. Complete payment test mode, ledger, refund/payout reconciliation; activate live finance only after approval.
11. Complete device, accessibility, security, performance, and regression testing.
12. Prepare signed store builds and staged public release when account, funding, operational, and compliance prerequisites are met.

A module is **Done** only when its screens exist, actions work, data persists, authorisation is tested, loading/empty/error/offline states exist, analytics/audit requirements are met, and automated plus device-level acceptance checks pass. Documentation alone is not implementation. A preview build is not a production launch. A submitted application is not an approved driver. A listed city is not a live service area. A successful client-side animation is not a completed server transaction.

## 18. Current known constraints to preserve during implementation

- Production website is Cloudflare Pages at https://timovo.pages.dev/; repository is XpensiveMide/Timovo; Supabase project is xgtqeoeuxlvqwyqyolki.
- Do not migrate production hosting or replace the current Supabase project.
- Current production data and accounts must be preserved.
- Driver recruitment must remain possible even where live ride service is not approved.
- Driver-set fares are the selected pricing model.
- Existing production service-city records are not proof of service-area compliance approval; do not enable dispatch without evidence.
- Live payment/payout activation is gated.
- The user currently has no computer and cannot fund Apple Developer membership; continue Android and web, and continue iOS work without promising App Store release.
- All changes should be made on a protected development branch, preview-tested, reviewed, and only then proposed for production.
