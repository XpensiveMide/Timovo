# TIMOVO courier delivery foundation

## What is now in the feature branch

The courier schema is intentionally separate from passenger ride bookings. It establishes:

- Sender-owned courier jobs with parcel category, description, quantity, optional weight/dimensions/declared value, pickup/delivery addresses and instructions.
- An authenticated `customer_create_courier_job(jsonb)` RPC that validates required fields and atomically creates the request, private sender/recipient contact record and initial event. It does not quote, assign, dispatch or charge.
- A courier status vocabulary covering request, offer, assignment, pickup, transit, delivery, failure, return and cancellation.
- Sender/recipient phone numbers and contact notes in a separate table with no direct client grants.
- Separate private pickup/delivery PIN hashes, expiry, attempt counters and lockout state. PINs are not stored in plaintext and clients cannot read the hashes.
- Sender-only PIN issuance and assigned-driver verification RPCs. Pickup PIN expires after 20 minutes; delivery PIN after 12 hours. Five incorrect attempts trigger a 15-minute lockout. Successful pickup verification advances the job to `picked_up`; successful delivery verification marks it `delivered`.
- Driver status RPC permits only `assigned → pickup_arrived → picked_up → in_transit → delivery_arrived → delivered`, with pickup and delivery PIN checks at the two handoff gates.
- A privacy-limited `driver_list_courier_requests` feed returns only parcel and city/state route details to approved, available drivers with a current licence; exact addresses and contact details are withheld.
- A sender-only `sender_list_courier_offers` RPC returns fare, approved driver name and verified vehicle details (including plate) to the owner of the request, without revealing driver phone or private minimum fare.
- A stage-aware contact RPC returns contact details only to the sender and assigned driver. The assigned driver sees the sender contact after assignment; the recipient's phone is withheld until pickup is verified. Courier screens request these details only after the user taps a contact button.
- Failed delivery can be reported only by the assigned driver at the delivery location with a reason. The sender can request a return; a separate hashed six-digit return PIN with expiry, attempt limits and lockout is required before the assigned driver can mark the parcel returned.
- A mobile-friendly `courier.html` page is linked from the homepage and account centre. It supports sender requests, driver opportunity feed, driver fare offers, counteroffers and sender review of driver/vehicle details.
- The page also includes assigned-driver handoff controls: sender can issue one-time pickup and delivery PINs, and the assigned driver can record arrival, verify PINs, start transit and confirm delivery.
- Separate courier driver offers with private driver minimum fares, sender counteroffers, driver accept/decline/revised-fare responses, and sender acceptance.
- Offer acceptance rechecks driver approval, current licence, availability, pickup city/state, vehicle approval and current vehicle documents before assigning. Other pending offers are superseded and the assigned driver is taken offline.
- A participant-readable, server-authored status event timeline.
- Private proof-of-delivery uploads to a non-public `courier-delivery-proofs` bucket. Only the assigned driver can upload while at the delivery handoff; the sender and assigned driver can read evidence through five-minute signed links. Client updates/deletes of registered evidence are blocked.
- Proof metadata records file type, size, submitter, note and a 90-day retention target. The target is metadata only: automatic deletion is not active until an operator-controlled scheduled purge is implemented.

## Security boundary

Authenticated users can read only jobs where they are the sender or assigned driver. They cannot create, alter or delete courier jobs directly. The contacts, PIN secrets and proof metadata tables have RLS enabled and no client grants. Event records are readable by job participants but are not client-writable.

No public dispatch, proximity discovery, automated notifications, payment or payout RPC is implemented by this slice. Failed-delivery and sender-authorized return are included. Contact reveal is authenticated and stage-aware. The courier page now includes private proof uploads and participant-only evidence viewing. It does not include masked contact relay or automated notifications. Future server functions must reveal phone details only when operationally necessary and validate driver/service eligibility.

## Still required before a courier pilot

1. Add sender-facing courier job form and client integration with `customer_create_courier_job`; the server-side creation RPC is now in place.
2. Add masked contact relay and notifications, then test the full handoff; never silently assign a driver.
3. Add deterministic distance/zone pricing and show the complete price before confirmation.
4. Add UI for the existing pickup/delivery PIN issue and verify RPCs, then test expiry, cooldown, lockout and all state transitions.
5. Implement and test operator-controlled proof retention cleanup and evidence moderation; the bucket is private and signed access is in place, but scheduled deletion and moderation are not.
6. Verify event-writing status RPCs and failed-delivery/return workflows across real devices.
7. Add recipient contact reveal rules and masked calling/messaging; do not expose contact fields through general job reads.
8. Add passenger/driver UI, notifications and real iPhone end-to-end tests.

## Release status

Feature branch only; not merged and not deployed. The migration must be replayed against a disposable schema baseline and reviewed before any production application. No production database or live site changes are part of this work.
