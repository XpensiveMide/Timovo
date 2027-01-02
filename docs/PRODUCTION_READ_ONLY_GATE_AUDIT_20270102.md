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


## 7. Administrator SECURITY DEFINER and payout-access review

A second read-only review inspected the live definitions, execution grants and access predicates for administrator SECURITY DEFINER functions. It returned:

| Measure | Live result |
|---|---:|
| Public administrator SECURITY DEFINER functions | 30 |
| Executable by authenticated API role | 29 |
| Authenticated-executable functions with active-session, MFA and admin-membership checks | 29 |
| Executable by anonymous API role | 0 |
| Not executable by either anon or authenticated API roles | 1 |

The one function not executable by API users is `admin_set_driver_verification`; it is not an authenticated/anonymous RPC path. The review also inspected the payout preparation and transfer-claim definitions. Both ordinary trip-earnings payout preparation and cancellation-compensation payout preparation require an active TIMOVO session, administrator membership and MFA. Transfer claiming repeats those checks. Payout preparation additionally binds the transfer to the completed trip, accepted driver-submitted fare, consumed FairFare quote, exactly one successful Paystack payment, no refund, and active NGN recipient. The transfer claim revalidates the payout snapshot and original recipient identity.

The session helper checks that the JWT session ID belongs to the authenticated user in `auth.sessions`; malformed or missing session IDs fail closed. The internal current-driver-licence helper is not executable by anon or authenticated API roles.

These are catalogue/definition/grant checks, not authenticated adversarial penetration tests. No live transfer, refund, payout, identity record or admin action was created or changed.

A static regression extension was added to `scripts/check-driver-payout-safety.py` to keep compensation preparation and admin transfer-claim protections covered by CI. Its CI result is pending.

## 8. Current branch verification checkpoint

- The feature branch includes the booking-compliance and financial-security regression extensions described above; check the live branch head and PR checks before any release decision.
- PR #136 remains open, draft and unmerged.
- At the time of the audit refresh, Cloudflare Pages checks were in progress and the broader regression and Android/iOS compatibility checks were queued.
- Production migration history remains unchanged at `20261223065554`; no migration, deployment, merge or production data mutation was performed.


## 9. Financial direct-read session gap and branch correction

The live production policy catalogue shows the driver-owned payout-recipient SELECT policy currently checks ownership but does not itself require a still-active TIMOVO session. Production has not yet received the later forward migration that closes this gap. Other inspected financial tables (payout ledger, payout transfers, payment disputes, cancellation compensation and refund requests) must also be considered together because direct SELECT grants are RLS-governed, not revoked table-wide.

The feature branch already contains `supabase/migrations/20261231004000_require_active_sessions_for_financial_direct_reads.sql`. It replaces the direct-read policies for payout ledger, transfers, payout recipients, driver payment disputes, cancellation compensation and passenger refund requests with active-session checks; admin branches additionally require admin membership and MFA. The existing PostgreSQL RLS integration fixture includes this migration and explicitly attempts reads with revoked driver/admin sessions. A new static payout-safety assertion now checks that the forward migration covers all six financial tables and retains the session predicate.

**Release implication:** this branch migration is a required security correction, not a claim about current production. Do not treat production payout-recipient reads as session-revocation protected until the migration is separately validated and an approved production release applies it. Production remains read-only during this work.


## 10. Driver identity, vehicle-document and storage-access review

A further read-only production review inspected the live RLS policies, storage policies/buckets, constraints and review functions for driver identity documents, vehicle documents, driver records and registered vehicles.

Confirmed controls:

- Both `driver-documents` and `vehicle-documents` storage buckets are private, with a 10 MiB object limit and an allowlist of PDF/JPEG/PNG/HEIC/HEIF MIME types.
- The driver-document and vehicle-document tables have restrictive active-session policies. The `drivers`, `vehicles` and `storage.objects` resources also have restrictive active-session policies; these are not merely permissive policies that can be bypassed by another permissive grant.
- Driver document storage reads are limited to the owning driver's folder or an administrator with MFA and an active session. Vehicle-document reads use the same owner/admin-MFA boundary. Upload and deletion rules restrict drivers to their own registered records and prevent deleting a document already recorded for review.
- Document object paths are constrained to the owning driver; vehicle document paths are constrained to both the owning driver and vehicle. The metadata rows use unique object paths and foreign keys that prevent deleting the owning driver/vehicle while verification records remain.
- Driver identity and licence review is serialized with row locks, only the latest submitted document can be approved, and expiry is checked using the Africa/Lagos date. Driver approval requires the latest identity document and a current approved licence.
- Vehicle-document review is serialized and tied to the driver's own vehicle. Insurance and roadworthiness approval require a future expiry date; expired or missing private objects cannot be approved. Rejection of critical vehicle documents prevents an active-trip interruption and withdraws availability/vehicle approval as appropriate.
- Driver application, driver-document and vehicle-document admin RPCs require an active session, administrator membership and MFA. They are not executable by anon.

No identity files, licence numbers, plate numbers, names or other personal document contents were retrieved. No driver, vehicle, document or storage record was changed.

This was a catalogue/definition/RLS review, not an authenticated adversarial test of signed URL expiry, upload MIME spoofing, file-content validation or cross-account access. Those runtime checks remain part of isolated staging acceptance. No new production security gap was confirmed in the inspected driver identity/vehicle document access controls.


## 11. Verification-document rejection reason enforcement

The driver and vehicle review UI already asks administrators for a 5–500 character rejection reason. The live database review showed that the document-review RPC/trigger boundary did not consistently enforce that requirement itself; a caller bypassing the UI could attempt a rejection with an empty note.

The feature branch now adds:

- `supabase/migrations/20270102000200_require_reasons_for_verification_document_rejection.sql`
- The migration installs a private trigger guard on both driver and vehicle verification-document tables.
- A rejection transition fails closed unless the trimmed reason contains 5–500 characters. The guard applies to direct table updates as well as the review RPC path.
- `supabase/tests/vehicle_document_review_setup.sql` applies the exact migration in the PostgreSQL fixture.
- `supabase/tests/vehicle_document_review_test.sql` checks missing and too-short rejection reasons are rejected for both driver and vehicle documents, while a valid reason succeeds.
- The vehicle-document review workflow path filter and the feature-branch custom schema replay now include the new migration.

The change is branch-only. The PostgreSQL fixture, custom schema replay and broader PR checks are queued/pending on the current code head; no production migration or data change was made.

## 12. Driver online, nearby discovery and dispatch-notification compliance review

A further read-only comparison inspected the live production trigger catalogue and the definitions of customer_find_nearby_drivers, notify_dispatch_ready_drivers_of_new_booking, and the service-area guards.

Live production protections that are present:
- First driver assignment is guarded by private.timovo_guard_booking_assignment_service_area(), which maps Ride/car to car_ride and Express/motorcycle to motorcycle_parcel and rejects unsupported combinations or uncleared city/service modes.
- Driver-offer insertion is guarded by private.timovo_guard_driver_offer_service_area(), which independently applies the same city/service-mode approval requirement.
- Existing nearby-driver filtering already checks approved driver status, current licence, approved/current vehicle documents, recent valid location, operating city/state, no active trip, and an active service-city directory entry.

Live production gaps confirmed:
- The drivers table has no trigger that revalidates service-mode compliance when a driver switches is_available to true or changes operating city/state while online. The existing driver status/document protections are not a substitute for the city + service-mode legal approval check.
- customer_find_nearby_drivers filters by active directory city but does not call private.timovo_service_area_dispatch_approved. It can therefore expose nearby driver/vehicle presence in a city/service mode whose compliance evidence has not been approved.
- notify_dispatch_ready_drivers_of_new_booking similarly checks active city, driver/vehicle approval and current presence but does not independently require the matching city/service-mode compliance predicate before notifying drivers.

The branch contains forward fixes:
- 20261230160000_gate_driver_online_status_on_service_compliance.sql blocks online activation unless at least one approved, document-current car or motorcycle is eligible for a cleared matching service mode.
- 20261230170000_gate_driver_discovery_and_notifications_on_service_compliance.sql adds the service-mode compliance predicate to nearby discovery and booking notifications and limits discovery to the currently supported car/motorcycle modes.
- 20270101001100_revalidate_online_driver_when_operating_area_changes.sql rechecks the gate when an already-online driver's city/state changes.
- Related pending-booking visibility, passenger offer-summary and service-revocation migrations provide additional downstream controls.

The live offer and first-assignment service-area guards are already present; this review does not classify those two enforcement points as absent. The branch changes add defence in depth and close the earlier online/discovery/notification gap.

**Release implication:** do not activate driver online status, nearby-driver discovery or dispatch notifications for any uncleared city/service mode in production. The forward migrations remain branch-only pending full isolated replay, regression acceptance and explicit production-release approval. The production database and site were not changed. This was a catalogue/definition review, not an authenticated adversarial dispatch test.
## 13. Driver live-presence write integrity

The live driver_presence table has RLS enabled. Its authenticated write policy requires the row's driver_id to equal auth.uid(), and requires the corresponding driver account to be approved and is_available=true. A separate restrictive policy requires an active TIMOVO auth session for every operation.

The live trigger set_driver_presence_updated_at() overwrites updated_at with the database clock on every write, preventing a client from making stale coordinates appear newly refreshed by supplying an old or future timestamp. Table constraints bound latitude to -90..90, longitude to -180..180, accuracy to 0..10,000 metres and heading to [0,360). The primary key allows only one current presence row per driver.

No presence rows were read or changed. These controls reduce client-side timestamp and ownership spoofing, but they do not prove that a device's reported GPS coordinates reflect its physical location; location-integrity and device-level anti-spoofing remain runtime/staging concerns.
## 14. Paystack webhook duplicate-delivery and event identity review

The current branch webhook handler verifies the raw-body signature, rejects oversized bodies, verifies transfer/payment state against Paystack, checks provider amount/currency/reference/recipient/domain, uses guarded database reconciliation RPCs, and uses compare-and-set for refund transitions. These are meaningful protections, but there is no durable webhook receipt/inbox that records a unique processing key and completion state before acknowledging the delivery.

Paystack's current webhook documentation describes the delivered payload as top-level event + data; it does not document a unique event ID in the webhook body. The separate Webhook Events API exposes a Paystack-side _id for lookup/resend, but that API identifier is not part of the documented delivered payload. Therefore, do not build deduplication around an assumed webhook event.id.

Recommended durable idempotency identity is environment + event name + the event's underlying resource identity: transaction reference for charge events, transfer reference for transfer events, and provider refund ID/reference (with a carefully bounded transaction-reference + amount fallback only when the refund ID is absent) for refund events. Store a canonical payload digest so a duplicate key with conflicting content is rejected rather than silently treated as the same event.

Next engineering step is a durable, service-role-only inbox with unique keys, processing leases, retryable failure state and completion records. The receipt claim and reconciliation path must remain safe if a worker crashes after a database side effect but before marking the receipt complete; existing payment/transfer RPCs and refund compare-and-set behavior must be proven idempotent under that recovery. No production webhook, secrets, database or Paystack settings were changed. No event was replayed and no money was moved.
## 15. Durable Paystack webhook receipt inbox added on the feature branch

Added migration 20270102000200_paystack_webhook_receipt_inbox.sql and PostgreSQL regression fixture paystack_webhook_receipt_inbox_test.sql. The private receipt table stores environment-scoped resource identity, canonical raw-body SHA-256 digest, processing/completed/failed state, attempt count, lease expiry, lease token, completion timestamp and bounded last-error text. Direct table privileges are revoked; only service-role-only SECURITY DEFINER RPCs can claim, complete or fail a receipt.

Claiming is atomic. A matching completed event is acknowledged without repeating its handler. A matching event with an active lease is returned as busy for provider retry. Failed events and expired processing leases can be reclaimed with a fresh lease token. A stale worker cannot complete or fail a receipt after another worker has taken over. A different digest or resource identity for the same idempotency key is rejected rather than silently treated as a duplicate.

The Paystack Edge Function now computes a SHA-256 digest of the verified raw body and claims a receipt before charge, refund or transfer side effects. It marks successful handling complete; non-2xx outcomes are marked failed for retry. If a side effect succeeds but receipt completion fails, the function returns 503 so Paystack retries; underlying payment, refund and transfer reconciliation must remain independently idempotent for this crash window.

Idempotency keys include test/live environment and event name. Charge and transfer events use their provider reference. Refund events prefer Paystack refund ID/reference. When a refund payload omits those fields, the fallback includes transaction reference, amount and exact payload digest; this intentionally avoids conflating two same-amount refunds but cannot deduplicate semantically identical refunds whose payload bytes differ. Such ID-less events should be monitored and reconciled against Paystack's refund history.

CI now type-checks the webhook handler, runs identity/signature helper tests and applies the receipt migration plus claim/concurrency/retry/lease/grant SQL tests to a disposable PostgreSQL database. These checks have been wired but are not considered passed until the latest commit's CI results complete. The migration has not been applied to production; no Paystack secret, webhook endpoint, payment, payout or production data was changed.
## 16. Passenger/driver trip lifecycle, pickup verification and trip sharing

Read-only production inspection of booking/offer RLS, trip transition RPCs, pickup-code storage and trip-share tokens found the following protections:

- Bookings and driver_offers have RLS enabled and active-session restrictive policies. Authenticated clients do not have direct table INSERT or UPDATE privileges; booking creation, offers, cancellation and status transitions are routed through controlled RPCs.
- Accepted booking assignment locks the assigned driver, vehicle and agreed fare. First assignment checks city/service-mode approval; accepted bookings require a current driver licence and an approved vehicle with current documents.
- driver_update_trip_status enforces the sequence accepted -> arrived -> in_progress -> completed, checks the assigned driver and active session, and revalidates the driver's approval/licence and assigned vehicle documents before starting the trip. A six-digit pickup code is required to start; five incorrect attempts trigger a 15-minute lock.
- Pickup codes are stored in a private RLS-enabled table with no direct policies or table SELECT grants to anon, authenticated or service_role. The passenger retrieval RPC checks ownership, active session, arrived status, current driver licence and current approved vehicle documents before revealing the code.
- Trip sharing uses a 32-byte random bearer token; only its SHA-256 hash is stored. Creation is restricted to the passenger's active assigned trip, duration is bounded to 15-120 minutes, creation is limited to 20 links per customer per day, and prior active links are revoked on replacement. The public token lookup only returns active-trip data and only returns driver coordinates when the location is recent; completion/cancellation deletes the token record, and the passenger can revoke it.
- Trip reviews and safety reports require an active session and booking participation. Review and safety-report reads are owner-scoped; admin reads require MFA. Safety-report submission has a five-per-hour per-user limit.

No direct-write or pickup-code table exposure was found in the inspected grants and RLS catalogue. Public trip sharing is intentionally bearer-token access, so anyone possessing the unexpired link can view the limited trip status/location data until expiry, revocation or trip completion. This is a design trade-off, not a private-account-only view.

**Verification limitation:** this is a production catalogue/function-definition review, not an authenticated adversarial test of token guessing, revoked sessions, race conditions, location spoofing or real device behavior. Existing CI trip-lifecycle and pickup-code tests must complete on the latest branch before acceptance. Production was not modified.
## 17. Production gap: service approval is not rechecked at the final trip-start boundary

Confirmed against the live database after the trip-lifecycle review: production has no trigger named timovo_guard_trip_start_service_area and to_regprocedure('private.timovo_guard_trip_start_service_area()') returns null. Production migration history ends at 20261223065554, so migration 20261229200000_require_current_service_area_compliance_before_trip_start.sql has not been applied there.

The branch migration installs a BEFORE UPDATE trigger on bookings for the exact arrived -> in_progress transition. It maps Ride/car to car_ride and Express/motorcycle to motorcycle_parcel, then rejects the transition unless the current city/service approval is still valid. The existing branch integration fixture explicitly revokes city evidence after arrival, asserts the start is blocked without changing booking state, then restores approval and verifies the trip can start.

**Release implication:** production currently checks compliance at first assignment but does not have this separate final-boundary recheck. A previously assigned booking could therefore reach trip start after the city's service approval has been withdrawn. Treat this as a release-blocking gap. The forward migration and test are already in the feature branch, but remain unapplied to production pending isolated regression success and explicit release approval. No production change was made.