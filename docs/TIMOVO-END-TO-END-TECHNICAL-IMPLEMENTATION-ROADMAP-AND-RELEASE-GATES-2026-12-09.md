# TIMOVO End-to-End Technical Implementation Roadmap and Release Gates

**Date:** 2026-12-09  
**Status:** Planning document only — no application, database, account, payment, storage, infrastructure or deployment changes  
**Repository:** `XpensiveMide/Timovo`  
**Working branch:** `feature/timovo-live-trip-map`  
**Production branch:** `main`  
**Budget:** ₦0-first; no paid-only dependency  
**Product principle:** Upgrade, not destroy

## 1. Executive direction

TIMOVO is one mobility and logistics platform intended to grow across Nigeria and later internationally. It is not a collection of disconnected apps and must use one account system, one coherent design language and role-aware experiences for passengers, drivers, businesses and operations staff.

The delivery strategy is to strengthen the existing application in controlled increments. Preserve working authentication, profiles, bookings, driver offers, vehicle records, messages, notifications, verification, safety reports and administrative controls. Do not rewrite the platform simply to obtain a new visual appearance.

This roadmap is a plan, not a statement that the listed capabilities are already implemented or tested. The live service must never claim nationwide availability until each city and service has real supply and operational readiness.

## 2. Project baseline and known blockers

Repository: `XpensiveMide/Timovo`  
Development branch: `feature/timovo-live-trip-map`  
Production branch: `main`  
Live site: `https://timovo.pages.dev`  
Supabase project: `xgtqeoeuxlvqwyqyolki`

Known facts from prior read-only reviews:
- The app currently uses a large single-page `index.html` with embedded CSS/JavaScript and Supabase JS.
- Existing passenger, driver and admin flows exist and must be preserved.
- The reviewed booking flow does not bind a specific vehicle to an offer and accepted booking. The passenger details function selects the driver's latest vehicle rather than a booking-bound vehicle.
- Payment checkout and Paystack webhook verification exist, but cancellation after successful payment lacks a complete refund execution/status workflow. Checkout idempotency and payment-summary gaps also need resolution.
- A role-based authorization test matrix and security reviews exist, but behavioral authorization tests have not been executed in a verified isolated environment.
- Safety reports and emergency dialler guidance exist, but a staffed, monitored case desk and 24/7 response capability have not been proven.
- Full database backup, authentication export, Storage file archive and isolated restore are incomplete.
- The current feature branch is the development target; do not commit directly to `main`.

These are blockers to safe public launch, not reasons to discard existing work.

## 3. Delivery principles

1. **Preserve first:** inventory current behaviour and data contracts before editing.
2. **Recover before risky changes:** complete backups and a successful isolated restore before schema or security changes.
3. **One small vertical slice at a time:** build a complete tested flow rather than many disconnected screens.
4. **Server-authoritative:** pricing, availability, assignment, payment, role permissions and trip transitions must be validated by trusted backend logic.
5. **Additive migration:** prefer nullable/additive fields, compatibility views and staged migrations over destructive rewrites.
6. **No fake functionality:** no demo drivers, false live map, fabricated price/ETA, fake wallet, fake refund or nonfunctional buttons in production.
7. **₦0 path:** use existing free-tier resources within quotas; if a safe feature requires paid services, keep it manual or disabled until funding is approved.
8. **Mobile-first:** development and acceptance must account for iPhone Safari, low-end Android and weak Nigerian mobile networks.
9. **Feature branch first:** validate on the development branch and an isolated test environment; production changes require separate explicit approval.
10. **Launch last:** public availability follows evidence-based gates, not the completion of a design document.

## 4. Target architecture

### Client experiences
- Passenger mobile-first web app.
- Driver mobile-first work area.
- Business and logistics workspace.
- Role-scoped operations/admin console.

These can initially share the existing web application and authentication, with a common component system and route/role guards. Separate native apps are not a prerequisite for the first controlled pilot.

### Backend responsibilities
- Supabase Auth: identity and sessions.
- PostgreSQL: authoritative accounts, bookings, offers, vehicle assignment, trip state, payments metadata, cases and audit events.
- Row Level Security: participant and role-scoped access.
- Database functions/RPCs: atomic state transitions and ownership validation.
- Edge Functions: server-side provider integration and trusted operations.
- Supabase Storage: private documents and approved vehicle evidence with narrowly scoped policies.
- Paystack: payment collection only after full payment/refund lifecycle is proven.
- Notifications and location updates: use current supported mechanisms and show freshness; do not promise delivery or real-time behaviour without tests.

The browser must never receive service-role secrets or make privileged state changes by directly writing protected tables.

## 5. Phase 0 — Recovery, source of truth and safety gate

**Goal:** establish a recoverable baseline before changing production-sensitive components.

Tasks:
1. Inventory all current GitHub branches, deployment settings, Supabase migrations, tables, triggers, functions, RLS policies, Storage buckets and Edge Functions.
2. Recover original migration SQL where possible and reconcile it with the live migration history.
3. Produce a full logical database backup using an approved zero-cost process.
4. Export authentication user metadata safely, without exposing password hashes or secrets.
5. Archive Storage file bytes and metadata; database dumps alone do not include file contents.
6. Save configuration and deployment settings without exporting secret values into public files.
7. Verify checksums and archive completeness.
8. Restore the database and Storage into an isolated environment; verify Auth behaviour and critical records.
9. Write a rollback and recovery procedure and record who can execute it.

**Exit gate:** database backup, Auth export, Storage archive and isolated restore are all verified. A folder structure or migration list alone does not satisfy this gate.

**Current status:** blocked. Dropbox backup folders exist but are empty; no complete database dump, Auth export, Storage archive or restore test has been verified. No paid plan or infrastructure purchase is authorised by this roadmap.

## 6. Phase 1 — Baseline quality and authorization proof

**Goal:** understand what currently works and prove access boundaries before changing behaviour.

Tasks:
- Create an isolated test project/environment with synthetic passenger, driver, business and admin accounts.
- Capture current happy-path and failure-path behaviour for sign-in, profile, booking, driver offer, offer acceptance, trip status, messages, location, cancellation, reports and verification.
- Execute the existing role-based authorization matrix.
- Test every SECURITY DEFINER function and admin RPC for authentication, ownership, role, input validation and cross-account access.
- Test Storage policies with owner, unrelated user, reviewer, admin and anonymous contexts.
- Test that staff roles cannot exceed their assigned city or module scope.
- Add automated regression tests where the current stack supports them without paid dependencies.
- Record known defects separately from confirmed working flows.

**Exit gate:** synthetic role tests pass, failures are documented, and no test requires real customer data or production bookings.

## 7. Phase 2 — Front-end foundation and Atlantic Teal design

**Goal:** create a consistent mobile-first experience without breaking existing backend behaviour.

Tasks:
- Apply the approved Atlantic Teal visual direction: Deep Atlantic, Teal, Bright Tide, Mist and restrained Citrus accent.
- Replace emoji placeholders with a consistent lightweight icon system.
- Create shared spacing, typography, buttons, inputs, cards, status labels, error states and navigation.
- Separate passenger, driver, business and admin navigation by role.
- Improve the current long single-page structure in small sections; do not rewrite all of `index.html` at once.
- Ensure 360–390 px phone layouts, accessible contrast, 44 px minimum touch targets, keyboard/screen-reader support and low-data loading.
- Provide loading, empty, offline, stale, permission-denied and retry states.
- Keep decorative background photography out of the core interface.

**Exit gate:** visual regression and mobile usability checks pass; existing authentication and booking flows behave as before.

## 8. Phase 3 — Booking and exact vehicle integrity

**Goal:** ensure the passenger knows exactly which approved vehicle is assigned before boarding.

Tasks:
1. Review current schema and migration history in the restored isolated environment.
2. Design additive vehicle fields: colour, private photo reference, review status, active status and review metadata.
3. Add a vehicle selection to driver offers, with server-side checks for ownership, approval, active status, vehicle type, service area and capacity.
4. Bind the accepted offer's exact vehicle to the booking atomically with driver assignment.
5. Update passenger assigned-driver details to return the booking-bound vehicle, never merely the driver's newest vehicle.
6. Add passenger vehicle confirmation before trip start.
7. Require fresh passenger confirmation and audit trail for any vehicle substitution.
8. Prevent trip start when the assigned vehicle is unapproved, inactive, mismatched or not confirmed.
9. Keep legacy bookings readable and safely handle records with no vehicle binding.
10. Test multiple vehicles per driver, concurrent offer acceptance, vehicle expiry, substitutions, cancelled offers and unauthorized changes.

**Exit gate:** exact-vehicle tests pass in isolation, including multi-vehicle and race-condition cases. No production migration until backup/restore and rollback are verified.

## 9. Phase 4 — Payment, cancellation, refund and ledger integrity

**Goal:** ensure every financial state is accurate and reconcilable.

Tasks:
- Define a canonical payment state model separate from booking state.
- Use stable idempotency keys for checkout and protect concurrent attempts.
- Prevent a new checkout from masking an earlier successful payment.
- Enforce unique provider references where the data model permits.
- Make cancellation payment-aware; a paid booking cannot silently cancel without a recorded financial outcome.
- Implement refund request, approval, provider submission, provider confirmation, failure and reconciliation states.
- Separate passenger refund amount, provider fee, platform fee and driver payable amount.
- Build an auditable ledger before displaying wallet balances or payout promises.
- Reconcile Paystack events with internal payment attempts and booking references.
- Ensure support staff cannot mark payments successful or issue unapproved refunds.
- Test duplicate webhooks, delayed webhooks, incorrect amounts, currency mismatch, provider timeouts, partial refunds, concurrent checkout and cancellation races.

**Exit gate:** all financial state transitions and reconciliation tests pass. Online payments and public payout claims remain disabled until the complete flow is verified. A successful checkout/webhook alone is not a complete payment product.

## 10. Phase 5 — Trust, safety and support operations

**Goal:** make safety and support operationally credible before inviting the public.

Tasks:
- Implement a case queue with case ID, severity, owner, acknowledgement, evidence, actions, resolution and appeal.
- Assign actual staff owners and published coverage hours.
- Define emergency escalation and clear boundaries of TIMOVO's own response capability.
- Add audit logging for sensitive case access and account restrictions.
- Make temporary restrictions proportionate, reasoned, reviewable and appealable.
- Keep passenger and driver conduct standards mutual and enforceable.
- Create support inbox with customer-visible statuses and separate internal notes.
- Test abuse reports, urgent cases, mistaken reports, appeals, restricted accounts and after-hours guidance.
- Do not advertise 24/7 safety response until staffing and end-to-end monitoring prove it.

**Exit gate:** named owners, staffed hours, escalation contacts, trained reviewers and tested case workflow are in place.

## 11. Phase 6 — AI booking and smart dispatch

**Goal:** make natural-language booking useful, accurate and safe across supported services.

Services in scope:
- Ride.
- Bike/Express.
- Parcel.
- Logistics.
- Executive.
- Business.

Tasks:
- Provide text-first natural-language intake and voice input only where reliably supported.
- Ask one missing detail at a time.
- Resolve pickup/destination and service area using real supported location data.
- Query actual service availability, approved tariff/quote rules and real driver offers.
- For rides, preserve the driver-proposes-fare and passenger-accepts model.
- For fixed-price services, use only approved server-side tariff or operator quote.
- Present a structured summary and require explicit passenger confirmation before creating a booking.
- Use idempotent booking creation and show the real server result.
- Provide manual booking fallback if AI is unavailable.
- Escalate complex cargo, business or accessibility needs to a human when required.
- Protect location, contact and conversation data; do not send unnecessary personal information to an AI provider.
- Use a free/local/manual fallback if no reliable AI service fits the ₦0 constraint; do not introduce paid API dependency without separate approval.

**Exit gate:** synthetic tests prove no fabricated price, driver, availability, ETA or booking; ambiguous requests cannot create bookings.

## 12. Phase 7 — Driver operations and earnings transparency

**Goal:** support reliable drivers with fair rules and accurate financial information.

Tasks:
- Improve driver onboarding checklist and document resubmission.
- Add individual vehicle review and status.
- Improve service-area and availability explanations.
- Preserve driver-set fare offers.
- Show clear request expiry and actual offer state.
- Improve trip lifecycle and pickup/drop-off instructions.
- Add driver safety, complaint and support entry points.
- Display earnings only from authoritative completed trip/payment/ledger records.
- Define transparent cancellation, fee and appeal policies.
- Avoid penalising drivers solely for declining requests or going offline.
- Ensure vehicle and driver eligibility is rechecked at offer and assignment time.

**Exit gate:** driver and passenger trip lifecycle tests pass; no fake earnings, payout or availability claims.

## 13. Phase 8 — Business, parcel and logistics operations

**Goal:** extend the platform beyond passenger rides without weakening operational controls.

Tasks:
- Business workspaces, staff roles and request history.
- Parcel pickup and delivery chain-of-custody.
- Proof-of-delivery capture and access controls.
- Cargo dimensions, weight, handling and capacity details.
- Multi-stop and recurring requests where operationally supported.
- Heavy equipment, oversized cargo and truck matching with manual review.
- Quotes, acceptance, schedule and exception management.
- Claims and disputes only when a real review and settlement process exists.
- Clear prohibited/restricted item rules.
- Business reporting and statements based on authoritative records.

**Exit gate:** synthetic end-to-end parcel and logistics tests pass, with capacity, evidence, privacy and exception handling proven.

## 14. Phase 9 — Admin Control Centre and city readiness

**Goal:** give authorised staff a secure view and control over actual operations.

Tasks:
- Role-scoped dashboards and queues.
- Least-privilege staff management and periodic access review.
- City/service activation workflow with recorded readiness approval.
- Booking and trip exception oversight.
- Driver/vehicle verification queues.
- Safety and complaint case desk.
- Payment reconciliation and refund oversight.
- Business/logistics exceptions.
- Audit log and sensitive-record access trail.
- City-level supply and support metrics.
- Stale data and degraded-service indicators.

**Exit gate:** staff role tests, audit tests, city pause/reopen tests and operations handover pass.

## 15. Phase 10 — Controlled city pilot

**Goal:** prove one small, supportable service area before expanding.

Pilot selection should be based on actual driver supply, vehicle eligibility, customer demand, local support capacity and safe operating coverage—not merely population or marketing ambition.

Pilot steps:
1. Choose one city and limited service categories.
2. Confirm active service-area configuration.
3. Recruit and verify sufficient drivers and vehicles.
4. Train named city operations and support staff.
5. Run staff-only and invited synthetic test bookings.
6. Run controlled real-world tests only after payment/safety/legal gates are approved.
7. Monitor cancellations, offer acceptance, pickup delays, incidents, payment discrepancies and support backlog.
8. Pause new bookings if safety, supply, payment or support controls degrade.
9. Review evidence and approve or reject expansion.

**Exit gate:** agreed service-level thresholds are met for a sustained review period, with no unresolved critical safety or financial defects.

## 16. Phase 11 — Nigerian expansion and international readiness

Expansion is city-by-city and service-by-service:
- State/city registry and verified boundaries.
- Local driver and vehicle supply.
- Local operating and safety owners.
- Currency and payment provider support.
- Tax, licensing, insurance and consumer-protection review.
- Local language and accessibility.
- Data privacy and cross-border transfer obligations.
- Country-specific support and incident escalation.
- Service-specific capacity and restricted-goods controls.

Do not switch on all Nigerian states or foreign countries through a bulk flag. Each location needs a readiness record and rollback plan.

## 17. Release gates — no shortcuts

A public release requires all applicable gates:

| Gate | Evidence required |
|---|---|
| Recovery | Verified DB + Auth + Storage backup and isolated restore |
| Security | Synthetic role/RLS/RPC/Storage tests pass |
| Data integrity | Additive migrations, constraints and rollback tested |
| Booking | Passenger, driver, offer and trip state tests pass |
| Vehicle identity | Exact vehicle binding and passenger confirmation pass |
| Payments | Checkout, webhook, cancellation, refund and reconciliation pass |
| Safety | Named staff, hours, escalation and tested case handling |
| Operations | Admin access controls, audit and handover pass |
| City readiness | Eligible supply, service boundaries and local support proven |
| Mobile quality | iPhone Safari, Android, low-data and accessibility tests pass |
| Recovery | Rollback and incident response rehearsal complete |
| Approval | Explicit owner approval for production deployment and launch |

Any unresolved critical security, safety, vehicle identity or payment integrity issue blocks launch.

## 18. Work management and change control

Each implementation task must have:
- A short scope and owner.
- Affected files/tables/functions listed.
- Backup and rollback reference.
- Acceptance tests.
- Evidence of test results.
- Security/privacy impact.
- Cost impact (must remain ₦0 unless separately approved).
- Explicit statement of whether production is affected.

Development workflow:
1. Inspect current branch and working tree.
2. Create or use a dedicated feature branch.
3. Make the smallest coherent change.
4. Review exact diff and related contracts.
5. Run static and isolated tests.
6. Commit to feature branch.
7. Verify committed content by reading it back.
8. Do not merge/deploy without explicit approval.

Never commit secrets, personal documents, database dumps, Auth exports or Storage archives to the public repository.

## 19. Current next actions

The correct next action is not to launch or rewrite the app. It is to complete the recovery gate using the existing zero-cost runbook and available iPhone-friendly workflow, then prove the role-based authorization matrix in an isolated environment.

Because full database/Auth/Storage recovery is still incomplete and no verified isolated staging environment exists, implementation of high-risk schema, payment, security and safety changes remains blocked.

## 20. Final product standard

TIMOVO should be judged by whether:
- Passengers know the real fare, assigned driver and exact vehicle.
- Drivers receive fair, transparent requests and earnings records.
- Businesses can trust delivery custody and exception handling.
- Staff can resolve issues without excessive access to private data.
- Payments and refunds are accurate.
- Safety promises match actual staffing and response capacity.
- Every city is activated only when it is genuinely ready.
- The product remains usable on affordable phones and weak networks.

**The ambition is national and global. The rollout must remain local, measurable and safe.**
