# TIMOVO operational readiness snapshot — 23 December 2026

**Decision: NO-GO for public launch.** This read-only snapshot supersedes the older 11 December 2026 counts below. It records the latest verified hosted-system and regulatory-readiness review available in the repository; it is not a live query performed today. Refresh the hosted data and obtain current written regulatory confirmations before any launch decision.

No production records, service-area flags, migrations, secrets, payment settings or deployments were changed to prepare this report.

## Service-area directory is not dispatch approval

- Nigeria directory: 37 state/FCT entries (36 states plus FCT), with 233 towns listed.
- 31 town entries were marked active in the directory.
- A 23 December dispatch-readiness audit returned **false for every active town for both car rides and motorcycle parcels**: 62 blocked town/service combinations, zero approved.
- The readiness audit found all eight required compliance evidence categories missing for each sampled town/service combination.

An active directory flag is for discovery/recruitment and does not mean drivers are available, a service can dispatch, or the location is legally approved. Do not market the 31 towns as live operational coverage.

## Latest verified driver, vehicle and marketplace snapshot

| Measure | Verified result (23 Dec 2026) |
|---|---:|
| Driver applicants | 1 |
| Approved drivers | 0 |
| Pending drivers | 1 |
| Registered vehicles | 1 |
| Approved vehicles | 0 |
| Fresh verified FairFare fuel records | 0 |
| Active confirmed NGN payout recipients | 0 |
| Completed trips | 0 |
| Bookings | 1 cancelled |
| Support cases | 0 |
| Service-area compliance reviews | 0 |
| Compliance audit events | 0 |

These counts do not prove current availability after 23 December. Re-query before relying on them.

## Operational decision

**Do not open public passenger bookings or parcel dispatch.** There are no approved drivers or vehicles in the recorded snapshot, no completed trips, and no town/service combination passed dispatch readiness. A pending booking or an active directory entry is not evidence that a trip can be safely accepted or fulfilled.

## Required gates before a controlled pilot

### Car ride-hailing — separately for each town

1. Obtain written confirmation of platform/operator, driver and vehicle permit requirements.
2. Record applicable permits and insurance/liability evidence in the service-area compliance register.
3. Recruit drivers and verify identity, current driving licence, required background/safety checks and account status.
4. Approve the actual linked vehicle after registration, inspection/roadworthiness and insurance checks.
5. Confirm driver sign-in, online availability, eligible request discovery, driver-set fare offers, passenger selection and assignment.
6. Test the full trip lifecycle, pickup PIN, location sharing, cancellation, payment, refund, payout reconciliation, support and incident escalation with synthetic accounts.
7. Confirm a staffed support channel and trained operational coverage before accepting real trips.

### Motorcycle parcel delivery — separately for each town

Parcel delivery remains a core TIMOVO service, not an optional afterthought. However, no parcel dispatch may be enabled until the company has written confirmation of the applicable NIPOST CLRD licence category and territorial scope, state/FCT rider permits, motorcycle-specific insurance and goods-in-transit/liability cover, approved riders and motorcycles, prohibited-items controls, recipient PIN handover, proof of delivery, failed-delivery/claims handling and staffed support.

The published NIPOST CLRD position says third-party courier/logistics operators require the appropriate licence regardless of transport mode. Do not assume the Special SME category covers a paid third-party parcel marketplace. Obtain CLRD's written determination before budgeting, applying or operating.

## First-wave sequence

1. Ado-Ekiti, Ekiti — first controlled car-ride pilot candidate.
2. Akure, Ondo — second, subject to written state requirements.
3. Abuja, FCT — later, after FCT operator/driver/vehicle requirements.
4. Lagos — later, after applicable e-hailing, driver-training and vehicle permit requirements.

Preparation may proceed in parallel, but activation is sequential and service-specific. Ekiti approvals do not transfer to Ondo, Lagos or FCT. Car rides and motorcycle parcels require separate sign-offs.

## Release rule

- Keep every service-area dispatch gate closed until evidence is recorded and independently checked.
- Keep Paystack in test mode until payment, refund, payout and reconciliation tests pass and live mode is explicitly authorised.
- Keep rewards, incentives, automated anomaly actions and other optional programmes inactive until their funding, privacy, safety and operational controls are verified.
- Keep the production encrypted-backup approval gate disabled until Auth recovery and a full isolated Supabase restore are proven.
- Do not claim disaster recovery, legal approval, live coverage or launch readiness from static code tests alone.

## Historical snapshot — 11 December 2026

The older read-only snapshot recorded one approved driver, no approved driver marked available, and one registered vehicle. Those counts are superseded by the 23 December review above and must not be used for current launch decisions.

## Source documents in this repository

- `docs/market-research-launch-readiness-2026-12-23.md` — market and regulatory research plus 23 December live readiness snapshot.
- `docs/FIRST_WAVE_MARKET_ACTIVATION_CHECKLIST.md` — market-by-market compliance evidence checklist.
- `docs/ENCRYPTED_BACKUP_RUNBOOK.md` — recovery status and production backup fail-closed requirements.
- `docs/PAYMENTS_REFUNDS_TEST_AND_RELEASE_PLAN.md` — payment/refund release requirements.
