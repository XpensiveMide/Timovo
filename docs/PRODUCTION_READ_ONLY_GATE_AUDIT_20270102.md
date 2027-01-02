# TIMOVO production read-only launch-gate audit — 2 January 2027

This record captures read-only checks against the connected TIMOVO Supabase project. No SQL writes, migrations, data changes, Edge Function deployments, production site deployments, or PR merges were performed.

## 1. Live database snapshot

The read-only aggregate query returned:

| Measure | Live count |
|---|---:|
| Approved drivers | 0 |
| Approved vehicles | 0 |
| Service-area compliance records | 0 |
| Driver-presence records | 0 |
| Bookings | 1 |

These are production database counts, not synthetic staging fixtures. No personal booking or account data was retrieved.

## 2. Active service-city directory entries

The production `service_cities` directory currently marks these cities active:

- Ekiti: Ado-Ekiti, Igbara-Odo, Oye-Ekiti.
- Federal Capital Territory: Abuja.
- Lagos: Lagos.
- Ondo: Akure, Odigbo, Okitipupa.

Other listed towns in those jurisdictions were inactive in the read-only result.

**Important distinction:** `service_cities.is_active` is a location-directory flag. It is not evidence of a transport permit, courier licence, insurance, safety approval or city/service operational clearance. The production query found zero `service_area_compliance` records, so no service in these four initial markets should be treated as approved.

## 3. Migration drift / release separation

The connected production database's recorded migration history ended at version `20261223065554` (`improve_scheduled_reminder_reliability`) at the time of this check. The feature branch contains later migrations, including the 2027 dispatch, compliance and operating-area safeguards.

Do not infer that branch migrations are installed in production. No branch migration was applied to production during this audit.

## 4. Booking creation gap found and branch fix

The existing service-compliance migration deliberately enforced approvals at driver-offer creation and first driver assignment, while allowing a passenger request to be recorded before dispatch. That could leave an unserviceable pending request in a city with an active directory flag but no completed compliance evidence.

To make the four-market launch gate apply earlier, the feature branch now adds:

- `supabase/migrations/20270102000100_block_booking_creation_without_service_compliance.sql`
- `supabase/tests/booking_creation_service_compliance_test.sql`
- `scripts/test_booking_creation_service_compliance.mjs`

The new database trigger rejects new pending car-ride and motorcycle-parcel bookings unless the exact city/service-mode compliance helper returns approved. Unsupported service/vehicle combinations are rejected too. Existing offer and assignment gates remain as independent protections.

The PostgreSQL fixture covers:
1. An uncleared Ado-Ekiti car booking is rejected.
2. An uncleared Lagos motorcycle parcel booking is rejected.
3. Explicitly approved test fixtures allow the matching car and parcel booking.
4. An unsupported service/vehicle combination is rejected.

The migration and tests are branch-only. They have not been applied to production, and the PostgreSQL fixture is awaiting its CI run.

## 5. Staging and end-to-end limitations

The Supabase project list currently shows the TIMOVO project and its default non-persistent preview branch only; no separately provisioned hosted staging project was confirmed. Creating a separate Supabase branch/project can incur cost, so do not create one without resolving the cost and obtaining approval.

The connected production project must not be used for synthetic passenger/driver/admin end-to-end tests. The hosted authenticated journey remains unverified until an isolated staging environment exists.

## 6. Release decision

**NO-GO for public passenger or parcel operations.**

- Keep Ekiti, Lagos, Ondo and Abuja gated.
- Keep passenger booking and motorcycle parcel dispatch disabled in any city/service mode without documented approvals.
- Keep the new booking-creation trigger branch-only until CI and isolated staging verification pass and production deployment is explicitly approved.
- Do not merge PR #136 or deploy branch migrations to production without explicit approval.
