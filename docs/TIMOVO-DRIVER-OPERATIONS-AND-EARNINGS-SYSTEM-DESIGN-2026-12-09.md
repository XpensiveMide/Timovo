# TIMOVO Driver Operations and Earnings System — Design Specification

**Date:** 2026-12-09  
**Status:** Product and technical design only; no application, database, account, payment, storage, infrastructure, or deployment changes  
**Repository:** `XpensiveMide/Timovo`  
**Branch:** `feature/timovo-live-trip-map`  
**Budget constraint:** ₦0 implementation path; no paid vendor or infrastructure dependency

## 1. Purpose and operating promise

This specification defines the driver-side operating system TIMOVO needs to run a safe, reliable, affordable transport and logistics marketplace. It covers driver onboarding, verification, vehicles, service eligibility, availability, offers, trip execution, earnings transparency, support, safety, performance and fair treatment.

TIMOVO's ambition is to expand across Nigeria and eventually internationally. That is a product and expansion goal, not a claim that every state, city, service or driver is currently live. A driver may receive work only in a service area and service category explicitly enabled by operations, with real supply and support capacity.

The operating principles are:
- Respect drivers as professional partners, not disposable supply.
- Keep fares and deductions transparent before a driver accepts work.
- Let drivers choose when to go online and which eligible work to consider.
- Do not punish a driver merely for declining an optional request or going offline.
- Never display invented earnings, driver demand, route estimates, payouts or support availability.
- Preserve existing accounts, driver records, verification, bookings, messages and working features. This is an additive upgrade, not a destructive rebuild.
- Do not open a public pilot until safety, payment, support, verification and rollback gates are proven.

## 2. Driver roles and service eligibility

One driver account may be approved for one or more service capabilities, but approval for one capability must not automatically approve every other capability.

| Capability | Work type | Additional eligibility |
|---|---|---|
| Ride | Passenger car trips | Approved driver, approved active vehicle, required documents, active city/service area |
| Bike / Express | Motorcycle passenger or express movement, where legally permitted | Correct vehicle class, applicable licence and local legal checks |
| Parcel | Small parcel collection and delivery | Suitable vehicle/capacity, sender/recipient workflow, parcel restrictions |
| Logistics | Larger goods, equipment or business movement | Vehicle capacity, dimensions/load limits, commercial documents where applicable |
| Executive | Higher-service passenger trips | Eligible vehicle class and separately stated service standards |
| Business | Scheduled or multi-person business transport | Approved capacity, scheduling reliability and business trip rules |

A driver profile should show the service categories they are approved for, the vehicle(s) eligible for each category, their approved state/city coverage, and any temporary restriction. Do not let a driver select an inactive city and then receive requests there.

For logistics, capture capacity in useful units (vehicle class, approximate load capacity, dimensions where needed, and special handling capability). Do not infer that a pickup truck can carry heavy equipment or that a vehicle is suitable for a load without the required capacity data.

## 3. Onboarding and verification lifecycle

### 3.1 Driver application steps

1. Create or sign in to the existing account.
2. Choose the driver role and requested service categories.
3. Enter legal name and contact details; verify phone and email using available existing mechanisms.
4. Select intended operating state and city/service areas.
5. Add each vehicle separately, including type, make, model, plate number, colour, and clear vehicle photos.
6. Upload the documents required for the driver and the selected vehicle/service.
7. Review consent, platform rules, privacy notice and driver conduct standards.
8. Submit for human review.
9. Receive a clear result: approved, action required, rejected with reason, expired, suspended, or under review.
10. Complete a guided first-online readiness check before receiving live work.

### 3.2 Separate driver and vehicle approval

Driver approval and vehicle approval are separate decisions. A verified driver must not be able to use an unreviewed vehicle. Each vehicle has its own status:

- Draft
- Submitted
- Under review
- Approved
- Rejected (with reason and resubmission path)
- Suspended
- Expired / documents due
- Retired / inactive

Driver-level status should distinguish:
- Draft / incomplete
- Submitted
- Under review
- Approved
- Action required
- Suspended (with scope and review date)
- Rejected
- Deactivated

A document record should include document type, owner (driver or vehicle), secure storage path, submission time, expiry date where relevant, review status, reviewer, review timestamp, reason code and audit history. Sensitive document files must stay private; never expose permanent public URLs or put identity documents in a public listing bucket.

Do not make government ID/selfie biometrics mandatory for every passenger or introduce paid KYC. Apply proportionate checks based on driver role, law, risk and operational capability. Do not imply that a document has been verified merely because it was uploaded.

### 3.3 Review and appeals

Reviewers must use a checklist and consistent rejection reasons. Drivers should be told what is missing and how to correct it. A driver may appeal a rejection or suspension through a documented channel. A person accused in an incident must not be treated as guilty solely because a report was filed. Preserve evidence and review history with least-privilege access.

## 4. Driver home and availability

The driver home screen should answer five questions immediately:
1. Am I approved and eligible to work?
2. Which service and city am I currently enabled for?
3. Am I online or offline?
4. What work is waiting for my response?
5. What is my verified earnings/payment position?

Recommended home layout:
- Top status: approved / action required / temporarily restricted.
- Large online/offline control, with clear explanation of eligibility blockers.
- Current service area and service toggles for approved categories.
- Active trip card, if one exists.
- Incoming offer card with fare, pickup, destination summary, distance/time estimates only when based on a real route source, service type, load/passenger details and response deadline.
- Today / week earnings summary separated by paid, pending and held amounts.
- Safety and support entry points.
- Vehicle currently selected for each service.

Going online must be rejected server-side if the driver is not approved, has no approved active compatible vehicle, has expired mandatory documents, or has no active service area. The UI must explain the exact reason and the action needed. Going offline must be available without penalty when no trip is in progress. During an accepted/in-progress trip, availability should be locked to prevent new offers while preserving safe trip completion and escalation.

A connectivity loss must not silently switch the driver online or accept a job. Show the last successful sync time and distinguish offline device state from server-confirmed availability.

## 5. Offers and driver-set fares

The existing product rule remains: **the driver proposes the fare; the passenger accepts or declines it.** Do not turn this into a passenger bidding model.

An offer must contain:
- Booking/service identifier and service category.
- Pickup and destination summary, with exact sensitive details revealed only when appropriate.
- Passenger or sender instructions necessary to evaluate the job.
- Requested vehicle/service type and any load/capacity requirements.
- Driver-entered proposed fare and currency.
- Any platform fee or deduction that is already defined and legally approved; otherwise show “not yet configured” rather than inventing a deduction.
- Payment method/state if known.
- A genuine expiry/response window.
- Exact vehicle selected by the driver for this offer.

Before sending an offer, the server must validate that the driver is authenticated, approved, available, operating in an active service area, not offering on their own booking, and using a compatible approved active vehicle. Fare validation must be server-side and must reject invalid or below-policy amounts. The driver must see the fare they entered before submission.

Do not penalise drivers for declining an offer, ignoring an optional offer, or going offline between trips. Prevent spam by limiting abusive repeated offers and enforcing genuine eligibility, not by forcing drivers to accept unprofitable work.

## 6. Exact vehicle selection and passenger confirmation

Every offer must identify the exact approved vehicle intended for the booking. When the passenger accepts the offer, the server must atomically bind that vehicle to the booking together with the assigned driver and agreed fare.

The passenger must see the assigned vehicle's:
- Vehicle type and make/model
- Colour
- Registration/plate number
- Approved vehicle photo, where available
- Driver identity and appropriate contact method

The passenger must acknowledge that vehicle before the trip can start. If the driver needs to substitute a vehicle, the system must stop the old confirmation, validate the replacement vehicle, show the new details and obtain fresh passenger confirmation. Record who made the change, when, why, and which vehicle was replaced. Do not permit a driver to start the trip on a different vehicle from the confirmed booking.

This is a critical known gap in the current implementation: offer and booking records do not yet carry a vehicle reference, and the assigned-driver details function selects the driver's most recently created vehicle. The design must not be treated as implemented until an additive migration, server-side enforcement, UI flow and synthetic tests prove the exact vehicle binding. Follow the separate Vehicle Identity and Assignment design document.

## 7. Trip execution and status rules

Use a server-authoritative lifecycle with explicit transitions:

`offer_sent → offer_accepted → driver_arriving → driver_arrived → passenger/parcel_confirmed → in_progress → completed`

Cancellation and safety intervention are separate terminal or exceptional paths with reason, actor, timestamp and audit record. The exact names may map to existing database statuses during migration; do not rename live statuses casually.

Required controls:
- Only the assigned driver can update driver-side trip milestones.
- Only the booking owner can perform passenger-side actions.
- Server checks must validate allowed transitions; clients cannot directly set arbitrary status.
- A driver cannot mark arrival before the trip is assigned.
- Start is blocked until vehicle confirmation and any required passenger/parcel handoff confirmation are complete.
- Completion requires valid trip state and a server-recorded completion event.
- Duplicate taps/retries must be idempotent and must not create duplicate charges, earnings or completion events.
- Cancellation requires actor, reason, current state and payment-aware handling.
- If a dispute or safety incident occurs, preserve the trip and payment evidence.

The driver screen should provide a clear next action, not a confusing collection of buttons. Include pickup navigation, arrival, wait/ contact passenger, start, complete, report a problem and emergency options. Do not claim TIMOVO dispatches emergency responders: the current emergency action opens the phone dialler and does not itself contact or dispatch emergency services.

## 8. Location, communication and privacy

Live location is needed only for a legitimate active-trip purpose. Explain when location is collected and who can see it. Share precise driver location with the assigned passenger only during the relevant active trip; do not expose a driver's home or off-duty location to customers. Limit staff access by role and log sensitive access.

Location writes must be authenticated and tied to the assigned driver and active trip. Use sensible sampling and low-data updates; avoid draining the driver's battery with unnecessary high-frequency tracking. Show a clear GPS/network warning when location is stale.

Provide in-app text messaging and voice-call options where technically supported and consented to. Voice notes/video calls are future capabilities, not current promises. Do not expose personal phone numbers by default if a safe relay can be built without paid services; if no relay exists, disclose the actual contact method. Messages should be trip-bound, reportable and subject to a clearly stated retention policy.

## 9. Earnings, fees and wallet integrity

### 9.1 Never fake a wallet

A displayed wallet balance is a financial promise. Do not create a decorative wallet or calculate a spendable balance from trip fares alone. Before showing an available balance or promising withdrawals, TIMOVO needs a canonical, auditable ledger and a tested settlement process.

Until that exists, show a transparent trip-by-trip earnings statement and clearly label amounts as estimates, pending, paid, held, adjusted or refunded. Never label pending card payments as driver earnings available for withdrawal.

### 9.2 Fare and earnings breakdown

For every completed or cancelled booking, show the available components separately:
- Passenger agreed fare / final authorised amount.
- Payment channel: cash, online or other explicitly supported method.
- Gross driver fare attributable to the trip.
- Platform commission/service fee, only if a published and approved policy exists.
- Other lawful, disclosed adjustments with reason.
- Refund, reversal or chargeback amount and status.
- Net driver amount, with the calculation visible.
- Settlement state and settlement reference when one exists.

If the platform fee policy is not configured, do not invent a percentage or silently deduct money. Any future fee must be disclosed before the driver accepts the offer and reflected consistently in the ledger.

### 9.3 Separate operational and financial states

A trip can be completed while its payment is pending. Keep booking state and payment state separate. Financial states should include only transitions supported by the payment backend, for example:
- Not required / cash due
- Checkout created
- Pending provider confirmation
- Succeeded
- Failed / expired / cancelled
- Refund pending
- Partially refunded
- Refunded
- Disputed / under review

A browser redirect is not proof of payment. Only verified provider events and reconciliation can mark an online payment as succeeded. The existing Paystack webhook validates provider signatures and independently verifies successful charges, but the current cancellation path does not yet provide a complete payment-aware refund workflow. Do not claim that driver payouts or refunds are operational.

### 9.4 Ledger and payout requirements before wallet launch

Before implementing a wallet, add a server-authoritative append-only financial ledger with:
- Unique source event and idempotency key.
- Booking/payment/refund references.
- Debit/credit entries and currency.
- Driver beneficiary and payer/payee roles.
- Created time, effective time, reconciliation state and audit metadata.
- Reversal entries instead of editing or deleting posted entries.
- Role-restricted reads and no client-side balance writes.

Payouts require a verified beneficiary account, explicit driver consent, payout request state, provider/bank reference, reconciliation, failed-payout handling, reversal and support dispute path. Do not store bank credentials or claim instant payouts without a tested provider workflow. A displayed payout schedule must reflect actual operational capacity.

### 9.5 Cash trips

Cash is not “paid” merely because a driver marks a trip complete. Record the declared cash collection, amount due, any discrepancy, and acknowledgement from the appropriate parties. Cash reconciliation and any platform fee collection must be defined before launch. Do not double-charge a passenger who paid cash or charge a card for a cash trip.

## 10. Driver cancellations, no-shows and disputes

Cancellation policy must be predictable and symmetric:
- Distinguish driver cancellation before pickup, passenger cancellation, passenger no-show, driver no-show, unsafe pickup, wrong address, vehicle failure, emergency and network failure.
- Ask for a reason and capture relevant timestamps.
- Do not apply automatic financial penalties until the policy is published, legally reviewed and evidence-based.
- Never penalise a driver for refusing an unsafe, illegal, discriminatory or materially misdescribed job.
- Repeated patterns may trigger human review, but no single unverified allegation should automatically establish guilt.
- A cancellation after online payment must invoke the payment-aware refund state machine; the app must not promise a refund until provider status is verified.
- Provide both sides with a clear status and a route to dispute an incorrect fee or incident decision.

## 11. Safety, conduct and driver support

Drivers and passengers owe each other respect. Prohibit threats, harassment, violence, discrimination, coercion, theft, unsafe driving, illegal cargo, deliberate misrepresentation and retaliation for reporting a concern.

Driver safety controls should include:
- Report passenger / sender / recipient, unsafe location, suspicious parcel, harassment, accident or vehicle problem.
- Emergency dialler access with clear statement of what TIMOVO does and does not do.
- Trip details and emergency contact information accessible during an active trip.
- Incident reference and status after submission.
- Human review and appeal channel once staffed.
- Evidence access limited to authorised reviewers; retain only as long as necessary.

A report must not disappear into an unmonitored inbox. Before public launch, assign an accountable case owner, define staffed operating hours, escalation path and actual response capacity. Do not advertise 24/7 safety support unless a trained team is truly available 24/7. Where support is unavailable, show truthful hours and emergency guidance.

## 12. Performance and fair treatment

Performance metrics should help improve service without manipulating drivers into unsafe or unprofitable behaviour.

Potential metrics, once data quality is proven:
- Completed trips and deliveries
- On-time pickup, adjusted for traffic and customer readiness
- Verified passenger feedback
- Safety incidents with reviewed outcomes
- Document and vehicle compliance
- Customer communication quality
- Cancellation reasons, separated by actor and circumstance

Fairness rules:
- Do not penalise decline rate or offline time as a standalone measure.
- Do not rank drivers solely by acceptance rate.
- Adjust for city, time, weather, network quality and service type where reliable data exists.
- Never treat an unreviewed report as a confirmed violation.
- Explain any restriction, share the evidence category and allow appeal.
- Use proportionate temporary restrictions for credible urgent safety risks, with review deadlines.
- Provide a human review path for deactivation and payment disputes.
- Do not make drivers pay to unlock access to work or improve ranking.

## 13. Driver earnings and operational dashboard

The driver dashboard should distinguish:
- Today / week / month completed work.
- Gross fares, disclosed fees and net trip earnings.
- Online payments confirmed, cash declared, pending and held.
- Refunds, reversals and adjustments.
- Actual payouts completed and pending only when a real payout system exists.
- Trip-level statement and downloadable history where feasible.

The internal operations dashboard should distinguish driver application queues, document expiry, vehicle approval queues, active drivers by enabled city/service, trip exceptions, payment reconciliation, refunds, safety cases and appeals. It must use role-based access and audit every sensitive action. Do not expose identity documents or financial details to ordinary city operators unless required for their role.

## 14. Mobile-first, low-data experience

TIMOVO must be usable from affordable Android phones and iPhones, including on unstable Nigerian mobile networks:
- Keep core driver screens lightweight; avoid large autoplay video and unnecessary image downloads.
- Compress vehicle photos before upload and support retry/resume where possible.
- Preserve unsent form data locally where safe.
- Make trip actions resilient to duplicate taps and temporary network loss.
- Show last sync time and whether an action is server-confirmed.
- Use readable text, large touch targets and clear contrast.
- Keep the online/offline control and active-trip action easy to reach.
- Do not require a laptop for routine driver onboarding or daily work.

## 15. Data model and integration requirements

The following is a target design, not a migration script. Align with existing schema names after backup and isolated restore.

Likely additive records/fields:
- Driver service eligibility and approved service-area mapping.
- Vehicle colour, private photo path, review status, expiry, active/retired status and reviewer audit.
- Vehicle-specific document records and review history.
- Vehicle reference on each driver offer and assigned vehicle reference on each booking.
- Passenger vehicle acknowledgement and substitution audit.
- Driver availability events and reason-coded status changes.
- Trip milestone and cancellation audit events.
- Financial ledger, reconciliation events, refund cases and payout records (only when a real payout process is selected).
- Driver support cases, appeals and reviewer actions.

Enforce all authorization and financial invariants server-side with database constraints/RPCs and verified provider callbacks. The browser is not trusted to decide approval, fare, driver assignment, vehicle identity, payment success, wallet balance or payout completion.

The existing system already has driver and vehicle records, offer and booking flows, role-aware trip functions, location validation, messages and Paystack payment attempts. Preserve these. Any schema change must be additive, migration-reviewed and tested against legacy records. Do not bulk-revoke existing function permissions or replace security-definer functions without function-by-function analysis.

## 16. ₦0 delivery sequence and release gates

No paid AI, KYC, maps, voice, analytics, storage or infrastructure service is required for this design. Reuse existing free-tier resources carefully; respect quotas and do not upgrade a plan or enable billing.

**Phase A — Protect and prove recovery**
- Complete full database backup, authentication export and Storage file archive.
- Restore into an isolated project/environment and verify accounts, schema, policies, functions and representative files.
- Until this is done, no production schema or app changes.

**Phase B — Synthetic driver workflow**
- Build and test onboarding, document review, per-vehicle approval and active service-area eligibility using synthetic users and vehicles.
- Test two or more vehicles for one driver, wrong vehicle selection, expired documents and inactive city.

**Phase C — Offer and trip integrity**
- Implement vehicle-bound offers and atomic booking assignment in the isolated environment.
- Test passenger confirmation, substitution, trip transitions, cancellation, network retry and authorization boundaries.

**Phase D — Earnings integrity**
- Complete payment-aware cancellation/refund design and tests.
- Implement ledger and payout only after provider, legal, operational and reconciliation decisions are approved.
- Test duplicate webhooks, concurrent checkout, partial refund, cash/card separation and failed payout.

**Phase E — Human operations readiness**
- Train named reviewers and city operations staff.
- Prove complaint ownership, escalation, appeals, payment support and actual coverage hours.
- Publish only support promises that can be met.

**Phase F — Controlled city pilot**
- Start with one enabled city and a small, vetted driver cohort.
- Expand to additional cities/services only after evidence shows safety, support, vehicle identity, payment and trip reliability.
- National architecture must not be mistaken for nationwide live coverage.

Release is blocked until backup and restore are proven, critical authorization tests pass, exact vehicle confirmation works, payment/refund states are truthful, driver support is staffed, and rollback is documented.

## 17. Known gaps and current implementation status

This document is a design specification, not a statement that the features are already live.

Known gaps from the read-only review:
1. Driver vehicles currently lack per-vehicle approval, colour, photo path and active/retired state.
2. Driver offers and bookings currently lack a booking-bound vehicle reference; the assigned-driver lookup can return the driver's newest vehicle rather than the vehicle intended for that booking.
3. Driver registration does not currently capture the complete passenger-facing vehicle identity and confirmation workflow.
4. Existing payment attempts and verified Paystack webhook do not constitute a complete driver wallet, payout or refund system.
5. Cancellation after a successful online payment is not yet connected to a complete refund workflow.
6. Incident reporting exists, but a fully staffed case-management and response operation has not been proven.
7. No isolated restore or full backup has yet been completed; no synthetic end-to-end driver workflow test has been executed.

No driver account, profile, booking, message, verification record, payment, storage object, production database, secret, infrastructure resource or deployment was changed while preparing this specification.

## 18. Decisions to settle before implementation

1. Which service categories and vehicle classes are included in the first controlled pilot?
2. What exact documents are legally required for each driver and vehicle class in the first city?
3. What fare/fee policy, if any, applies, and how will it be disclosed before acceptance?
4. Which payment methods are enabled for the pilot, and who handles cash reconciliation?
5. Which payout provider and settlement schedule can be supported without adding unaffordable costs?
6. What are the actual staffed support hours and escalation contacts?
7. What trip/location/message retention periods are justified and lawful?
8. What service-area boundaries and capacity rules are active for each city?

Until these decisions and the release gates are satisfied, keep this as a design blueprint and do not expose unfinished wallet, payout, 24/7 support or nationwide-availability claims.
