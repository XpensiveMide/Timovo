# TIMOVO driver pilot acceptance — Area 2

Status: NOT RUN with real drivers. Use approved isolated test environment for software checks. Do not store real identity documents in GitHub, chat, screenshots or test fixtures.

## Scope
Ado-Ekiti passenger cars only, after applicable operating and insurance requirements are independently confirmed. Target approximately five drivers; target is not evidence of approval. Parcel, motorcycles, unapproved cities and live payouts remain closed.

## Driver onboarding
For each candidate, assign a non-identifying pilot ID and record PASS/FAIL/BLOCKED, reviewer, UTC date, expiry date and evidence reference in an authorized private system.

- [ ] Driver identity and age checked against original or authorized verification source.
- [ ] Applicable driver's licence category, validity and identity match independently checked.
- [ ] Vehicle registration, ownership or authorized use, and driver assignment verified.
- [ ] Required insurance and applicable commercial/operating permits verified against issuing authority or authorized source.
- [ ] Roadworthiness and required current vehicle documents verified; expired, missing, superseded or pending documents block dispatch.
- [ ] Vehicle plate, type, colour and passenger-visible identity checked against actual vehicle.
- [ ] Driver consent, privacy notice, conduct rules, emergency process and support contact acknowledged.
- [ ] Reviewer is authorized; second reviewer verifies high-risk decisions. Record reason and audit reference.
- [ ] Driver account cannot access another driver's bookings, documents or payout ledger.
- [ ] Driver can go online only after all applicable approvals and service-area gates pass; revocation/expiry blocks new dispatch.

## FairFare evidence
- [ ] Verify source, timestamp, location and fuel type; record redacted evidence and freshness.
- [ ] Record driver cost assumptions, vehicle access type and any applicable access costs; validate units and non-negative finite amounts.
- [ ] Verify passenger fare and driver earnings calculation independently; no negative earnings, unexplained rounding or hidden fee.
- [ ] Confirm pricing behavior for cancellation, no-show, waiting and tolls against approved policy.
- [ ] Verify stale or missing evidence blocks readiness; do not invent market prices or treat HTTPS alone as proof of source reliability.
- [ ] Admin pricing and payout-ledger access requires MFA and active session; driver sees only own records.

## Pilot acceptance
- [ ] Synthetic onboarding rejection, approval, expiry and revocation scenarios pass in isolation.
- [ ] Each actual driver and vehicle passes all applicable checks; no dispatch on incomplete records.
- [ ] Driver can accept, decline and complete a synthetic car booking; duplicate acceptance prevented; passenger sees correct vehicle details.
- [ ] Driver support and incident escalation staffed and tested; record response and resolution ownership.
- [ ] Payout reconciliation demonstrated in test mode; live payouts remain separately locked.
- [ ] Independent sign-off lists approved pilot IDs, expiry monitoring owner, test commit and outstanding exceptions.

NO-GO for identity mismatch, expired licence/insurance/roadworthiness, unverified operating authority, unauthorized access, unsafe dispatch, unexplained fare or payout discrepancy. No exception may override legal or safety requirements.
