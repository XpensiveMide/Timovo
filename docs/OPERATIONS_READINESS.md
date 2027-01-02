# TIMOVO operational readiness snapshot — 29 December 2026

Read-only aggregate counts from the connected hosted TIMOVO database. Refresh before making launch decisions. This is not a promise of current availability. No production records or settings were changed.

## Nigeria service-area directory

- 37 state/FCT entries represented (36 states plus the Federal Capital Territory).
- 233 towns listed in the directory.
- 31 towns are marked active across 25 state/FCT entries.
- 8 active towns are within the intended initial four-market scope: Ekiti (3), Ondo (3), Lagos (1), and Abuja/FCT (1).
- 23 other active towns are outside the initial four-market scope and need an explicit operations-scope decision before launch.
- **Service-area compliance records: 0.** No city/service-mode pair has recorded approval evidence in the compliance register.

An active town flag is not sufficient to dispatch a trip. Dispatch and trip-start controls require a current, approved compliance snapshot for the exact city and service mode. With zero compliance records, the intended launch services remain blocked by the database compliance gate. Do not mark any compliance item approved without genuine supporting evidence and authorised review.

## Driver and vehicle counts

- Registered driver records: 1.
- Approved driver records: 0.
- Approved drivers currently marked available: 0.
- Registered vehicle records: 1.
- Approved vehicles: 0.

## Operational decision

**NO-GO for public passenger launch.** There is no approved driver, no approved vehicle, and no service-area compliance evidence. A town's active flag does not mean a driver is online, that a trip can dispatch, or that the area has been legally and operationally cleared.

Before opening any market:
1. Recruit and onboard a reliable driver pool in the approved first-market cities.
2. Verify each driver's identity and current licence, and each vehicle's registration, insurance and roadworthiness documents.
3. Complete the required local legal/permit, insurance-liability, driver-verification, roadworthiness, safety-plan, emergency-response and customer-support evidence for each city and service mode.
4. Test sign-in, online activation, eligible request visibility, driver fare offers, passenger acceptance, payment, trip completion, cancellation, refunds, payout and incident escalation using controlled test accounts.
5. Confirm support coverage, emergency response and real-world driver supply before enabling a city/service combination.

Keep nationwide driver recruitment open where appropriate, but do not describe nationwide directory entries or active flags as live ride coverage. Initial operational scope remains Ekiti, Ondo, Lagos and Abuja/FCT, subject to city/service compliance approval. Motorcycle parcel delivery requires its own legal, insurance, rider and delivery-evidence clearance.

## Separate development-to-production migration blocker

The hosted Supabase migration registry and repository migration history are not yet reconciled. Several branch safety and financial controls are absent from the hosted schema. Do not apply migrations to production until the migration mapping, schema-only baseline and isolated Supabase integration tests are complete and explicitly approved.

No production data, service-area flags, migrations, Auth settings, payment-provider actions or deployments were changed during this review.

## Business registration

As last reported on 25 December 2026, the CAC name reservation had been approved and the fee paid, but the company registration approval and CAC certificate were still pending. Do not represent TIMOVO as fully incorporated or begin regulated operations on the assumption that the certificate has been issued. Refresh this status against the actual CAC certificate before launch.
