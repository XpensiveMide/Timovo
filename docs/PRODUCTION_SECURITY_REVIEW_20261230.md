# TIMOVO Production Security Review — 2026-12-30

## Scope and method

This review records read-only observations from the connected Supabase production project on 2026-12-30. No production SQL, policy, function, Auth setting, or payment operation was changed. Findings are not a substitute for staging validation.

## Confirmed direct-table policy observations

The following policies were returned by `pg_policies`:

| Table | Policy | Observed predicate / concern |
|---|---|---|
| `driver_cancellation_compensations` | `driver_reads_own_cancellation_compensation` | `driver_id = auth.uid()`; no active-session predicate in this policy |
| `driver_payment_disputes` | `driver_read_own_payment_disputes` | ownership predicate only |
| `driver_payout_ledger` | `driver_reads_own_payout_ledger` | ownership predicate only |
| `driver_payout_ledger` | `admin_reads_payout_ledger` | admin membership predicate; no MFA or active-session predicate in this policy |
| `driver_payout_recipients` | `driver_reads_own_payout_recipient` | ownership predicate only |
| `driver_payout_transfers` | `driver_reads_own_payout_transfers` | ownership predicate only |

The refund table has a restrictive active-session policy for ALL commands, and a permissive SELECT policy for passenger ownership or administrator membership plus AAL2. PostgreSQL combines permissive policies with OR and restrictive policies with AND; therefore the active-session restriction still applies to rows allowed by the SELECT policy. The effective policy set must be evaluated as a whole, not by reading either policy alone.

## Function and Auth linter observations

The Supabase security linter reported:
- One anonymous-executable SECURITY DEFINER function: `public.get_public_trip_share(text)`.
- 80 SECURITY DEFINER functions executable by the authenticated role.
- Leaked-password protection disabled.

These are review findings, not proof that every function is exploitable. SECURITY DEFINER RPCs may be intentionally exposed when their bodies enforce authorization. Review each function's body, caller requirements, search_path, grants, and data returned before changing EXECUTE privileges.

The inspected `get_public_trip_share(text)` implementation requires a 64-character lowercase hexadecimal token, hashes it, checks expiry/revocation and active trip status, and returns trip details plus only recent driver location. Anonymous access may be an intentional passenger-approved share-link feature. Preserve this feature unless a separate abuse/privacy review demonstrates a defect; consider rate limiting, token entropy/lifecycle, minimal response fields, and monitoring.

The inspected admin payout-claim and refund functions enforce an active TIMOVO session, admin membership, and AAL2 before sensitive actions. Do not revoke authenticated execution indiscriminately: the application may depend on these guarded RPCs.

## Remediation sequence

1. In a disposable/staging Supabase database, apply the branch's active-session and MFA policy migrations for the affected financial tables.
2. Verify the helper `private.timovo_session_is_active()` exists, is correctly secured, and returns false for revoked/other-device sessions.
3. Test each table as: anonymous user, ordinary passenger, owning driver with active session, owning driver with revoked session, non-owning driver, admin at AAL1, admin at AAL2, and service role only where explicitly required.
4. Test both direct table access and the intended RPC paths. Confirm RLS policy composition and ensure no permissive policy bypasses required restrictions.
5. Review all 80 authenticated SECURITY DEFINER functions in batches, prioritizing payout, refund, compensation, admin, identity/document, and driver-availability operations. Confirm explicit authorization checks, fixed search_path, minimal grants, and safe return data.
6. Review public trip sharing as a deliberate public capability; test invalid, expired, revoked, reused, and valid tokens, plus location freshness and response minimization.
7. Enable leaked-password protection through the Auth configuration after checking rollout impact and communicating any sign-in consequences.
8. Run Supabase security/performance advisors and application integration tests in staging. Reconcile migration history and production schema before requesting approval for any production migration.

## Release gate

Do not enable real-money payouts/refunds or declare public launch readiness until staging proves the financial access controls, refund idempotency/reconciliation, payout recipient integrity, and session revocation behavior. Production changes require explicit approval and a reviewed rollback plan.

## Change record

Documentation-only addition to the TIMOVO development branch. No production resources were modified.


## Follow-up policy-to-migration reconciliation (2026-12-30)

A second read-only comparison was made between the four branch migrations and current production `pg_policies`.

- The branch contains migrations for payout-ledger, payout-transfer, dispute, and compensation reads.
- Production still shows the original ownership/admin predicates for these tables. The reviewed migrations have not taken effect in the inspected production schema.
- `driver_payout_recipients` also has a direct driver SELECT policy with only `driver_id = auth.uid()`. No corresponding recipient-policy migration was found among the four reviewed files. Add it to the migration plan.
- Production has no `admin_reads_payout_transfers` policy in the inspected result. Validate whether direct administrator reads are needed; if not, prefer the guarded admin RPC rather than adding another direct-read path.
- The refund table has a RESTRICTIVE active-session policy and a PERMISSIVE passenger/admin SELECT policy. PostgreSQL combines permissive policies with OR and restrictive policies with AND, so active-session validation remains required.

### Staging acceptance tests

For ledger, transfers, recipients, disputes, and compensation, prove owning-driver access with an active session, denial after session revocation, denial to other drivers and ordinary passengers, and administrator AAL1 denial/AAL2 access only where direct admin access is intentionally retained. Check that no other permissive policy restores access.

Do not apply these changes to production until staging tests pass, migration history is reconciled, and explicit production-change approval is obtained.


## Additional authenticated RPC body review — 2026-12-30

A targeted read-only review of current production definitions and effective EXECUTE grants identified the following:

- The sampled public SECURITY DEFINER RPCs use an empty or fixed search_path and are executable by authenticated; no PUBLIC or anon EXECUTE grant appeared for this batch, except the deliberate get_public_trip_share(text) anonymous share-link endpoint already documented above.
- Financial admin RPCs inspected (admin_decide_driver_cancellation_compensation, admin_list_driver_payment_disputes, admin_list_driver_payout_transfers, admin_list_trip_refund_requests, admin_prepare_cancellation_compensation_transfer, admin_prepare_trip_earnings_payout, and admin_review_driver_payment_dispute) check active TIMOVO session, admin membership, and AAL2 before privileged reads or writes. The payout-preparation function additionally reconciles completed booking, accepted driver offer, consumed server-issued FairFare quote, exactly one successful matching Paystack payment, no refund, active verified payout recipient, commission bounds, and driver earnings floor before creating a prepared transfer. Code inspection only; no payout was initiated.
- Driver payment-dispute intake and earnings-statement RPCs check active session and driver ownership. Passenger refund-request intake checks active session, passenger role/ownership, cancelled booking, and refundable successful payment, with a uniqueness exception path to prevent duplicate open requests.
- customer_find_nearby_drivers checks active session, customer profile role, valid coordinates/radius/category, current driver presence, approved driver/licence/vehicle documents, active service city, and excludes drivers on active trips. It returns rounded rather than exact GPS coordinates.
- driver_update_trip_status checks active session, assigned driver, legal state transitions, current driver licence and approved vehicle documents before starting a trip, and verifies the passenger pickup code with attempt locking.
- driver_update_parcel_delivery checks active session, approved driver, assigned express motorcycle booking, legal parcel state transitions, and a six-digit recipient PIN with a five-attempt lock before marking delivery complete. Staging must test what happens when licence or vehicle-document validity changes after rider assignment but before pickup/completion; dispatch-time checks alone are not sufficient evidence for this interval.
- SESSION CONSISTENCY GAP: public.fairfare_consume_route_quota() is SECURITY DEFINER and authenticated-executable, but its body only checks auth.uid() is non-null. Unlike the adjacent motorcycle monthly quota function, it does not call private.timovo_session_is_active(). A replaced/revoked device session could therefore still consume a route-quota slot while its JWT remains valid. This is not a direct financial data exposure, but conflicts with TIMOVO's one-active-session rule. Review callers before correcting it and validate in staging; do not change production based on this audit alone.

These are focused samples, not completion of the full 80-function review. Continue in batches, especially identity/document, trusted-contact, safety-report, and customer/driver state-transition RPCs.


## Follow-up fixes prepared on the development branch — 2026-12-30

Two narrowly scoped migrations were added after reviewing the production function bodies and the existing service-area guard functions:

1. `20261230140000_require_active_session_for_route_quota.sql` updates `public.fairfare_consume_route_quota()` to require `private.timovo_session_is_active()` as well as a non-null authenticated user before consuming quota. The existing one-minute rate-limit algorithm is otherwise unchanged. The migration preserves the function's SECURITY DEFINER setting and empty search_path. Validate active-session, revoked-session, anonymous, and quota-boundary cases in staging.
2. `20261230150000_require_compliance_before_motorcycle_parcel_booking.sql` updates `public.customer_create_motorcycle_parcel_booking(...)` to require `private.timovo_service_area_dispatch_approved(city,state,'motorcycle_parcel')` before inserting a parcel booking. That helper requires an active Nigerian service city and all eight compliance checks to be approved or explicitly marked not_required with at least 10 characters of evidence/reason. The current production query returned zero rows in `service_area_compliance`; therefore this gate is expected to block new motorcycle parcel bookings until administrators enter and approve the required compliance record. Existing booking assignment also has a separate trigger guard using the same service-area readiness helper.

These migrations are committed to the development PR only. They have not been applied to production or run in an isolated staging database. Before release, verify function signature compatibility, effective EXECUTE grants remain unchanged, valid compliant cities can create bookings, unready/inactive cities are rejected, and existing ride booking/assignment flows remain unaffected. Confirm the admin compliance UI can create the complete eight-check record and that the audit trail is written.


## Driver availability and dispatch readiness — 2026-12-30

Production function review found that `driver_set_availability(boolean)` already enforces active session, approved driver, current licence, approved vehicle with current documents, active operating city, vehicle arrangement details, and no active trip. However, it only checked that the city was active; it did not require the matching `car_ride` or `motorcycle_parcel` compliance snapshot to be ready before setting `drivers.is_available=true`.

Added development-branch migration `20261230160000_gate_driver_online_status_on_service_compliance.sql`. It installs a BEFORE UPDATE trigger on `public.drivers.is_available`. On transition to online, the trigger requires at least one approved, document-current car or motorcycle in the driver's active Nigerian operating city and a ready compliance snapshot for the corresponding service mode. Taking a driver offline is unaffected. This is defense in depth: the existing booking-assignment trigger separately checks service-area readiness before first assignment.

Important: the production query returned zero `service_area_compliance` records. Once this migration is applied, drivers will remain offline until the admin compliance workflow has created and documented the relevant city/service checks. This intentionally prioritizes legal and safety readiness over premature dispatch. Before release, test car-only, motorcycle-only, dual-vehicle, inactive-city, missing-compliance, approved/not_required-with-evidence, expired vehicle document, and offline-transition cases. Also verify that dispatch notifications and nearby-driver results are filtered by the same service-mode readiness; those read/notification paths remain under review. No production migration was applied.


## Nearby-driver discovery and dispatch notifications — 2026-12-30

Production review found two more paths that relied on an active service city without independently checking the requested service-mode compliance snapshot: `customer_find_nearby_drivers(...)` and `notify_dispatch_ready_drivers_of_new_booking()`. This could expose a driver in customer discovery or notify them about a motorcycle parcel request before the matching service was cleared. The nearby-driver function also accepted `van` and `truck` categories even though the current booking-assignment compliance guard only supports car rides and motorcycle parcel delivery.

Added development-branch migration `20261230170000_gate_driver_discovery_and_notifications_on_service_compliance.sql`. Nearby-driver results now require a ready `car_ride` snapshot for car searches or `motorcycle_parcel` for motorcycle searches; unsupported categories return no results. New-booking notifications now require the matching service-mode compliance gate before sending and only map currently supported car and motorcycle categories. Existing active-session, customer-role, location freshness, driver approval, licence, vehicle-document and active-trip filters remain in place.

Validation still required before release: apply to an isolated staging database, verify the exact function signatures and trigger dependencies, exercise ready/not-ready cities for both modes, ensure car searches remain available when only car compliance is approved, ensure motorcycle searches/notifications stay suppressed until motorcycle compliance is approved, and verify no unsupported van/truck booking can enter a dead-end flow. No production migration or deployment was performed.


## Driver fare-offer creation — 2026-12-30

The passenger acceptance RPC revalidates driver/vehicle eligibility and writes the booking assignment; the existing BEFORE UPDATE booking guard rejects first assignment unless the matching city/service compliance snapshot is ready. However, the driver-offer validation path itself only checked that the service city was active, so an offer could reach a passenger before the final assignment guard rejected it.

Added development-branch migration `20261230180000_gate_driver_offers_on_service_compliance.sql`. A separate BEFORE INSERT/UPDATE trigger on `public.driver_offers` now maps supported booking vehicle categories to `car_ride` or `motorcycle_parcel`, rejects unsupported categories, and requires the corresponding service-area compliance snapshot before a new offer or changed booking/vehicle reference is saved. Ordinary status/negotiation updates on an existing offer do not re-run this gate unless its booking or vehicle reference changes. The existing booking-assignment trigger remains the final independent control.

Staging cases: car and motorcycle offer creation with each mode approved/not approved; unsupported van/truck categories; update changing booking or vehicle; ordinary accept/reject/withdraw status updates; passenger acceptance race with compliance status changes. Review trigger ordering and confirm no existing legitimate offer-status update is blocked. No production migration was applied.


## Ongoing service-readiness loss and pending offers — 2026-12-30

A further review confirmed that `admin_upsert_service_area_compliance(...)` writes an audit row and updates the current eight-check snapshot, but production has no trigger on `service_area_compliance` or `service_cities` to withdraw already-open, unassigned offers when readiness is later lost. The existing assignment guard would stop acceptance/assignment, but the passenger could continue seeing stale offers in the meantime.

Added development-branch migration `20261230190000_withdraw_offers_when_service_readiness_is_lost.sql`. When a compliance snapshot is saved in a non-ready state, it rejects pending offers for that service mode and city; when a service city is deactivated, it rejects pending car and motorcycle offers for that city. It deliberately leaves accepted/in-progress bookings untouched. Existing offer-change notification triggers should notify affected parties when status changes; staging must verify trigger ordering, status constraints, duplicate notifications, and all eight check transitions. Do not use this as a substitute for a separate operational process for cancelling or safely completing already-assigned trips.

### Nearby-driver search signature confirmation

The production catalog was subsequently queried by exact name and resolved the deployed signature as `customer_find_nearby_drivers(double precision, double precision, integer, text, text, text)`, returning the existing ten-column driver result. The `20261230170000` migration now replaces that exact signature and preserves its existing session, passenger-role, location, freshness, licence, vehicle-document and active-trip checks while adding mode-specific compliance and restricting discovery to supported car/motorcycle categories. This is a verified signature match, not an overload. No production changes were made.


## Driver identity/licence document changes and pending offers — 2026-12-30

Production already had a vehicle-document trigger that withdraws pending offers when a vehicle loses current approved documents. The equivalent driver-document path was incomplete: the existing core-document upload trigger disables availability on INSERT, while the current-driver-document helper correctly checks the latest identity and driving-licence review status and Lagos-local validity date. However, a later document review-status change or validity-date change did not itself withdraw pending offers or consistently set the driver offline.

Added development-branch migration `20261230200000_withdraw_offers_when_driver_documents_unready.sql`. On driver verification-document INSERT or changes to `review_status`/`valid_until`, it checks the existing authoritative `driver_has_current_license(uuid)` helper. If the latest required identity/licence set is not current, it rejects only pending offers attached to still-pending, unassigned bookings, sends notifications to affected passengers and the driver, and marks the driver unavailable when they have no accepted/arrived/in-progress trip. Existing trips are not interrupted. This complements the already-existing vehicle-document offer-withdrawal trigger.

Time-based expiry does not itself fire a database trigger at midnight. Discovery, offer submission, and final booking assignment must continue to call the current-document helpers at request time; a scheduled expiry sweep may be added later if the product needs proactive notifications/cleanup exactly when a document expires. Staging must test new pending upload, rejection, approval, validity-date shortening, expiry across Africa/Lagos date boundary, active-trip protection, and notification idempotency. No production migration was applied.


## Passenger offer visibility and acceptance revalidation — 2026-12-30

A read-only inspection of the production passenger offer RPCs found:

- `customer_accept_driver_offer(uuid)` requires an active TIMOVO session, rejects driver/admin actors, locks the passenger-owned pending booking, rechecks the pending offer under lock, checks driver approval/availability/fresh presence/no active trip/operating city, validates current driver licence and approved vehicle documents, and accepts the driver's original `offered_fare`. It then accepts the chosen offer and rejects competing pending offers. The existing booking assignment trigger independently enforces service-area compliance and verified documents.
- The acceptance transaction therefore already has strong stale-offer and race protections. Do not weaken its row locks or change its driver-set fare behavior.
- `customer_get_driver_offer_summary(uuid,uuid)` checked pending booking/offer and driver approval, and computed document/availability readiness, but did not include the matching `car_ride` or `motorcycle_parcel` compliance snapshot in its passenger-facing eligibility/readiness result. This could let the passenger-facing summary disagree with the final assignment gate after a city loses readiness.

Added development-branch migration `20261230210000_require_dispatch_readiness_for_passenger_offer_summary.sql`. It keeps the existing RPC signature and return fields, requires an active session and passenger ownership, and only returns a summary for a still-pending offer whose booking is in its dispatch window and whose driver, current documents, approved matching vehicle, fresh location, active service city, no-active-trip state, and service-mode compliance are all currently valid. It also includes the matching service-mode compliance predicate in the returned `verified_driver` and `dispatch_ready` values. No fare, negotiation, booking, or payout behavior is changed.

Staging acceptance tests must verify car-only and motorcycle-only compliance independently; inactive city; compliance withdrawn after offer creation; expired/rejected driver or vehicle documents; stale presence; driver unavailable/on another active trip; scheduled booking outside its dispatch window; passenger ownership and active-session rejection; and a concurrent withdrawal/accept attempt. Confirm that the RPC's existing EXECUTE grants and SECURITY DEFINER status remain unchanged. Test the full passenger offer list separately: this summary RPC does not by itself filter the direct offer-list query. No production migration or deployment was performed.


## Cancellation retry and concurrent trip-state handling — 2026-12-30

Production read-only inspection confirmed that passenger pending cancellation, passenger assigned cancellation, driver assigned cancellation, and passenger offer decline all lock the booking row before changing pending offers. Offer acceptance also locks the booking before the selected offer, so these operations serialize on the same booking row rather than racing to assign and cancel simultaneously. The assigned-cancellation functions only allow `accepted` or `arrived`; trip start is a separate locked transition and cancellation is rejected once the trip is `in_progress`. Status-change triggers notify the passenger and assigned driver, while the cancellation-review trigger records who cancelled an assigned trip. Do not weaken these state checks or lock ordering.

A client-side retry hazard was found: passenger and driver cancellation buttons could become enabled again after a timeout or uncertain RPC result, even though the database may have committed the cancellation. Updated `index.html` so an uncertain cancellation stays locked and instructs the user to refresh bookings/active trips before another action. The refreshed server state, not a retry from the stale card, determines whether cancellation succeeded. Added static regression assertions to `scripts/test_passenger_offer_dispatch_readiness.mjs` for passenger pending/assigned and driver assigned cancellation handling.

Staging must still test simultaneous accept-vs-cancel, decline-vs-accept, passenger-vs-driver cancellation, duplicate cancellation, cancellation after arrival, cancellation after trip start, notification idempotency, driver availability after cancellation, and cancellation-review record uniqueness. Current production status triggers generate distinct notification types for the customer/assigned driver and drivers who previously received an offer; verify that the UI groups these events clearly and does not show duplicate-looking alerts. No production migration or deployment was performed.


## Driver fare-offer submission audit — 2026-12-30

Read-only production inspection confirmed the active client uses `driver_submit_fare_offer_with_quote(p_booking_id uuid,p_offered_fare numeric,p_vehicle_id uuid,p_quote_id uuid)`. The older `driver_submit_fare_offer(...)` endpoint is deliberately disabled and rejects calls because a server-issued FairFare quote is mandatory. The active RPC requires an active TIMOVO session and driver account, locks the booking row, checks that the booking remains pending/unassigned, locks a quote bound to that booking/driver/vehicle, rejects expired or consumed quotes, checks service type and minimum protected fare, checks dispatch timing, approved/available driver, fresh location, no active trip, licence, operating city and approved matching vehicle documents. It consumes the quote in the same transaction as inserting the offer. The insert trigger separately enforces service-area compliance and blocks unsupported service/vehicle combinations. The fare remains driver-entered; the passenger can only accept the submitted quote, not silently alter it.

The active-offer duplicate check is protected by the booking-row lock: concurrent submissions for the same booking serialize, and the second transaction sees the first pending offer. The schema currently has no unique constraint for one pending offer per booking/driver, so staging should include a concurrency test and consider a partial unique index only if existing data and every offer-replacement path are first reconciled. Rejected offers may be resubmitted only with a fresh FairFare quote.

A client retry hazard was found: the driver fare-offer button was re-enabled after an interrupted RPC response, even though the database may have committed the offer and consumed the quote. Updated `index.html` to keep the button locked after an uncertain outcome and refresh the driver's open requests before another offer can be sent. Added regression assertions to `scripts/test_passenger_offer_dispatch_readiness.mjs`. Definite server errors still return through the normal error path; no production RPC or database change was made.

Production has additional legacy counteroffer functions, but the active fare-offer insert trigger forces negotiation fields off and clears counteroffer amounts. The current product contract is driver-set fares, so do not revive counteroffer flows without a deliberate product/security review. Verify trigger ordering and all historical clients in staging before any negotiation-related changes.

Staging test matrix: concurrent same-driver submissions for one booking; two drivers submitting to one booking; accept-vs-submit; cancel-vs-submit; stale/expired/consumed quote; quote bound to another driver or vehicle; driver going offline or losing licence/documents after quote issuance; service-area compliance withdrawal between quote and insert; and retry after client timeout. No staging environment was available through the connected Supabase project, so these tests remain outstanding.


## FairFare quote lifecycle and driver availability audit — 2026-12-30

Read-only review of the car and motorcycle quote issuers confirmed that both require a verified active TIMOVO session, an approved/available driver, a pending unassigned booking, matching operating city/state, an approved driver-owned vehicle with current documents, a current driver licence, an active service city, and a fresh driver-presence record (90-second limit). Both store server-side quotes with a five-minute expiry; the submission RPC binds the quote to the same booking, driver and vehicle, locks it, rejects expired/consumed quotes, and consumes it atomically with offer creation. The motorcycle issuer additionally validates local parcel specifications, motorcycle-specific operating-cost inputs, fuel-price freshness and route-provider approvals. The car issuer deliberately does not issue motorcycle quotes.

The quote issuer is not the final eligibility authority. It performs read-only checks before route calculation, so driver state or booking state may change while the route provider is responding. The final `driver_submit_fare_offer_with_quote` RPC locks and rechecks the booking and driver, checks current licence/vehicle documents, availability, location, active-trip state and operating area; the offer insert trigger independently checks the service-mode compliance snapshot. A quote alone does not create an offer or assign a trip. Staging must explicitly test changes occurring during the route-provider call and confirm the final RPC always rejects stale eligibility.

The `driver_set_availability` RPC already requires an approved driver, current licence, no active trip, at least one approved vehicle with current documents, and an active operating city. It does not itself enforce matching service-mode compliance. The existing development-branch migration `20261230160000_gate_driver_online_status_on_service_compliance.sql` adds a BEFORE UPDATE trigger that blocks the transition to online unless at least one approved, document-current car or motorcycle is in an active city with the corresponding `car_ride` or `motorcycle_parcel` compliance clearance. Going offline remains allowed. This trigger is part of the unmerged PR, not production.

Static regression assertions were added for availability compliance, quote/session/booking/document/presence checks and five-minute quote expiry. They are source-level assertions, not a substitute for executing the workflow or database concurrency tests. The quote issuer currently does not independently check for an active trip or call the service-area compliance helper before issuing a quote; this is acceptable only because the final submission RPC and offer-insert trigger recheck those gates. Consider adding early quote rejection later for clearer user feedback, but do not treat it as a security bypass or weaken final server-side checks.

Outstanding staging tests: driver goes offline while routing is in progress; booking cancelled/assigned while routing is in progress; licence or vehicle document revoked after quote issuance; city compliance disabled after quote issuance; quote expires during a slow client confirmation; quote replay; two concurrent quote requests for the same driver/booking; and driver becomes assigned to another trip between quote issuance and offer submission. No production function, data, or configuration was changed.


## Driver GPS fix freshness and accuracy — 2026-12-30

The production driver-presence table stores latitude, longitude, accuracy, heading and a server-updated timestamp. RLS restricts writes to the authenticated driver's own row, an approved and currently available driver, and an active TIMOVO session. The existing nearby-driver query and both FairFare quote issuers reject presence older than 90 seconds. The client refreshes location periodically and clears presence when GPS reports an error; on page suspension, the server-side 90-second freshness cutoff prevents an old row from remaining discoverable indefinitely.

A client weakness remained: browser GPS callbacks were written without checking the fix's own timestamp or reported accuracy. Because the database timestamp trigger records write time, an old cached GPS fix could otherwise be written as newly updated presence. Updated the development client to reject fixes older than 90 seconds, more than 30 seconds in the future, outside valid latitude/longitude ranges, or with missing/non-positive accuracy or accuracy worse than 250 metres. This avoids refreshing server presence with a stale or poor-quality browser fix. The threshold is a product safeguard, not proof of physical location: browser-reported coordinates and accuracy can be spoofed by a modified client. Server-side location integrity/anti-spoofing remains a separate release requirement.

Static regression assertions were added. They have not yet been executed in CI or on a device. No production database, Edge Function, RLS policy, deployment or live location data was changed. Staging/device validation should cover stale cached fixes, future timestamps, poor accuracy, denied permission, GPS timeout, iOS background suspension/resume, and a driver returning with a fresh fix.


## Driver online/offline transition uncertainty — 2026-12-30

Read-only production inspection confirmed `driver_set_availability(boolean)` requires an active TIMOVO session, locks the driver's row, checks approved driver status, vehicle-arrangement requirements, current identity/licence, no active trip, and an approved vehicle with current documents in an active Nigerian operating city. A development-branch BEFORE UPDATE trigger adds the service-mode compliance gate. Going offline deletes the driver's presence row. Presence writes are RLS-limited to the driver's own row, an approved and available driver, and an active session.

A client race remained: the availability handler re-enabled its button in `finally` even after a thrown/network-uncertain RPC outcome. The client now leaves the control disabled and labels it "Refresh driver dashboard" when the result is uncertain. The user must reload current server state before attempting another transition. Explicit returned RPC errors remain refresh-and-retry cases; confirmed success continues through the existing dashboard reload flow.

Static regression assertions were added. They have not yet been executed by CI or on a device. No production schema, RPC, RLS, presence rows, or deployment was changed. Stage testing should simulate a dropped response after server commit for both online and offline transitions, and confirm the refreshed dashboard reflects the server's actual state.


## Stale driver-presence retention — 2026-12-30

Production discovery and FairFare quote paths already exclude `driver_presence` rows older than 90 seconds. Existing online/offline transitions and GPS-error handling delete presence immediately where possible, but page suspension or device/network loss can leave an obsolete row stored indefinitely. Production has pg_cron 1.6.4 and active scheduled jobs, but no stale-driver-presence cleanup job was present.

Added a development migration defining a private SECURITY DEFINER cleanup routine that deletes only general driver-presence rows older than 10 minutes, returns the number deleted, revokes direct execution from PUBLIC/anon/authenticated, and schedules the routine every five minutes under a stable job name. This is retention cleanup only: it does not change driver availability, offers, assigned trips, trip-location records or dispatch eligibility. The 90-second read-time cutoff remains the immediate safety gate.

The migration is committed to the development PR only. It has not been applied to production. Before production rollout, validate pg_cron scheduling permissions and function ownership in an isolated staging database, confirm the job runs under the intended database role, verify deletion is limited to stale `driver_presence` rows, and confirm fresh rows and active-trip location records are unaffected. No live presence rows were inspected or deleted.


## Cross-device session takeover — 2026-12-30

Production already has a single-session login handoff: after password sign-in the client calls Supabase Auth `signOut({scope:"others"})`. The database's `private.timovo_session_is_active()` validates the JWT `session_id` against `auth.sessions`; the production RLS policies on `driver_presence`, `drivers`, bookings, offers and other account data require this active-session check. The public `timovo_validate_active_session()` RPC is executable by authenticated users and returns that same check.

Added a client-side active-session check when the page becomes visible and every 60 seconds while visible. It calls the existing validation RPC and signs out locally only when the server explicitly returns `false`. Network/API errors do not log out users, and a changed access token is checked before local sign-out to avoid racing a fresh login or token refresh.

A fresh explicit login by an approved driver now calls the existing `driver_set_availability(false)` RPC after other sessions are revoked. This removes the old general driver-presence row and withdraws pending offers through the existing availability trigger. It does not stop active-trip location tracking or cancel assigned trips. The driver must explicitly go online again on the newly signed-in device.

This is a client-coordinated safeguard, not a substitute for server enforcement: old-session database requests are already rejected immediately by active-session RLS/RPC checks; the periodic check clears the old device's local workspace after it next becomes visible or within the next visible polling interval. If the driver offline-reset RPC returns an error, the UI warns that the state must be checked; dispatch still relies on current server presence and active-session enforcement.

Supabase's current session documentation notes that single-session-per-user Auth settings are available only on Pro plans and that their enforcement is noticed at token refresh. TIMOVO's explicit `signOut({scope:"others"})` handoff remains in place rather than depending solely on that plan-level setting.

No production settings, auth sessions, driver rows, or live presence records were modified. These changes are on the development PR only and require staging tests with two devices, including active-trip continuity, pending-offer withdrawal, old-device wake-up, token-refresh races, and network failures.


## Android wrapper parity check — 2026-12-30

The repository does not contain a checked-in native Android project. The Android APK workflow generates a Capacitor 7 Android shell and loads `https://timovo.pages.dev` remotely. Therefore, the website's shared JavaScript session validation, driver takeover-offline reset, and foreground GPS watcher are the runtime implementation used by the Android WebView too; changes on this development branch do not reach the installed APK until an approved Cloudflare Pages deployment updates the remote site.

Extended the native-app configuration regression to assert that the shared web runtime still contains:
- server-side active-session validation and visible-page periodic revalidation;
- the shared driver GPS watcher plus GPS fix timestamp/accuracy validation;
- the fresh-login driver offline reset;
- the expected HTTPS production remote URL.

The Android build workflow now runs this contract test before generating/building the debug APK and is triggered by changes to `index.html` and the test itself.

Important platform limitation: this wrapper currently uses browser geolocation in a foreground WebView. The repository does not contain a native Android background-location service or the required Android-specific background permission/notification flow. Do not promise continuous driver tracking while the app is backgrounded or terminated. A dedicated native Android location implementation, explicit runtime permissions, foreground service notification, battery-policy handling and Play policy review are still required before background driver tracking can be supported safely.

No APK was installed or tested on a physical Android device in this step. No production website was deployed and no iOS work was resumed.


## Native Android foreground driver-location service — 2026-12-30

Added a Capacitor native Android plugin and a location foreground service. The build now bundles the branch's own web runtime into `www/` and copies the Capacitor core runtime beside it; the Android app no longer silently points at the production website. This is necessary for the APK to actually contain and exercise the native plugin integration without deploying the website.

The service:
- Starts only after the user explicitly enables driver location sharing in the Android app.
- Requests fine/coarse location and Android 13+ notification permission before start.
- Runs as an Android location foreground service with a persistent, user-visible notification.
- Uses Android LocationManager and accepts only fixes no older than 90 seconds, with valid coordinates and accuracy no worse than 250 metres.
- Writes only the authenticated driver's own `driver_presence` row through Supabase REST using the current user access token and publishable key. RLS and the active-session policy remain authoritative; no service-role credential is used.
- Stops if the server rejects the token (401/403), the session is about to expire, or no successful server update has occurred for 90 seconds. It is non-sticky and is not automatically restarted after process death.
- Stops when the user turns sharing off; the web client also issues the authenticated row deletion. If the device is offline, the existing 90-second dispatch freshness cutoff and scheduled stale-row cleanup remain the safety barriers.

The web app uses the native service on Android and browser geolocation on ordinary web browsers. On app foreground/resume, the existing location start path obtains the current Supabase session again and refreshes the service token. The service deliberately does not persist refresh tokens or run as an immortal process; drivers must reopen TIMOVO to refresh authentication before token expiry.

The Android build workflow now prepares a local web bundle, generates the Capacitor project, copies/registers the native plugin, applies manifest permissions/service declaration, runs static security-contract checks, syncs Capacitor, and builds a debug APK. The malformed literal newline sequence in the previous workflow path filter was replaced with valid YAML.

Release caveats: this is a first native implementation and has not yet been compiled by CI or exercised on physical Android hardware. Test Android 10–15, permission denial/revocation, battery saver/doze, app swipe-away/process kill, network loss/recovery, access-token expiry/refresh, session takeover, and stop-sharing. Android OEM battery managers may still terminate foreground services. Google Play foreground-location policy and disclosure requirements must be reviewed before public distribution. No production web deployment or database change was made.


### Native location session isolation follow-up

Each queued Android location write now captures the exact Supabase URL, publishable key, access token and driver ID that were active when that GPS fix was received. A later account switch or token refresh cannot relabel a queued coordinate with a different driver's ID. A write from an old session cannot update the new session's watchdog success timestamp or stop the new session's service on an old-token rejection. The last confirmed write timestamp is volatile across the network worker and service watchdog.

The production `driver_presence` catalog was also checked read-only: `driver_id` is the primary key, so the service's `on_conflict=driver_id` upsert targets the actual unique constraint. No production data was modified.
