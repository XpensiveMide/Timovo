# TIMOVO operational readiness snapshot — 27 December 2026

Read-only review of the hosted TIMOVO project and its connected launch-readiness evidence. No production records, secrets, service-area approvals, migrations or deployments were changed during this review.

## Live project snapshot

| Area | Current production evidence |
|---|---:|
| Active service-city directory entries | 31 across 25 states |
| Service-area compliance approvals | 0 |
| Registered drivers | 1 |
| Approved drivers | 0 |
| Registered vehicles | 1 |
| Approved vehicles | 0 |
| Driver verification documents | 0 |
| Vehicle verification documents | 0 |
| Bookings | 1, cancelled |
| Driver offers | 0 |
| Driver location rows | 0 |
| Trip updates / completed trips | 0 / 0 |
| Payment attempts / refund requests | 0 / 0 |
| Payout recipients / transfers / ledger rows | 0 / 0 / 0 |
| Express parcel bookings / parcel evidence / claims | 0 / 0 / 0 |
| Support cases / privacy requests | 0 / 0 |
| Confirmed accounts / profiles | 2 / 2 |

An active city-directory flag is not an operating approval. The live service-area compliance register has no rows, so no city/service mode is approved for dispatch. A draft code change now checks those approvals before accepting a booking, but that change is not deployed to production.

## Operational decision

**Not ready for public launch.** There are no approved drivers or vehicles, no submitted verification documents, no service-area approvals, no completed trips, no payment or payout history, and no demonstrated live support operation.

The current production data must not be described as a successful pilot. No one should mark the existing driver or vehicle approved without reviewing the real evidence.

## Recommended launch sequence

1. **Passenger rides first, one state at a time.** Ado-Ekiti is the first controlled pilot in the current market checklist; Akure is second, after separate Ondo approvals.
2. Obtain written confirmation of the platform/operator permit and commercial vehicle requirements from the relevant state transport authorities. Ekiti approvals do not transfer to Ondo.
3. Complete all eight service-area checks for the exact city and service mode: legal authority, local permits, insurance/liability, driver verification, vehicle roadworthiness, safety plan, emergency response and customer support.
4. Recruit and verify a small real driver pool. Require identity, valid licence, vehicle ownership/authority, registration, insurance, inspection and current roadworthiness evidence.
5. Test the full journey with test accounts: customer request, eligible driver offer, passenger acceptance, pickup verification, trip start, completion, cancellation, support escalation and payment/refund.
6. Activate one city only after the service-area register, driver supply, support coverage and test evidence are signed off. Expand only after the first city is stable.

## Courier / motorcycle parcel decision

CLRD replied in writing on 23 December 2026. For the proposed four-market scope (Ekiti, Ondo, Lagos and the FCT), CLRD says TIMOVO requires a National courier licence. Its response lists ₦10 million minimum share capital, facilities in at least six states across the six geopolitical zones, goods-in-transit insurance and applicable bond requirements, plus a ₦3 million National licence fee and ₦20,000 application fee.

CLRD says software development and preliminary recruitment may continue before approval, but paid delivery operations and accepting parcels for delivery may not begin. Passenger ride-hailing is regulated separately by state/FCT transport authorities.

**Recommendation:** keep paid third-party parcel delivery disabled. Given the current no-budget position, do not start the paid National licence application. Obtain written clarification on whether an Ekiti-only parcel pilot could qualify for a State licence before revisiting the plan. The CLRD email is guidance, not a licence.

## Legal documents and consent

- `terms.html` still states that the operator's full legal name, registered address and formal contact details must be confirmed before commercial launch.
- `privacy.html` still identifies itself as an initial draft and says the data-controller identity and formal privacy contact are not confirmed.
- The Privacy Notice is version `timovo-privacy-2026-12-23`, while the two existing account-consent records still reference `timovo-privacy-2026-12-14`. A draft fix is being prepared to align signup, the database consent RPC and an existing-account re-consent gate. No consent rows have been changed.
- Obtain legal review of the Terms, Privacy Notice, data-retention schedule, location-sharing disclosures, provider agreements and complaints process before public launch.

## Safety, support and incident operations

The support-case and privacy-request tables exist, but there are currently no live support cases or privacy requests. The Terms currently direct users to in-app support; a real staffed contact route, escalation owner, incident response process and tested response coverage must be established before paid trips begin. Do not promise 24/7 emergency response unless it is actually staffed and tested.

## Payments and payouts

The production project currently has no payment attempts, refund requests, payout recipients, transfers or payout-ledger rows. Payment/refund and payout protections have passed isolated code/SQL regression checks in draft review branches, but no real Paystack transaction or payout has been performed. Keep live payments and payouts locked until test-mode end-to-end checks, reconciliation and an explicit release review are complete.

## Security and recovery

- Supabase health checks reported no health issues or critical security findings in this review.
- All 29 administrator SECURITY DEFINER RPCs exposed to authenticated users were checked for active-session, administrator-membership and MFA guards.
- The public trip-share RPC is intentionally token-based; it hashes the token, checks expiry/revocation and limits returned data to an active trip.
- Leaked-password protection is currently disabled. Enable it if the project's plan supports it; do not purchase an upgrade without a budget decision.
- The encrypted backup runbook still records backup export/restore as an unresolved operational task. A successful restore drill has not been verified. Do not claim disaster recovery is proven until a backup is restored into an isolated environment and checked.
- Performance advisor warnings include unindexed foreign keys and RLS init-plan opportunities. These are optimization tasks for the next scale stage, not reasons to enable public dispatch now.

## Change-control rule

All current launch-readiness changes remain in review branches/draft PRs. Do not merge, apply production migrations, deploy Edge Functions, change live Paystack mode, approve drivers/vehicles, or mark a city ready without a separate release review and explicit authorization.
