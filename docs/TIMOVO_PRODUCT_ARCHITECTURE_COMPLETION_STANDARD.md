# TIMOVO — Product Architecture Completion Standard

This document completes the product blueprint with the cross-cutting rules that must apply to every screen, service and release. It supplements `TIMOVO_COMPLETE_PRODUCT_STRUCTURE.md`; it does not authorize production deployment, live dispatch, payment activation or destructive data changes.

## A. Product-wide principles

1. One TIMOVO brand, one account, one identity and a role-aware experience.
2. Passenger, driver and operations journeys share common identity, notifications, support, safety and design foundations.
3. Build for Nigerian realities first: patchy connectivity, variable GPS accuracy, cash and electronic payment realities, landmarks, local phone formats, city-by-city operations and accessible language.
4. A visible control must work. If a capability is unavailable, disable it with a clear reason or remove the action; never leave a dead button.
5. Never fabricate a driver, ETA, map movement, rating, trip, earning, payment, verification or support response.
6. Driver-set fares remain TIMOVO's pricing model. Passengers compare and choose a real driver offer; no passenger bidding/counter-offer marketplace.
7. Feature availability is determined by approved operating area, service type, account permissions and backend readiness—not by a marketing page.
8. Preserve existing user and business records. Schema changes are additive, reversible and backed up.

## B. Information architecture and screen contract

Every screen must define:
- Purpose and primary user task.
- Allowed roles and permissions.
- Entry points, back/close behaviour and destination after completion.
- Required data and source of truth.
- Primary and secondary actions.
- Loading, empty, error, offline, denied, pending, success and retry states.
- Validation, accessibility labels and analytics events.
- Mobile layout, tablet layout and desktop layout.
- Support/safety escalation where relevant.

### Public and acquisition
- Home/landing; services; how TIMOVO works; coverage and live service status; driver recruitment; driver requirements; safety centre; help/contact; legal, privacy and accessibility.
- Separate passenger and driver acquisition paths, but both create or attach to one TIMOVO identity.
- Never show a city as live merely because it exists in a city directory.

### Passenger workspace
- Home/map; service selector; pickup and destination search; saved places; schedule; available driver offers; offer details; request confirmation; matching; driver assigned; pickup verification; live trip; trip completed; receipt; rating; trip history; cancellations; refunds/disputes; notifications; messages; safety centre; support cases; profile; preferences; privacy; sign out.
- Booking progress is explicit: draft → validated → requested → matching → accepted → driver arriving → arrived → in progress → completed. Cancellation, expiry, rejection and failure are separate terminal outcomes.
- Show driver identity and vehicle details only from verified, current records. Display make/model, colour, plate and photo before pickup when present and approved.

### Driver workspace
- Recruitment; requirements; application wizard; document upload; application status; missing-information request; review decision and reason; resubmission/appeal; activation; service-area eligibility; availability; request inbox; request details; accept/decline; navigation handoff; arrived/pickup PIN; active trip; completion; cancellation/no-show; trip history; earnings ledger; fees/adjustments; payout status; ratings; quality; safety; support; profile; vehicles; documents; preferences; sign out.
- Driver status is explicit: draft → submitted → under review → needs information / approved / rejected → active / suspended / expired. Only approved and eligible drivers may receive live requests.
- Online/offline status must be confirmed by the server. A stale connection must not leave a driver falsely online.

### Operations workspace
- Control tower; live trip board; dispatch exceptions; driver applications; passenger accounts; service-area configuration and approval evidence; safety incidents; support queue; refunds; payment reconciliation; service catalogue; pricing/fee configuration; communications; reports; role/access management; admin MFA; audit log; operational readiness.
- Separate read, review, approve, refund, suspend, configure and export permissions. High-risk actions require confirmation, reason and audit event.

## C. Canonical domain model

Use existing production tables and relationships as the source of truth; map these concepts to current schema before proposing migrations. Do not create duplicate tables just to match these names.

- Identity: auth user, profile, contact verification, role grants, active role, account status.
- Driver: application, verification case, document metadata/private storage, vehicle, service eligibility, availability, quality record.
- Passenger: profile, saved place, preferences, trusted contacts.
- Operations: city, service area, operating approval, operating hours, service feature flags.
- Marketplace: booking/request, driver offer, assignment, trip, trip event, cancellation, fare snapshot, fee snapshot.
- Money: payment intent, provider transaction, refund request, refund event, driver ledger entry, payout batch, reconciliation record.
- Trust: identity check, vehicle check, pickup challenge, safety incident, report, rating, appeal, moderation action.
- Communication: conversation, message, notification, delivery status, support case, support event, attachment metadata.
- Governance: admin role, permission, audit event, feature flag, policy version.

All money records use integer minor units and an explicit currency code. All timestamps are UTC in storage and rendered in the user's local time zone. Store fare and policy snapshots on the trip so later configuration changes cannot rewrite history. Use stable IDs and idempotency keys for retries.

## D. State machines and invariants

### Booking and trip
- Every state transition is server-authoritative and recorded with actor, timestamp and reason.
- A driver can accept only an eligible, unassigned request; concurrent accepts must resolve atomically.
- A trip cannot be marked complete by a client-only UI action.
- Pickup PIN verification is required when that control is enabled for the service.
- Cancellation fee rules are disclosed before booking and applied from the saved policy snapshot.
- Expired or cancelled requests cannot silently re-enter matching.

### Fare and driver offer
- Persist each offer's amount, currency, included items, expiry and driver identity.
- Passenger confirmation locks the accepted fare snapshot.
- No hidden platform fee, surprise surcharge or retroactive fare edit.
- Waiting, tolls, route changes and cancellation adjustments follow disclosed policy and generate ledger events.

### Application and verification
- Private documents are accessible only to the applicant and specifically authorised reviewers.
- Every decision records reviewer, reason, timestamp and policy version.
- Rejection must show an actionable reason and appeal/resubmission route where policy allows.
- Expired documents trigger a clear restricted state; never silently mark a driver verified.

### Payments and payouts
- Payment intent, provider confirmation, refund and payout are independent states.
- Verify webhook signatures; process events idempotently; reconcile provider records with internal ledger.
- Never infer payment success from a browser redirect.
- Refund approval and execution are separately audited. A processed refund is not re-submitted as a new charge or refund.
- Keep test and live credentials/data fully separated.

### Support and safety
- Each case has an ID, owner/queue, status, priority, event history and escalation path.
- Incident records have restricted access and immutable audit history.
- Do not promise response times or 24/7 coverage unless operations can meet them.

## E. Security, privacy and resilience

- Enforce least privilege in UI and database RLS; hiding a button is not authorisation.
- Keep service-role keys and payment secrets server-side only.
- Private verification documents live in private storage with short-lived signed access.
- Validate file type, size and content; restrict attachment access; avoid public document URLs.
- Protect auth flows against duplicate listeners, stale sessions, redirect loops and accidental cross-account state.
- Sign-out awaits Supabase sign-out, clears app memory and returns to public state; do not wipe unrelated local storage or other devices.
- Rate-limit login, OTP, booking, messaging, reports and sensitive admin operations.
- Protect against duplicate booking submissions, replayed webhooks and race conditions.
- Minimise personal data collection; document retention, export and deletion processes; do not expose full phone numbers or identity documents unnecessarily.
- Provide graceful offline/read-only behaviour. Queue only safe, idempotent actions; never queue an irreversible payment or trip transition without server confirmation.
- Log operational events without secrets, full payment credentials or unnecessary sensitive content.

## F. Nigeria-first operational readiness

- City coverage is a controlled operating capability, not a static marketing list.
- Each service area needs named operational owner, driver supply, emergency/support routing, service hours, permitted vehicle/service types, compliance evidence and approval status.
- Booking is enabled only when all mandatory area checks pass.
- Driver recruitment may remain open in an inactive city, but the UI must say that trips are not yet available there.
- Support contact details, emergency instructions and escalation routes must be real and maintained.
- Location entry supports map pins, typed addresses, landmarks and editable pickup notes. Handle poor GPS and denied location permission.
- Phone and currency formatting are locale-aware. Start with Nigerian Naira and Nigerian phone formats, while keeping the data model multi-currency and multi-country ready.
- Do not claim insurance, licensing, vetting or regulatory approval without evidence.

## G. Design system and interaction quality

- Retain TIMOVO's dark teal/obsidian, champagne-gold and warm-ivory identity; use gold for emphasis, not every control.
- Establish reusable tokens and components for navigation, buttons, fields, cards, status, maps, sheets, dialogs, toasts, tables and empty states.
- Passenger and driver mobile workspaces use five clear bottom destinations. Admin uses a responsive sidebar on wide screens and compact navigation on mobile.
- One primary action per screen; secondary actions are visually quieter. No duplicate nav bars or stacked overlays.
- Touch targets at least 44×44 CSS px; clear focus, contrast, text scaling and reduced-motion support.
- Forms are short, grouped and resumable where appropriate; explain why sensitive documents are requested.
- Every tap target must have a real handler and visible feedback. Prevent double-taps while a request is processing.
- Maps must distinguish real driver locations, pickup/drop-off and route; stale location is labelled, not animated as live.
- Design empty states with a useful next action; errors explain recovery, not just “something went wrong.”

## H. Communications, notifications and support channels

- In-app chat is trip-linked and records sent/delivered/read states only when confirmed by the service.
- Voice/video calling is shown only when a real provider integration, permission flow, privacy controls and fallback exist.
- Push notifications, email and SMS have preference and delivery states; critical safety messages cannot be silently disabled where legally/operationally required.
- Mask phone numbers where possible; never reveal a user's number to another party by default.
- Support channels show actual availability. Each conversation/case has ownership and a path to human escalation.

## I. Analytics and operational dashboard

Track funnel and service health without exposing personal data:
- Acquisition: landing visits, signup completion, driver application starts/submissions.
- Supply: approved/active drivers by area and service type; online time; request response rate.
- Demand: requests by area/time/service; no-driver rate; match time.
- Reliability: booking failures, cancellations by actor/reason, completion rate, app crashes, auth/session failures.
- Trust: verification turnaround, safety reports, repeat issues, appeal outcomes.
- Support: first response, resolution time, backlog and reopen rate.
- Money: payment success/failure, refunds, payout ageing and reconciliation variance.
- Clearly label live vs delayed vs estimated data. No vanity metric should be presented as a live operational fact.

## J. Test strategy and release gates

### Automated
- Unit tests for fare calculations, state transitions, role/permission decisions and formatting.
- Integration tests for auth/session, RLS, booking concurrency, driver review, chat, notifications, refunds and webhook idempotency.
- End-to-end passenger and driver journeys using test accounts and isolated test data.
- Accessibility and responsive checks; JavaScript/type checks; dependency and secret scanning.
- Regression tests for existing accounts, profile persistence, booking history, messages, verification and payment records.

### Manual device checks
- iPhone Safari at narrow and large text sizes.
- Android Chrome and Android WebView/Capacitor.
- Poor network, offline, location denied, expired session, interrupted upload and app resume.
- Verify every primary and secondary button; especially sign in, sign out, driver registration, profile save, booking, accept request and support.

### Release stages
1. Local/static checks and isolated tests.
2. Preview deployment and test account walkthrough.
3. Security, privacy, operations and payment review.
4. Small controlled pilot only in a fully approved service area with real driver supply and staffed support.
5. Public expansion city by city with monitoring and rollback.
6. iOS App Store release after signing, Apple membership and device validation are available.

A successful build is not proof of a working ride service. A website being public is not proof of app-store publication. A driver application form is not proof of active dispatch. Do not announce launch readiness until the relevant gate has passed.

## K. Build order

1. Repair and verify account/session/logout and profile persistence.
2. Establish shared responsive design system and navigation.
3. Complete passenger screens and booking states against existing backend.
4. Complete driver application, review, activation and request/trip states.
5. Complete safety, messaging and support flows end to end.
6. Complete operations console and service-area approval controls.
7. Complete money ledger, payment and refund flows in test mode; live only after provider and operations approval.
8. Add delivery/intercity modules behind regional feature flags.
9. Finish analytics, accessibility, resilience, device testing and staged release.

No stage may break existing accounts or bypass operational safeguards.