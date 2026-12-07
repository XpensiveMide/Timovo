# TIMOVO Consolidated Pre-Launch Security and Release Readiness Assessment

**Assessment date:** 7 December 2026  
**Project:** TIMOVO  
**Production URL:** https://timovo.pages.dev  
**Production code branch:** `main`  
**Development branch:** `feature/timovo-live-trip-map`  
**Assessment type:** Consolidated review of existing audits and current project state.  
**Decision:** **NO-GO for public launch and live payments at this time.**

## 1. Executive decision

TIMOVO has a meaningful foundation: customer and driver accounts, driver-set fare offers, protected offer acceptance, trip status controls, chat, safety reports, notifications, a private driver-document bucket, and an initial live-location feature.

However, the system has unresolved safety, payment, operational, backup, and testing requirements. The current web app must not be represented as a fully operational nationwide ride-hailing service or as a native iOS/Android app. The current production branch and website must remain unchanged until the release gates below are completed and the owner explicitly approves a controlled release.

This assessment is not a certification, legal opinion, penetration test, or proof of production readiness.

## 2. Highest-priority release blockers

### P0 — Resolve before any public launch or live payment

1. **Payment concurrency and idempotency:** the active checkout function has a race where two simultaneous requests with different idempotency keys may create two pending attempts for one booking. Add a database-enforced one-active-attempt-per-booking rule or a transaction/locking RPC; make retries safely return the original attempt.
2. **Payment state and reconciliation:** the webhook marks the payment attempt succeeded but the inspected schema has no canonical booking payment-state field. Define the authoritative paid state and reconcile successful provider charges, delayed/duplicate webhooks, database failures, and cancellations.
3. **Refund and cancellation lifecycle:** cancellation RPCs do not inspect payment attempts or issue/verify refunds. Define and implement server-side refund eligibility, idempotent provider refund requests, webhook verification, refund state, and customer support handling before taking real money.
4. **Database and Storage recovery:** no database export has been created and restore-tested through the documented workflow. Private Storage objects have not been separately backed up and restore-tested. The GitHub backup branch protects code only.
5. **Vehicle approval:** driver approval is distinct from vehicle approval, but the current availability logic treats the existence of a vehicle row as sufficient. Add a pending/approved/rejected vehicle lifecycle, document checks and admin-only approval; require an approved vehicle before online status or fare offers.
6. **Private document upload restrictions:** the private `driver-documents` bucket has no server-side size or MIME allowlist. Enforce limits at Storage level and verify cross-account isolation, upload failure cleanup, and admin review access.
7. **Real-device and end-to-end testing:** customer and driver flows have not been fully tested on real iPhone Safari and Android Chrome devices. Run the complete test plan, including GPS denial, network interruption, realtime reconnect, cancellations, and payment test-mode flows.
8. **Safety response operations:** define who responds to safety reports, coverage hours, response targets, escalation, evidence access, emergency guidance, and incident record retention. A notification is not an emergency response service.

### P1 — Resolve before expanding service or driver onboarding

1. Add safe duplicate-submit and uncertain-network recovery to booking, vehicle registration and other critical forms.
2. Add visible online/offline/stale-connection states and refresh authoritative trip data after reconnect or browser resume.
3. Add database-backed throttling/abuse controls for booking creation, messages, offers and safety reports. Do not rely on disabled frontend buttons.
4. Add chat message length constraints and a safe moderation/reporting process.
5. Define driver availability restoration after completion/cancellation without overriding an explicit offline choice or allowing multiple active trips.
6. Confirm the deployed Paystack webhook signature mode and test the current signature format against a signed test event. The deployed secret configuration was not inspected.
7. Confirm payment payer/email and booking metadata cross-checks where the provider response reliably supplies them.
8. Pin the Supabase JS CDN dependency to a reviewed exact version.
9. Add the missing `trip_payment_attempts(payer_id)` index in a reviewed migration after backup and restore verification.
10. Add retention and account-closure processes for messages, reports, driver documents, profiles and trip records.
11. Review admin access, MFA availability, audit logging and incident response. The latest review found no enrolled MFA factors for the configured accounts; no admin access was changed.
12. Review Supabase Auth leaked-password protection warning. It remains disabled; do not purchase an upgrade just to clear a warning while the owner has no budget.

### P2 — Required before broader scale

1. Run controlled load tests with realistic passenger, driver, booking, offer, chat and realtime subscriber volumes.
2. Measure p50/p95/p99 API and database latency, realtime delivery delay, reconnect time, and Edge Function error rates.
3. Complete accessibility work: associated labels, focus visibility, keyboard navigation, VoiceOver/TalkBack, text scaling, contrast and touch targets.
4. Improve safe user-facing error messages and admin-only diagnostic logging.
5. Review service-specific dispatch and fulfilment for Ride, Express, Logistics, Executive and Business. A selectable service is not proof of operational support.
6. Activate additional cities only after local approved drivers, approved vehicles, support coverage and incident procedures are ready.

## 3. Confirmed safeguards worth preserving

- **Driver sets the fare:** current production booking validation forcibly nulls the legacy passenger-offer field; the driver submits the quote and the passenger accepts it. Preserve this rule in all future changes.
- **Offer acceptance:** the acceptance RPC locks and rechecks the booking, driver and offer; only one competing offer can win.
- **Trip status:** driver status changes and passenger/driver cancellation use server-side authorization and state validation.
- **Chat and location privacy:** inspected policies restrict trip messages to participants and location reads to the assigned passenger/driver context.
- **Driver documents:** the driver-document bucket is private, and object access is scoped to the driver's own folder or admin review.
- **Payment amount source:** checkout loads the agreed fare from the server-side booking record rather than accepting an amount from the browser.
- **Webhook verification:** the webhook source validates a signature and independently verifies the provider transaction before recording success.
- **Auth role protection:** ordinary profile updates do not grant users admin or driver approval privileges.

Do not weaken or remove these controls to make the UI appear to work. Any changes must preserve authorization at the database/function layer.

## 4. Product scope and honest feature status

- **Web app:** current product is a browser-based web app. Native iOS and Android apps have not been delivered.
- **Driver-set fare:** present and server-enforced.
- **Trip chat:** present for trip participants.
- **Live location:** a basic browser geolocation/live-trip feature exists on the development branch. Browser background/locked-screen tracking is not guaranteed; stale GPS and permission-denied states require device testing.
- **Voice notes:** not implemented.
- **Voice calls:** not implemented.
- **Video calls:** not implemented.
- **Nationwide coverage:** not established. Only explicitly activated and operationally supported cities should be advertised.
- **Payments:** keep Paystack in test mode; live payment launch is not approved.
- **Delivery/logistics:** service selection exists, but each service needs its own tested dispatch, vehicle matching, tracking, cancellation and proof-of-delivery workflow before being advertised as fully operational.

## 5. Reconciliation note on earlier audit documents

Some early review notes were superseded by later, more specific inspection. The latest abuse-prevention/privacy review confirmed that the current production booking trigger forces the passenger-offer field to NULL and that the driver-offer table has a unique booking/driver pair constraint. Those later findings take precedence over earlier draft observations suggesting these protections were absent. No historical booking data should be rewritten merely to clean up a legacy unused field.

## 6. Current project state verified during this assessment

- Supabase project status: `ACTIVE_HEALTHY`.
- Database engine: PostgreSQL 17.
- Supabase branch listing returned no database branches; no paid database branch was created.
- Production `main/index.html` SHA remains `e160c0f9df3e8fdf79c5b615e2fd3b11eb83a13a` (90,419 bytes).
- Feature branch `index.html` SHA is `5100a15a82a116718fe59cd7547dd769c3261d12` (92,431 bytes).
- The feature branch includes the trip-map work, the reviewed authentication hardening patch, and audit documents. It has not been merged or deployed.
- The GitHub code backup branch does not back up database contents, Storage objects, Edge Function secrets or external payment configuration.
- Supabase security linter currently reports leaked-password protection disabled, 17 authenticated-executable SECURITY DEFINER functions (each requires intentional authorization review; do not blanket-revoke), four multiple-permissive-policy warnings, one unindexed foreign key, and unused-index notices. Unused indexes must not be dropped without workload evidence.
- No database migration, Storage configuration, production policy, Edge Function deployment, live payment, or production code change was made as part of this assessment.

## 7. Controlled release sequence

1. Create encrypted offsite database exports and separately back up Storage objects.
2. Restore both into a non-production environment and verify recovery.
3. Fix P0 payment, vehicle, document-upload and safety-operational blockers in isolated reviewed changes.
4. Fix critical duplicate-submit and network-recovery issues.
5. Add automated authorization, abuse, lifecycle, payment and regression tests.
6. Run test-mode payment/webhook tests and real-device passenger/driver tests.
7. Run measured load and failure-recovery tests.
8. Review privacy notice, terms, cancellation/refund policy, support coverage and applicable Nigerian regulatory obligations with qualified local professionals.
9. Conduct a final security review against the actual release candidate.
10. Obtain explicit owner approval for a small controlled pilot; keep live payments disabled until their separate gate is passed.
11. Expand city-by-city only after operational evidence supports it.

## 8. Launch decision and change record

**Current decision: NO-GO.** This protects the existing product and its users; it is not a recommendation to abandon TIMOVO.

This document consolidates prior source, database, configuration and workflow reviews. It does not itself fix any issue. No production code, database, user record, Storage object, payment setting, or deployment was changed. No money was spent.

The next engineering step should be a focused remediation plan for the P0 blockers, beginning with a recoverable database/Storage backup and a payment-state/concurrency design. Do not start public launch or switch to live payment credentials before the release gates are met.
