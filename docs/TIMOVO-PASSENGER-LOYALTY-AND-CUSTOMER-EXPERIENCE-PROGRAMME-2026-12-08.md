# TIMOVO Passenger Loyalty and Customer Experience Programme

**Date:** 8 December 2026  
**Status:** Proposed product and operating specification — not implemented  
**Development branch:** `feature/timovo-live-trip-map`  
**Production branch:** `main`  
**Brand:** Every Move, Elevated.

## 1. Purpose and customer promise

TIMOVO should earn repeat use by making every passenger journey understandable, respectful, safe, fairly priced and dependable. Loyalty must be the result of a good service—not a trick that traps customers with confusing points, hidden conditions or discounts that the business cannot afford.

**Passenger promise:** know the price you accepted, know who and what vehicle is coming, understand the trip status, and know what to do when something goes wrong.

This programme is a target standard. It does not claim that the current application already provides every capability described here. Features must not be advertised until implemented, tested, staffed and legally cleared.

## 2. Non-negotiable experience principles

1. **Respect both sides:** passengers and drivers deserve dignity. Abuse, threats, harassment, discrimination and violence are unacceptable regardless of who initiates them.
2. **Price clarity:** show the complete fare and any applicable fee before a passenger accepts an offer. No hidden post-acceptance charges.
3. **Informed choice:** explain that drivers submit offers and the passenger chooses one; do not imply that a driver is already assigned before acceptance.
4. **Identity before pickup:** show the assigned driver's identity and the exact vehicle tied to that booking, not merely the driver's latest vehicle record.
5. **Truthful status:** distinguish a report being saved from a human support agent acknowledging it.
6. **Reliability over decoration:** a beautiful map or animated status is not a substitute for accurate, fresh trip information.
7. **Low-bandwidth resilience:** essential booking, trip details, safety information and support routes must remain understandable on affordable phones and unstable networks.
8. **Privacy by default:** reveal only the information required for the current trip; explain location and contact sharing.
9. **Accessible by design:** readable text, clear contrast, screen-reader labels, simple language, large touch targets and alternatives to audio-only instructions.
10. **No dark patterns:** no preselected paid extras, misleading countdowns, fake scarcity, forced referrals or hidden loyalty conditions.
11. **Fair economics:** passenger rewards must not be funded by undisclosed driver deductions or below-cost promises.
12. **Preserve trust and records:** improve existing accounts and valid trip history without destructive migrations.

## 3. Passenger journey standard

### 3.1 Account and first use
- Keep registration proportionate. Collect only information needed to operate the service, protect accounts and meet local legal requirements.
- Explain why each sensitive permission is requested. Location permission should be requested in context, with a manual pickup entry alternative where feasible.
- Do not imply that a passenger has completed government identity verification unless a real, documented verification process has succeeded.
- Provide clear account recovery, privacy controls and a way to contact support.
- Explain service availability by city and service type. Never show a city as operational merely because it exists in a database; local drivers, support and emergency procedures must be ready.

### 3.2 Booking request
Before submission, the passenger should review:
- Pickup and destination, with editable map pin and written address/landmark.
- Ride or delivery type and passenger/parcel details relevant to that service.
- Any accessibility or assistance request the passenger chooses to disclose.
- A fare guidance range if the system can calculate it responsibly, labelled as an estimate and not a guaranteed fare.
- The fact that the request is pending and drivers may submit offers; a request is not yet a confirmed ride.

Prevent accidental duplicate requests. Disable repeated submission while a request is being processed and use server-side idempotency so retries return the original request instead of creating duplicates.

### 3.3 Driver offers and passenger choice
- Show each eligible offer's total proposed fare, estimated pickup time/distance where available, driver profile, rating context and verified status only when genuinely verified.
- Clearly label estimates and disclose when information is unavailable.
- Let the passenger compare offers without pressure or a deceptive countdown.
- Give each offer an explicit expiry and show the remaining time only when the server enforces that expiry.
- Let the passenger accept one offer. Confirm the exact total and payment method before final acceptance.
- Explain that choosing an offer confirms the booking; do not silently change the fare afterward.
- If no offer arrives or all offers expire, provide clear next steps: wait, edit/cancel request or try again. Do not imply that a driver is on the way.

### 3.4 Confirmed driver and vehicle
Before pickup, display a booking-bound snapshot:
- Driver's name and profile photo where lawfully collected.
- Driver verification state and what that state means.
- Vehicle type, make, model, colour and registration plate.
- Vehicle photo where verified and useful.
- Clear pickup point and estimated arrival, with the time last updated.
- A simple mismatch action if the driver or vehicle does not match.

The vehicle shown must be the vehicle approved for this booking. Do not fetch the driver's latest vehicle record and assume it is the one assigned to the passenger. A registered vehicle is not automatically a verified or inspected vehicle.

### 3.5 Waiting, pickup and trip in progress
- Show clear states: driver accepted, driver approaching, arrived, trip started, completed or cancelled.
- Show when location is stale or unavailable; remove or visually de-emphasise stale markers rather than presenting them as live.
- Provide a non-map text status for low bandwidth and accessibility.
- Provide a safe way to contact the driver without exposing personal phone numbers unnecessarily.
- Offer trip sharing only with passenger consent and explain who receives the link and when it expires.
- Make cancellation rules and any fee visible before confirmation. Apply them consistently and provide a reason and appeal route for disputed charges.
- If a trip is in progress, provide an emergency exit/help route that does not depend on an ordinary cancellation flow.
- Explain the actual emergency service pathway in the relevant country. Do not imply TIMOVO dispatches emergency responders unless a real staffed and tested service exists.

### 3.6 Completion, receipt and next action
After completion, provide a durable receipt with:
- Final agreed fare and itemised platform or other fees, if applicable.
- Payment method and payment status; do not call a payment successful until verified.
- Driver and booking reference.
- Any approved adjustment with a reason and audit trail.
- Support, lost-property and complaint routes.
- Separate options to rate the trip and report a safety or service issue.

A trip marked completed must not automatically imply a payment was captured or a refund was processed.

## 4. Fare fairness and affordability

### 4.1 Fare disclosure
- The passenger sees the full proposed fare before accepting.
- No hidden booking, platform, convenience or payment fee.
- No unilateral fare increase after acceptance. A route or destination change must require an explicit, logged agreement and show the revised amount before it takes effect.
- Toll, parking or other pass-through charges must be explained in advance where reasonably possible and itemised afterward.
- Cash and digital payment users receive the same honest price disclosure.

### 4.2 Price guidance
TIMOVO may offer a suggested fare range to help passengers and drivers make informed decisions. The range must be based on explainable local inputs, periodically reviewed for accuracy and clearly labelled as guidance—not a guaranteed quote. Avoid using opaque surge multipliers that exploit emergencies, weather, late hours or a passenger's vulnerability.

### 4.3 Sustainable promotions
- Every promotion has an owner, budget, start/end date, eligible service area, eligibility rules and maximum liability.
- State who funds the discount: TIMOVO, a merchant/partner or another disclosed sponsor.
- Do not reduce a driver's agreed net earnings to fund a passenger coupon without clear, prior driver agreement.
- Cap promotion exposure and monitor incremental completed trips, contribution margin, fraud and repeat behaviour after the offer ends.
- Do not promise permanent low prices or unlimited discounts before unit economics support them.

## 5. Passenger loyalty programme

### 5.1 Recommended design: simple, earned and transparent
Start with a lightweight loyalty framework only after reliable trip completion and financial records exist. Potential rewards:
- Points or credits for eligible completed trips.
- Milestone recognition for consistent, respectful use.
- Partner-funded benefits that add real value without increasing the trip fare.
- Referral rewards after a referred passenger completes a qualifying trip, not merely after account creation.

### 5.2 Rules passengers must see
Before joining, disclose:
- How points are earned and calculated.
- Which trips and payment methods qualify.
- Whether cancelled, refunded, disputed or fraudulent trips are excluded.
- Redemption value, minimum threshold and any limits.
- Expiry date and reminders, or explicitly state that points do not expire.
- Whether rewards can be transferred or combined.
- What happens if a trip is later refunded or reversed.
- How to challenge a missing or incorrect reward.

Do not launch points with unclear monetary value. Do not silently devalue earned rewards. Give reasonable notice and preserve already-earned value according to published terms and local law.

### 5.3 Fairness and inclusion
- Do not penalise passengers for choosing cash or lacking a bank card.
- Do not require a paid membership to receive ordinary safety or support protections.
- Do not reward abusive behaviour, fake trips, self-referrals or collusion.
- Do not make a loyalty tier a condition for receiving safe or lawful service.
- Avoid complicated status tiers at launch; a transparent basic programme is better than confusing prestige levels.

### 5.4 Referral integrity
Use referral codes with clear eligibility, fraud checks, reward caps and a published payment/credit timeline. Block self-referrals and obvious duplicate-account abuse using proportionate controls. Provide a human review route for legitimate users incorrectly flagged.

## 6. Respect, conduct and passenger protection

The same conduct standard applies to both sides:
- No threats, physical violence, harassment, sexual harassment, intimidation, discriminatory abuse or retaliation.
- Passengers must treat drivers respectfully; drivers must treat passengers respectfully.
- No coercion to pay outside the agreed fare or to change a destination without consent.
- No sharing another person's private contact, identity or trip details without lawful reason and consent.
- No retaliation for declining a trip, cancelling under a permitted rule, making a complaint or reporting a safety concern.

Make the code of conduct visible during onboarding and accessible from every active trip. Reports should be booking-linked where possible, categorised, acknowledged by a human team under a published service level, investigated fairly and appealable. Do not automatically punish a person solely because a report was submitted; use proportionate interim protections when credible immediate risk requires them.

## 7. Customer support and complaint ownership

A support experience is not complete because a database row or notification was created.

### 7.1 Minimum case lifecycle
1. Passenger submits an issue and receives a unique reference.
2. The interface states accurately whether the case is merely recorded or has been acknowledged by a person.
3. A named team or accountable queue owns the case.
4. The passenger receives an expected response window and can see status changes.
5. The agent records evidence, actions, decision and reason.
6. The passenger can request review or appeal.
7. Resolution and any refund/credit are separately confirmed.

### 7.2 Priority classes
- **Immediate danger:** direct the person to local emergency services first; route to a staffed TIMOVO incident process only when one exists and is monitored.
- **Safety or identity mismatch:** urgent human review; provide clear instructions not to proceed if the vehicle/driver does not match.
- **Payment, cancellation or fare dispute:** evidence-based review with transaction and booking references.
- **Lost property:** privacy-safe contact and documented handover.
- **General service issue:** acknowledged and tracked with a reasonable response target.

Publish service hours and response targets only after staffing, training, escalation and coverage have been tested. Do not claim 24/7 support unless it is genuinely staffed 24/7.

## 8. Cancellation, refunds and lost property

- Display cancellation rules before booking and again before the passenger confirms a cancellation that may incur a fee.
- Explain who may be charged, why, the amount and how to dispute it.
- Distinguish passenger cancellation, driver cancellation, driver no-show, passenger no-show, safety cancellation and system failure.
- Never charge a passenger for a driver or platform failure.
- A refund request is not a refund. Show requested, under review, approved, processing, completed or declined states accurately.
- Keep an auditable record linking booking, payment, adjustment, refund and support case.
- Never promise a refund time until the payment provider and internal process can meet it.
- For lost property, facilitate contact without exposing private phone numbers; record consent and handover, and do not guarantee recovery.

## 9. Family, guest and business travel

Later-stage capabilities may include booking for another person, trusted contacts, family profiles, scheduled rides and business accounts. They require:
- Clear identification of the actual rider and booking organiser.
- Consent from the person whose trip/location is shared.
- A way for the driver to identify the correct passenger without revealing unnecessary personal data.
- Clear responsibility for payment, changes and support.
- Separate privacy controls and audit trails for business administrators.
- No assumption that a child or vulnerable passenger can independently consent to every feature; apply local law and safeguarding requirements.

These features should not be enabled until operational and legal processes are ready.

## 10. Low-bandwidth, accessibility and inclusive design

- Keep core booking and trip screens lightweight.
- Provide text alternatives to map-only information and audio-only alerts.
- Show network state and last successful update time.
- Preserve entered booking details during temporary connection loss; never create duplicate bookings on retry.
- Make retry actions safe and idempotent.
- Use plain language and localised currency, dates, units and terminology.
- Support assistive technologies, scalable text and adequate contrast.
- Collect accessibility requests only when needed and restrict access to those details.
- Do not promise wheelchair-accessible or other specialist vehicles until supply is verified in that city.

## 11. Passenger privacy and account trust

- Explain location collection, trip sharing, retention and deletion in plain language.
- Limit driver/passenger contact exposure and prevent use of trip data for unrelated marketing without lawful consent.
- Make marketing and loyalty communications opt-in and easy to stop.
- Protect account recovery and sensitive support attachments.
- Restrict access to trip reports and identity data to authorised staff with audit logs.
- Do not expose exact trip history or live location to family members or contacts without the passenger's explicit choice or lawful basis.
- Review third-party map and messaging providers for data disclosure before launch.

## 12. Metrics that measure real customer value

Track by city, service type, payment method and relevant cohort, while minimising personal data:
- Booking request to accepted-offer conversion.
- Fulfilment rate and completed trips per request.
- Median and 90th percentile time to first offer and pickup.
- Offer expiry and booking abandonment rates.
- Duplicate booking and failed retry rate.
- Fare distribution, estimate accuracy and post-acceptance fare-change complaints.
- Driver and passenger cancellation/no-show rates, separated by cause.
- Safety reports per completed trip, acknowledgement time and resolution time.
- Support first-response and resolution time; reopened and appealed cases.
- Refund request, approval and completion time.
- Repeat completed trips at 30/60/90 days.
- Passenger satisfaction and complaint rate, interpreted alongside response bias.
- Loyalty redemption, fraud, cost per incremental completed trip and contribution margin after rewards.
- Accessibility request fulfilment and low-bandwidth task success.

Never optimise repeat rides by suppressing complaints, discouraging safety reports or penalising users who choose not to return. Safety-report volume can rise when reporting becomes easier; interpret it with severity, response quality and exposure, not as a simple failure metric.

## 13. Current project gaps that must shape the roadmap

Prior read-only reviews of the development branch identified material gaps. These are not solved by this strategy document:

1. **Duplicate booking risk:** no complete client/server idempotency flow was verified. Repeated taps or retries may create duplicate requests.
2. **No request/offer expiry:** pending bookings and offers can remain open without a reliable deadline and expiry process.
3. **Live updates:** no complete booking-scoped realtime or polling refresh was verified; users may need manual refresh.
4. **One-active-trip invariant:** no database-enforced global rule was verified to prevent conflicting active trips for a driver.
5. **Cancellation and payment coordination:** payment/refund state is not fully integrated with booking cancellation and final receipt.
6. **Vehicle identity:** current passenger display does not show all desired vehicle details, including colour; vehicle identity is not a booking-bound immutable snapshot.
7. **Location freshness:** stale map markers can remain visible; age is not continuously refreshed and offline/reconnect handling is incomplete.
8. **Human support acknowledgement:** safety reports create in-app notification records, but that is not proof of a human acknowledgement, staffed response or escalation.
9. **Emergency response:** an emergency dialler link is not a TIMOVO emergency-response service. No responder dispatch should be implied.
10. **Refund ledger and case history:** a complete immutable financial/refund ledger and append-only support review history were not verified.
11. **Loyalty foundations:** do not launch points or credits until completed-trip, payment, refund and fraud records can support accurate balances and reconciliation.

These gaps must be re-tested against current code and database before implementation; this list records the state of prior audits, not a guarantee that no subsequent work has occurred.

## 14. Phased delivery plan

### Phase A — Trust and booking correctness (before public pilot)
- Fix duplicate booking/idempotency and retry behaviour.
- Add server-enforced booking and offer expiry.
- Enforce one-active-trip and race-safe acceptance/cancellation.
- Bind driver and approved vehicle identity to the accepted booking.
- Make status, location freshness and network state truthful.
- Define cancellation/no-show and dispute rules.
- Correct support and emergency wording; establish real human ownership and escalation.
- Test with synthetic accounts and trips, including concurrent requests, offline/reconnect and failure cases.

### Phase B — Passenger support and receipts
- Build booking-linked support cases with acknowledgement, ownership, status history and appeal.
- Add accurate trip receipts and payment/refund reconciliation before enabling payment-dependent claims.
- Add lost-property process and privacy-safe contact.
- Publish only service hours and response targets that are actually staffed.

### Phase C — Measured loyalty pilot
- Start with a small, capped, funded benefit in one operational city.
- Use a transparent rule set and reconcile every reward against completed eligible trips.
- Monitor fraud, incremental repeat trips, cost and contribution margin.
- Keep ordinary cash and non-loyalty passengers on equal safety and support standards.
- Pause automatically or manually when the budget cap or reconciliation fails.

### Phase D — Expansion
- Add family/guest bookings, business travel, scheduled trips, accessibility supply and partner benefits only after city-level legal, supply, privacy, support and safety gates pass.
- Localise currency, consumer terms, tax, insurance, payment methods and complaint routes for each country.
- Expand one city at a time using evidence, not ambition alone.

## 15. Release gates and no-go conditions

Do not launch a passenger loyalty programme or claim a premium customer experience until:
- Booking and offer lifecycle tests pass, including retries, expiry and concurrency.
- Passenger sees the correct booking-bound driver and vehicle.
- Fare and cancellation terms are visible and enforced consistently.
- Live location is clearly marked fresh, delayed or unavailable.
- Support and safety reports have a real staffed acknowledgement and escalation path.
- Emergency wording accurately reflects the local service.
- Refunds, credits and reward balances reconcile to an auditable ledger.
- Privacy, security, consumer protection, insurance and local transport requirements are reviewed.
- Accessibility and low-bandwidth testing passes on supported devices.
- Promotions have a funded budget and do not silently reduce driver earnings.
- Backup and restore readiness is proven before production migrations or rollout.

**NO-GO:** do not enable live passenger loyalty credits, cash-equivalent points, automated refunds, live payment promises, 24/7 support claims or emergency-response claims until their operational and technical foundations are verified. The existing project backup/restore readiness checkpoint remains a separate prerequisite for risky production changes.

## 16. Decisions intentionally left open

The following must be decided from real operating data and legal review—not guessed:
- Whether loyalty begins as points, fixed credits or partner-funded perks.
- Reward rate, redemption value, expiry and maximum liability.
- Promotion budget and eligible cities/services.
- Support hours and response-time targets.
- Cancellation fee amounts and refund timelines.
- Fare guidance methodology and any local regulatory constraints.
- Whether guest, family and business booking features are appropriate for the first pilot.

## 17. Final product standard

TIMOVO should not ask passengers to be loyal before it has earned their trust. The best loyalty programme is a dependable journey: a fair price, a respectful driver, the correct vehicle, accurate updates, honest support and a fair resolution when something goes wrong.

**Build trust first. Reward genuine repeat value second. Expand only when the service can keep its promises.**
