# TIMOVO hybrid fare negotiation — implementation plan

Status: design and compatibility review only. No database migration or production application change has been made.

## Existing workflow confirmed on the live schema and `main`

The existing system:
- creates passenger bookings with `customer_offer`;
- accepts eligible driver quotes in `driver_offers` with `offered_fare` and `vehicle_id`;
- lets the passenger accept a quote through `customer_accept_driver_offer(p_offer_id uuid)`;
- locks the booking row during acceptance;
- verifies passenger ownership, booking status, driver approval/availability/location, active service city, vehicle ownership/type/approval, current vehicle documents and current driver licence;
- atomically assigns the selected driver/vehicle/fare, accepts that quote and rejects competing pending quotes;
- prevents the same driver from retaining other pending offers after accepting a trip.

The live `driver_offers.status` check currently allows only `pending`, `accepted`, and `rejected`. Its client policies currently permit authenticated inserts by eligible drivers and selects by the quoted driver or booking passenger. No client update policy is present in the audited policy set.

## Confirmed gaps

- There is no driver minimum-fare field in the live `drivers` table.
- There is no counteroffer/event-history table.
- The current offer row has no expiry timestamp.
- The existing acceptance RPC accepts the original `offered_fare`; it does not read a negotiated amount.
- The current `validate_driver_offer` trigger enforces driver eligibility and minimum platform fare (₦100), but not a driver's personal minimum.
- Do not add counteroffer states to `driver_offers.status` without reviewing all app queries and filters. Prefer a separate negotiation state/event model so existing quote and acceptance semantics remain compatible.

## Required product behavior

1. Drivers set a private minimum acceptable fare. It must never be exposed to passengers or other drivers.
2. A driver's initial quote and any driver counter must be at or above that private minimum. Enforce this in trusted database code, not only in browser validation.
3. A passenger may counter a pending driver quote.
4. The quoted driver may accept the passenger's counter, decline it, or submit a counter of their own.
5. Every proposal/response is immutable history with actor and server timestamp.
6. The passenger makes the final driver selection. Driver acceptance of a price does not independently assign the booking.
7. Final booking acceptance remains atomic and must re-check current driver and vehicle eligibility.
8. Expiry is checked by the server on every response and acceptance; a client countdown is display-only.
9. Current Nigerian launch amounts remain NGN. Never silently change a fare after agreement.
10. No payments, transfers, commission deductions, or production dispatch changes are part of this feature.

## Proposed additive model (not migrated)

- Decide whether minimum fares are global or vary by service and vehicle category. If they vary, use a per-driver/per-category table rather than one ambiguous field on `drivers`.
- Add an append-only `driver_offer_negotiations` table with:
  - UUID primary key;
  - booking and offer foreign keys;
  - actor user ID and constrained actor role (passenger/driver);
  - proposal fare (numeric, at least ₦100);
  - constrained event type (passenger_counter, driver_counter, driver_accept, driver_decline);
  - server-generated timestamp.
- Define a single active negotiation per offer, with explicit current proposal/response state. Keep immutable events for audit.
- Add server-generated expiry only after reviewing scheduled booking windows and all existing offer readers.
- Never put a driver's private minimum in a passenger-facing RPC response, Realtime payload or public view.

## Security requirements

- Do not let clients directly update `offered_fare`, offer status, booking/driver IDs, `agreed_fare`, or vehicle eligibility fields.
- Use narrowly scoped RPCs for passenger counter, driver response, and final acceptance. Each must validate `auth.uid()`, ownership, pending booking/offer state, expiry, and current eligibility.
- Existing `customer_accept_driver_offer` is SECURITY DEFINER with an explicit passenger-only check and row locks. Preserve its protections; do not weaken it or duplicate a less-safe acceptance path.
- Restrict RPC EXECUTE grants to authenticated users and explicitly reject null identities, drivers, admins, unrelated users and anonymous callers as appropriate.
- Enable RLS on the negotiation event table. Allow only the booking passenger and quoted driver to read their negotiation; deny direct client inserts/updates/deletes.
- Serialize concurrent negotiations and acceptance using consistent lock ordering (booking, then offer, then driver/vehicle where needed).
- Do not make the minimum fare visible to passengers.

## Test matrix

- Passenger can counter only an active offer on their own pending booking.
- Driver can respond only to their own offer.
- Unrelated user cannot read negotiation history or mutate any offer.
- Initial driver quote and driver counter below private minimum are rejected server-side.
- Passenger counter below platform minimum is rejected.
- Two simultaneous acceptances cannot assign two drivers.
- Expired quote or stale counter cannot be accepted.
- Driver/vehicle/document eligibility revoked after quote prevents final acceptance.
- Existing no-negotiation offer acceptance still works unchanged.
- Agreed fare cannot be modified by client after assignment.
- Verify RPC grants and RLS for anon, authenticated passenger, quoted driver, unrelated user and admin.

## Implementation gate

Before writing a migration, inspect all migration files and the complete application references to `driver_offers`, negotiation-related UI and the acceptance RPC from the exact base commit. The live schema audit has identified the acceptance function and current RLS policies, but a disposable database replay and full frontend test environment are not available through this connected session. Do not claim those tests have passed.

Create the migration with the repository's Supabase CLI workflow, replay the complete schema in a disposable database, run RLS/concurrency/function tests, then open a draft PR. Do not apply migrations to the live Supabase project, merge, or deploy without separate approval.


## Additional live-schema audit — 12 December 2026

The production read-only inspection also confirmed:

- A unique index on `(booking_id, driver_id)` enforces one original quote per driver per booking. Negotiation must therefore append events against that existing offer; it must not create a second `driver_offers` row for each counter.
- Offer insert triggers validate driver identity, driver approval/availability, current licence, operating city/state, active service area, selected vehicle ownership/type/approval and current vehicle documents.
- An AFTER INSERT trigger sends the passenger a notification for a new original quote. Counteroffer notifications need their own deliberate event trigger or RPC-side notification; do not fire the existing “new driver fare received” message for every negotiation event.
- A BEFORE UPDATE/DELETE booking guard and verified-document guard also protect booking state. Any new finalization path must be compatible with those triggers.
- The current browser inserts an original offer directly into `driver_offers`, reads pending offers for the passenger and driver, and calls `customer_accept_driver_offer` for final selection. The acceptance RPC currently writes the original `offered_fare` into `bookings.agreed_fare`.

## Implementation contract to preserve compatibility

Keep `driver_offers` as the original quote and assignment anchor. Store negotiation proposals as append-only events linked to its one existing row. Recommended trusted RPC boundaries (names are provisional until migration design is finalized):

- `passenger_counter_driver_offer(offer_id, counter_fare)`: authenticated passenger only; lock booking then offer; ensure own pending booking, pending offer, not expired, counter is at least ₦100; append passenger counter event.
- `driver_respond_to_offer_counter(offer_id, action, counter_fare)`: quoted driver only; lock booking then offer; ensure offer remains pending and current counter is unanswered; validate driver's private minimum for any driver counter; append accept/decline/counter event.
- `customer_accept_driver_offer(offer_id)`: preserve current public signature if possible. Extend only after tests so it resolves the currently accepted negotiated fare (if one exists), otherwise original `offered_fare`; then run all existing validation and assignment logic atomically.

The event log must distinguish proposal from response. A passenger counter is not a fare agreement until the driver accepts it. A driver counter is not a fare agreement until the passenger accepts/selects it. A decline closes only that negotiation, not the whole booking. The passenger must see the latest valid agreed/quoted amount, never the driver's private minimum.

Do not add a mutable “current fare” client-write column. Derive the current negotiation state from server-owned events or maintain a transactionally updated private state row protected from direct client writes. Enforce one outstanding counter at a time per offer using row locking and/or a partial unique constraint. Keep history append-only.

## Current implementation boundary

The connected GitHub tools can commit reviewed source files, but this session does not provide the repository's Supabase CLI/local disposable Postgres workflow. Per the Supabase migration workflow, do not hand-invent a migration timestamp or apply exploratory DDL to production. The safe next engineering environment must generate the migration via `supabase migration new`, replay it against a disposable database, and run RLS, concurrency and browser-flow tests before a draft PR is opened.
