# TIMOVO Trust, Ratings, Reputation and Fair Rewards Programme

**Date:** 8 December 2026  
**Repository:** `XpensiveMide/Timovo`  
**Development branch:** `feature/timovo-live-trip-map`  
**Status:** Product, policy and engineering specification — not implemented  
**Production status:** No application, database, account, rating, reward, payment or deployment changes  
**Core promise:** Reward trustworthy behaviour, protect both sides from rating abuse, and never turn reputation into an unfair punishment system.

## 1. Vision

TIMOVO should make trust visible and good service worth repeating. Reliable drivers should be recognized for professionalism, safe driving, punctual communication and respectful service. Passengers should also be recognized for respectful conduct, clear communication, fair cooperation and responsible use of the platform.

The programme must not become a popularity contest, a hidden employment score, or a mechanism for pressuring people to give five stars. A driver should not lose a livelihood because of one angry passenger. A passenger should not be denied a ride because a driver dislikes a fair complaint. A high rating must never excuse misconduct or replace identity, vehicle and safety checks.

**The standard:** reputation is evidence-informed, contextual, two-sided, explainable and appealable. Rewards are earned through consistent, verified behaviour and funded transparently.

This is a target programme. No benefit, badge, discount, priority access or payout should be advertised until the eligibility rules, funding, legal position and operational delivery have been implemented and tested.

## 2. Current verified foundation

The feature-branch frontend and live Supabase metadata/functions were reviewed without reading personal review rows or changing data.

### 2.1 Existing trip reviews

The current `trip_reviews` table contains:
- Review ID and booking ID.
- Reviewer and reviewee user IDs.
- Integer rating from 1 to 5.
- Optional comment, maximum 1,000 characters.
- Creation timestamp.

Existing database constraints establish:
- One review per reviewer per booking.
- Reviewer and reviewee cannot be the same user.
- Rating must be between 1 and 5.
- Comment is limited to 1,000 characters.
- Booking and user foreign keys are enforced.

### 2.2 Existing submission controls

The `submit_trip_review` RPC:
- Requires authentication.
- Accepts only ratings from 1 to 5.
- Requires a completed booking.
- Allows only the booking's passenger or assigned driver to submit.
- Determines the other participant server-side.
- Rejects a duplicate review by the same person for the same booking.
- Inserts the review through a SECURITY DEFINER function.

This is a useful verified-trip foundation and must be preserved.

### 2.3 Existing visibility and notification

The current RLS SELECT policies allow:
- Reviewers to read reviews they submitted.
- Reviewees to read reviews they received.
- Administrators to read trip reviews.

An insert trigger creates an in-app notification for the review recipient. The driver completed-trips screen displays the driver's average received rating and rating count through `get_my_trip_rating_summary`. The passenger's completed booking screen provides a review form; the driver completed-trips screen also provides a review form, so the design supports both sides rating each other.

The current rating summary is a simple arithmetic average and count of ratings received by the authenticated user. It is not a complete trust score.

### 2.4 Current limitations and risks

The current implementation does not yet establish:
- A protected review window or double-blind reveal process.
- Structured service-quality dimensions.
- A right of reply or review-dispute process.
- Moderation and evidence-led handling of abusive, discriminatory or private information in comments.
- A clear review retention and privacy policy.
- Fraud detection for collusive, retaliatory or incentivized ratings.
- A fair confidence model for low sample sizes.
- A separation between safety cases and ordinary ratings.
- A reward ledger, eligibility rules, budget or funded reward programme.
- A published policy explaining whether ratings influence eligibility, discovery or offer distribution.

The review recipient can currently read received reviews under RLS. The frontend tells the reviewer that ratings cannot be edited after submission. The existing summary and UI should not be described as a complete reputation programme.

## 3. Trust model: three separate layers

TIMOVO must keep these concepts separate.

### Layer A — Verified eligibility
Confirms whether the person and vehicle satisfy identity, licence, insurance, registration, vehicle approval and service-area requirements. A rating cannot make an unverified person or vehicle eligible.

### Layer B — Service reputation
Summarizes verified completed-trip feedback and reliable service behaviour. It must include sample size and context, and must not turn one complaint into a final finding.

### Layer C — Safety and conduct casework
Handles reports of threats, violence, harassment, unsafe driving, discrimination, coercion and other serious incidents. Safety cases are assessed through the safety and appeals process, not decided by a star average.

A five-star average does not cancel a substantiated safety case. A one-star review does not itself prove misconduct. A report is not a rating, and a rating is not an investigation.

## 4. Mutual rating experience

### 4.1 Who can rate whom

After a booking reaches the authoritative `completed` state:
- The passenger may rate the assigned driver.
- The assigned driver may rate the passenger.
- No unrelated account may rate either participant for that booking.
- A cancelled, pending or incomplete booking is not rateable through the ordinary trip-review flow.
- The database determines reviewer and reviewee from the booking; clients cannot choose arbitrary user IDs.

One review per person per booking remains the default. Duplicate submissions must return a clear “already submitted” outcome without creating another review.

### 4.2 Timing and double-blind protection

Adopt a review window with a configurable closing deadline (proposed starting point: seven days after completion, subject to product/legal review).

To reduce retaliation:
- A review should not be revealed to the other participant until both participants have submitted, or the review window closes.
- The submitter should see a private receipt, not the other party's unpublished review.
- After reveal, both sides see the same published review state.
- The system must not reveal whether the other party has submitted before the reveal condition is met.
- Late submissions after the published deadline are rejected or routed to a documented exception process; do not silently accept them.
- If either party reports an immediate safety issue, do not force them to wait for the review window to access the safety-report flow.

The exact window is a product decision. Server time, not a device clock, controls the deadline.

### 4.3 Rating scale

Use a clear five-point scale with plain-language anchors:
- **5 — Excellent:** consistently respectful, safe and reliable.
- **4 — Good:** positive experience with minor issues.
- **3 — Acceptable:** completed the trip; meaningful improvement may be needed.
- **2 — Poor:** material service problem.
- **1 — Very poor:** serious dissatisfaction; use the safety-report flow for threats, violence or immediate danger.

Do not imply that 3 stars is misconduct. Do not force every passenger to rate. Do not preselect five stars or use manipulative wording.

### 4.4 Optional structured feedback

A future review form may include a small set of role-appropriate, behaviour-based prompts.

**Passenger rates driver**
- Respectful communication.
- Safe driving.
- Pickup and route communication.
- Vehicle matched the approved booking identity.
- Vehicle condition and cleanliness.

**Driver rates passenger**
- Respectful communication.
- Accurate pickup and destination details.
- Cooperation with reasonable safety instructions.
- Respect for driver, vehicle and property.
- No threats, harassment or intimidation.

Allow “Not applicable” where the passenger/driver cannot reasonably assess a dimension. Avoid collecting sensitive personal characteristics or inviting comments about protected traits.

The overall star rating should remain distinct from safety reports. A serious incident should be reported through the dedicated safety flow, not buried in a star score.

## 5. Fair reputation display

### 5.1 Show context, not just a number

Where reputation is displayed, show:
- Average rating, rounded consistently.
- Number of verified completed-trip ratings.
- A clear label that it is based on completed TIMOVO trips.
- A “new to TIMOVO” state when there is insufficient history.
- The date range or recency context when useful.
- A way to understand the rating policy.

Never display a new driver's first rating as if it were a statistically reliable long-term score.

### 5.2 Minimum sample and confidence

Proposed display rules for testing:
- 0–4 ratings: “New to TIMOVO” or “Building trip history”; do not display a prominent numeric reputation badge.
- 5–19 ratings: show the average with the count and a low-sample explanation.
- 20+ ratings: show the average and count without the low-sample warning, while still displaying the sample size.

These thresholds are proposals, not universal statistical guarantees. Test them with real-world distribution and fairness analysis before adoption.

Use a confidence-aware internal metric only after the methodology is documented and independently tested. Do not quietly substitute a weighted score for the visible average. If Bayesian shrinkage or another statistical adjustment is explored, label it as an internal discovery aid and do not use it for punitive decisions.

### 5.3 Recency and volume

- Do not reward people merely for accumulating the largest number of trips.
- Separate reliability measures from popularity.
- A driver who works part-time should not be penalized for fewer completed trips.
- A passenger who books infrequently should not be labelled untrustworthy because their sample is small.
- Do not compare different service types or cities without accounting for relevant operating conditions.
- Monitor whether ratings differ systematically by location, language, trip length, time of day, disability/accessibility requests or other contextual factors. Do not collect sensitive attributes merely to build a fairness dashboard.

## 6. Rating integrity and anti-manipulation

### 6.1 Prohibited behaviour

Neither side may:
- Demand five stars or threaten a poor rating.
- Offer money, discounts or favours in exchange for a particular rating.
- Submit a rating for a trip they did not participate in.
- Coordinate fake trips or reciprocal rating rings.
- Create duplicate accounts to manipulate reputation.
- Retaliate against someone for a fair review or safety report.
- Publish private information, phone numbers, addresses or identifying documents in a review.
- Use slurs, threats, sexual content or discriminatory abuse in review comments.
- Ask another person to submit a review on their behalf.

### 6.2 Abuse and fraud signals

Use multiple signals and human review; do not punish from one automated flag. Potential signals include:
- Repeated ratings between the same small group of accounts.
- Unusual bursts of reviews after a shared event.
- Duplicate device/account patterns where lawful and proportionate.
- Repeated identical comment text.
- Reviews submitted without a valid completed trip.
- Attempts to coerce or purchase a rating.
- Rating patterns that sharply diverge from corroborated trip events.

Signals are investigation leads, not proof. Do not collect invasive device fingerprints or unrelated location history without a documented necessity, privacy review and lawful basis.

### 6.3 Rate limits and idempotency

- Enforce one review per reviewer per booking at database level.
- Add safe retry/idempotency behaviour so network retries do not create duplicate review records.
- Apply sensible submission rate limits without blocking legitimate users with poor connectivity.
- Validate comment length and sanitize rendered output.
- Do not rely on disabled buttons or browser checks as security controls.

## 7. Review privacy, moderation and response

### 7.1 Privacy

- Do not expose a review before the agreed reveal condition.
- Do not expose private reviewer contact details.
- Keep internal moderation notes and fraud signals private.
- Do not make comments searchable by public search engines by default.
- Explain to users that a review may be visible to the trip counterpart after the review window and to authorized moderators.
- Define retention and deletion rules consistent with applicable law and legitimate dispute needs.

### 7.2 Comment moderation

Allow users to flag a review for:
- Threats or harassment.
- Discriminatory or hateful content.
- Private information.
- Spam, advertising or unrelated content.
- False statements or review manipulation.
- Other policy breach.

A flag should create a moderation case, not automatically delete the review or punish the author.

Use automated filtering to detect likely prohibited content for review, but preserve context and provide a human review path. A comment may be hidden temporarily where it contains a credible threat or exposed private information; preserve the original securely for authorized review.

### 7.3 Right of reply

Allow a concise, professional public response after a review is published:
- One response per review, with a controlled edit window if approved.
- Character limit and content rules.
- No threats, private data, retaliation or attempts to identify a confidential reporter.
- Moderation and appeal route identical in principle for drivers and passengers.

A reply is not an opportunity to argue with or expose the reviewer. It should explain the user's perspective calmly.

### 7.4 Disputes and corrections

Users may request review where:
- The rating is attached to the wrong trip/person.
- The review includes private information, threats or prohibited content.
- The review is demonstrably fraudulent or linked to manipulation.
- A technical error caused duplicate or invalid submission.

A user may not demand removal solely because they dislike a truthful opinion. Moderators should distinguish opinion from demonstrably false factual claims, prohibited content and policy violations.

Keep an append-only moderation history: case opened, reviewer access, temporary hiding, decision, rationale, appeal and final outcome. Do not silently overwrite the original review.

## 8. Reputation must not become an unfair punishment engine

The following are prohibited:
- Automatic permanent suspension based only on a star average.
- Automatic driver deactivation from one low rating.
- Automatic passenger refusal from one low rating.
- Treating a low rating as proof of a safety allegation.
- Hiding a rating threshold inside dispatch or account restrictions without disclosure.
- Penalizing drivers for declining offers.
- Penalizing passengers for choosing another driver's offer.
- Punishing someone for submitting a safety report or appeal.
- Allowing a business partner to buy a higher reputation score.

If ratings are ever used to influence discovery or offer ordering, publish the factors, test disparate impact, allow correction and appeal, and retain a fair opportunity for new users. Do not make a single star threshold the sole determinant of access to work or transport.

A substantiated serious safety case may justify a proportionate restriction under the separate safety process. That decision must be based on evidence and reviewed under the published appeal rules, not inferred from ratings.

## 9. Driver recognition and rewards

### 9.1 Reward what TIMOVO actually values

Reward consistent, verifiable behaviour such as:
- Safe, completed trips.
- Respectful communication.
- Accurate vehicle identity and current documents.
- Reliable fulfilment after accepting a trip.
- Clear communication about delays.
- Helpful conduct and accessibility support where voluntarily offered and properly trained.
- Participation in optional safety and service training.
- Constructive resolution of service issues.

Do not reward speeding, excessive online hours, unsafe trip volume, acceptance of every offer, or pressure to work while tired.

### 9.2 Recognition ladder

Proposed recognition levels (names may change after brand testing):
1. **New Partner:** verified onboarding completed; building trip history.
2. **Trusted Partner:** minimum verified completed-trip sample and sustained policy-compliant service.
3. **Excellent Service:** stronger sample and consistent service dimensions, without unresolved serious substantiated conduct findings.
4. **TIMOVO Ambassador:** invited recognition for sustained professionalism, helpful community contribution and completed optional training.

Recognition is not a guarantee of earnings, employment, insurance, priority dispatch or special legal status. Eligibility criteria must be published, time-bounded and appealable.

### 9.3 Non-cash benefits first

Start with benefits that are useful and affordable:
- Publicly visible recognition badge with user consent.
- Driver education and safety training.
- Optional profile/business presentation improvements.
- Access to practical partner offers only where a real written partnership exists.
- Periodic driver listening sessions and product feedback opportunities.
- Recognition for safe, helpful service stories, with permission.

Do not sell badges or allow payment to purchase trust status.

### 9.4 Financial rewards only when funded

Possible later benefits:
- Platform-funded trip-fee rebates.
- Sponsor-funded fuel, maintenance, data or safety-equipment vouchers.
- Training grants or vehicle-care support.
- Limited seasonal performance bonuses with published caps and end dates.

Every financial benefit must have:
- A defined funding source and approved budget.
- Eligibility and exclusion rules published before the period begins.
- A clear calculation and maximum amount.
- A reward ledger and receipt.
- Expiry, reversal and dispute rules.
- Tax/accounting and local legal review.
- No hidden deduction from another driver's earnings.
- No requirement to borrow, subscribe or pay to qualify.

Never announce a cash bonus until the money is reserved and payout operations have passed end-to-end tests.

## 10. Passenger appreciation and loyalty

### 10.1 Reward respectful, responsible use

Recognize passengers for:
- Respectful communication.
- Accurate pickup information.
- Following reasonable safety instructions.
- Completing bookings responsibly.
- Using support and reporting tools honestly.
- Giving constructive feedback without abuse.

Do not reward passengers for giving five stars. Do not make a discount conditional on a positive review. Do not punish a passenger for reporting a legitimate safety concern.

### 10.2 Low-cost appreciation first

Start with:
- Thank-you messages after successful trips.
- Optional trip-history milestones.
- Clear service receipts and easy rebooking.
- Early access to genuinely tested features, where fair.
- Voluntary referral recognition only after fraud controls and budget approval.
- Occasional platform-funded credits after the unit economics are proven.

### 10.3 Passenger credits

If credits are introduced:
- TIMOVO funds them; they must not be deducted from driver earnings.
- State amount, expiry, eligible services and restrictions before the passenger earns them.
- Show available balance and transaction history.
- Prevent duplicate credits from retries or duplicate accounts.
- Provide a correction/dispute route.
- Never make credits expire without clear advance notice.
- Do not use misleading “cash balance” language if credits are not withdrawable money.
- Model cost per retained passenger, contribution margin and redemption liability before launch.

## 11. Rewards ledger and financial integrity

Do not store a reward as an editable profile number or a frontend-only counter.

A future reward ledger should be append-only and record:
- Unique reward event ID and idempotency key.
- Account receiving the reward.
- Reward type and source programme.
- Related booking or qualifying event where appropriate.
- Amount/quantity and currency if monetary.
- Funding source: TIMOVO budget, sponsor or partner.
- Rule version and eligibility snapshot.
- Created, pending, approved, paid/redeemed, expired or reversed state.
- Approver/automation actor and reason.
- Payment provider reference where a real payout exists.

Corrections must create compensating ledger events, not rewrite history. Reward ledger access must be role-limited and audited. Reward balances must reconcile to the underlying ledger and funding budget.

Do not combine rewards with the trip payment ledger. A promotional credit, a driver payout, a passenger fare and a refund are different financial events.

## 12. Fairness monitoring and programme health

Monitor outcomes by service/city and operating context:
- Rating distribution and sample size.
- Review submission rate for drivers and passengers.
- Percentage of users with insufficient sample size.
- Rating disputes and reversal rate.
- Moderation response time and upheld appeals.
- Suspected collusion/retaliation flags and confirmed cases.
- Driver retention and net earnings, without using rating as a proxy for income.
- Passenger repeat use, cancellations and price affordability.
- Reward cost, redemption, fraud loss and incremental retention.
- Difference in outcomes for new users and part-time users.

Use aggregate, privacy-protective analysis. Do not infer protected traits or build sensitive profiles. Review any material disparity before using reputation in discovery or eligibility.

A good programme is not the one with the highest average star rating. It is the one with reliable trips, fair treatment, low abuse, transparent decisions and sustainable rewards.

## 13. User-facing explanations

Use plain language:
- “Only people on a completed trip can rate each other.”
- “You can submit one rating for this trip.”
- “Your review will be shared after both people submit or the review window closes.”
- “A rating is feedback, not a safety investigation.”
- “You can report an urgent safety concern at any time.”
- “A low rating alone does not automatically suspend an account.”
- “Rewards are subject to published rules and available funding.”
- “TIMOVO will never ask you to pay to buy a verified rating or trust badge.”

Do not claim a review is anonymous if authorized administrators can identify the reviewer. Do not claim that a moderation team has reviewed a report until a human reviewer has done so.

## 14. Acceptance tests

### Review eligibility and privacy
1. Passenger can rate only the assigned driver on their own completed booking.
2. Driver can rate only the passenger on their own completed booking.
3. Pending, cancelled and unrelated bookings cannot be rated.
4. A duplicate submission returns an idempotent already-submitted result.
5. A client cannot forge reviewer or reviewee IDs.
6. A review is not visible to the counterpart before the double-blind reveal condition.
7. Review reveal occurs after both submissions or server-enforced deadline.
8. Review comments are safely rendered and private data is not exposed.
9. A user can report a review without deleting the original evidence.
10. A moderation decision and appeal are recorded in append-only history.

### Fairness and reputation
11. New users are not shown a misleading low-sample numeric badge.
12. Average rating always displays a count and verified-trip context.
13. A single low rating cannot trigger permanent account suspension.
14. A rating cannot override failed identity, document or vehicle verification.
15. A safety report does not lower reputation automatically or reveal the reporter.
16. Declining an offer does not reduce reputation.
17. New and part-time users retain a fair opportunity to receive bookings.
18. Any ranking experiment is explainable, audited and tested for disparate impact.

### Rewards and financial integrity
19. A reward is issued only for a published qualifying event.
20. Duplicate requests cannot duplicate a reward.
21. A reward has a traceable funding source and rule version.
22. A reward cannot be funded by an undisclosed driver deduction.
23. Cash rewards are not advertised before funds and payout tests are verified.
24. Reward reversals create compensating ledger entries.
25. Passenger credits cannot be mistaken for withdrawable cash.
26. Users can see reward conditions, history, expiry and dispute route.

## 15. Implementation sequence

### Phase 0 — policy and economics
- Approve review timing, public display rules and comment policy.
- Decide minimum sample display thresholds after testing.
- Define reward budget and funding source; if none exists, keep rewards non-financial.
- Complete privacy, consumer, transport, employment/contractor and tax review for launch jurisdictions.
- Do not change live ratings or reward balances.

### Phase 1 — review safety and fairness
- Design double-blind review visibility and server-enforced review window.
- Add safe idempotency and test all review authorization paths.
- Add comment moderation, report and appeal workflows.
- Preserve all existing reviews and their original timestamps.
- Do not retroactively hide or rewrite historical reviews without a documented migration and user communication plan.

### Phase 2 — reputation display
- Implement sample-aware average and count.
- Explain verified-trip context and new-user state.
- Keep safety eligibility separate from rating calculations.
- Add aggregate fairness monitoring with privacy safeguards.

### Phase 3 — recognition
- Launch non-cash recognition only after transparent eligibility rules and appeal process.
- Obtain consent before displaying badges or stories.
- Test that part-time and new users are not unfairly disadvantaged.

### Phase 4 — funded rewards
- Approve a reserved budget and written sponsor agreements where relevant.
- Implement append-only reward ledger and reconciliation.
- Test reversals, duplicate events, failed payouts and support disputes.
- Obtain explicit authorization before enabling real financial rewards or passenger credits.

### Phase 5 — staged rollout
- Test synthetic passenger and driver accounts on a restored staging database.
- Run collusion, retaliation, low-sample, poor-network and duplicate-request tests.
- Pilot with a limited cohort in one operationally ready city.
- Measure safety, fairness, affordability and economics before expanding.

## 16. No-go conditions

Do not launch public reputation or rewards features if:
- Reviews can be exposed before the published reveal condition.
- A single rating can automatically cause a permanent ban.
- Users cannot dispute fraudulent or policy-violating reviews.
- Reward eligibility is hidden or changes retroactively.
- A financial reward has no reserved funding source.
- Rewards can be duplicated or balances cannot be reconciled.
- A badge implies identity/vehicle verification that has not occurred.
- Ratings are used as a substitute for safety investigations.
- The programme pressures drivers to accept every trip or work while unsafe.
- Passenger credits reduce driver earnings without explicit, lawful and disclosed agreement.

## 17. Decisions requiring explicit approval

Before implementation, TIMOVO must decide:
- Review window length and double-blind reveal details.
- Whether public comments are displayed and the exact moderation standard.
- Numeric rating display thresholds and rounding.
- Whether a right of reply is enabled and its edit window.
- Whether ratings influence discovery at all; default is no punitive eligibility effect.
- Recognition level names and objective thresholds.
- Which non-cash benefits can actually be delivered.
- Whether a funded driver reward or passenger credit budget exists.
- Reward expiry, tax/accounting and local consumer rules.
- Pilot city and measurement period.

## 18. Final standard

TIMOVO should make good conduct visible and worthwhile without turning ratings into weapons. Drivers deserve recognition for safe, respectful, reliable work. Passengers deserve recognition for respectful, responsible use. Both deserve privacy, honest feedback, a chance to respond and protection from retaliation.

**Trust is earned through verified behaviour. Ratings are feedback, not verdicts. Rewards are funded, transparent and fair. Safety is never traded for a higher score.**

This document is a specification only. No code, database schema, user account, review, reward, payment or production deployment has been changed.
