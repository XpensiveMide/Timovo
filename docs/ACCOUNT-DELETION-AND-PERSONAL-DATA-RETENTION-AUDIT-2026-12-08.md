# TIMOVO — Account deletion, personal-data retention and privacy lifecycle audit

**Date:** 8 December 2026  
**Project:** `xgtqeoeuxlvqwyqyolki`  
**Repository:** `XpensiveMide/Timovo`  
**Branch inspected:** `feature/timovo-live-trip-map`  
**Scope:** Read-only review of account UI, profile and trip data policies, relevant foreign keys, retention behavior and live row counts.  
**Change status:** No user accounts, database rows, messages, documents, settings or deployments were changed.

## Executive summary

The inspected frontend provides sign-out but no account deletion, account closure, data export or privacy-request workflow was found. The live schema has no explicit account lifecycle state or retention schedule identified in this review.

This does **not** mean TIMOVO should offer immediate hard deletion of every record. Bookings, payment attempts, safety reports and driver-verification records can have legitimate operational, dispute, fraud-prevention or legal retention needs. The right model is a documented request and review workflow: stop new activity, revoke access, remove or anonymize data that no longer needs to identify the person, and preserve only narrowly justified records for defined periods.

**P0 privacy/lifecycle gap:** there is no complete, user-facing and auditable account closure/data-request process in the inspected frontend. Do not implement a broad cascade-delete action.

## 1. Frontend account controls

The inspected `index.html` contains a logout function using Supabase Auth sign-out. Searches for account deletion, close-account, delete-account, export-data and privacy-request controls did not find a corresponding user-facing workflow.

The frontend therefore supports ending a session, but sign-out is not account deletion and does not remove profile information or other stored records.

## 2. Live data inventory (counts only)

Read-only row counts at audit time:

| Table | Rows |
|---|---:|
| `profiles` | 2 |
| `bookings` | 1 |
| `trip_messages` | 0 |
| `driver_verification_documents` | 0 |
| `trip_safety_reports` | 0 |
| `notifications` | 0 |
| `trip_payment_attempts` | 0 |

No personal field values, message contents, document contents or user identifiers were selected for this count.

These counts are a snapshot, not a retention policy or a guarantee that other personal data is absent. Storage, Auth, logs, analytics and payment-provider systems have separate data surfaces.

## 3. Current access and retention-relevant behavior

- `profiles`: RLS limits SELECT to the authenticated user's own profile. An UPDATE policy exists, but the earlier account audit found authenticated table-level UPDATE was not granted, so the frontend profile save path is likely broken. No authenticated DELETE grant was found in the reviewed grants.
- `bookings`: authenticated participants (and eligible drivers for pending jobs) can read bookings. The customer profile foreign key uses `NO ACTION`, so a profile referenced by a booking cannot simply be deleted while that booking row remains.
- `trip_messages`: participants can read messages for their booking without a time limit in the current SELECT policy. The INSERT policy only permits messages during accepted/arrived/in-progress trips. This means old chat remains readable to participants indefinitely unless another process changes access.
- `driver_verification_documents`: drivers can read their own records; admins can review documents. The document metadata table has a driver foreign key with cascade from the driver row. Storage object lifecycle is separate and must be handled explicitly.
- `trip_safety_reports`: reporters and admins can read reports. The report has a booking foreign key with cascade; deleting a booking could therefore remove safety-report evidence.
- `notifications`: user-scoped reads; notification rows cascade with booking deletion.
- `trip_payment_attempts`: payment attempts reference bookings with `RESTRICT`, which blocks deletion of a booking while a payment-attempt row remains.

These relationships show why ad-hoc deletion is unsafe: some records are operational evidence, some are linked to account identity, and some cascade when parent records are removed. Do not use cascading deletion as the privacy policy.

## 4. Key privacy and integrity findings

### P0 — No user-facing account closure or privacy request path

No account deletion, closure, data export or privacy-request UI was found in the inspected frontend. Users need a clear route to request closure, access/correction and deletion where applicable, with identity verification and a recorded response.

### P1 — No documented retention schedule

No verified table-by-table retention schedule was identified. Define retention by data class, purpose, event start date, duration, legal hold/dispute exception, access roles and deletion/anonymization method. Avoid indefinite retention by default.

### P1 — Trip chat remains readable indefinitely

The current participant SELECT policy has no post-trip expiry. A previous communication audit proposed a defined post-trip access window, with a controlled exception for a safety report, dispute or legal hold. Enforce expiry in the database/API, not just by hiding the chat UI.

### P1 — Evidence can be destroyed by careless cascades

Safety reports cascade with bookings, while driver-document metadata cascades with driver records. Payment attempts restrict booking deletion. These relationships are not a complete evidence-preservation design. Before any account deletion, preserve required report/payment/document evidence in a controlled, access-limited record and remove direct identifiers where permitted.

### P1 — Auth and profile deletion behavior is not fully established

The frontend does not expose account deletion. The inspected schema shows a profile-to-Auth relationship in table metadata, but this review did not establish the behavior of every Supabase Auth deletion path, provider log or downstream integration. Do not infer that deleting an Auth user safely deletes all personal data, or that it leaves all evidence intact. Verify in an isolated test project with synthetic accounts before designing the production workflow.

### P2 — Profile correction may be unavailable

The earlier account audit found a profile UPDATE policy but no authenticated UPDATE table grant. This may prevent users from correcting their own profile details. Repair via a narrowly scoped, identity-derived RPC or safe column-level permissions after Phase 0 backup readiness.

## 5. Recommended privacy lifecycle

1. **Request intake:** authenticated account-closure/data-access/correction request; record request ID, timestamp, scope and verified requester.
2. **Immediate safety controls:** stop new bookings/driver availability where closure is pending; revoke sessions and credentials through trusted server-side operations after confirming request ownership.
3. **Dependency and hold check:** check active trips, pending payments/refunds, unresolved safety reports, chargebacks, disputes and legally required records. Do not silently delete or cancel active trips.
4. **Data export:** provide a secure, time-limited export of the requester's personal data, with other people's data redacted.
5. **Minimization:** remove public profile visibility and optional data that no longer serves a purpose. Anonymize historical trip references where legally and operationally permissible.
6. **Evidence retention:** keep only the minimum necessary safety, payment and verification evidence, encrypted and restricted to authorized staff; record reason, retention expiry and any legal hold.
7. **Storage handling:** remove or quarantine profile photos and driver documents according to the retention decision; delete Storage bytes and metadata consistently, with checksums/audit trail where preservation is required.
8. **Final closure:** disable account access, revoke sessions, remove unnecessary personal fields, and confirm completion to the user without disclosing restricted investigation details.
9. **Expiry automation:** periodically purge/anonymize expired records after legal-hold checks, with dry-run reports and an immutable deletion log.
10. **Appeal/correction:** provide a route to challenge inaccurate records and request correction, with access controls that prevent an alleged offender from seeing sensitive safety evidence.

## 6. Data-class retention register to approve

Create a formal register before implementing deletion:

- Account identity/profile/contact: retain while account is active; after closure, keep only minimum required for security, fraud prevention or legal obligations for a defined period.
- Driver identity/licence/vehicle/insurance documents: private, tightly restricted; define review validity, expiry and post-closure retention based on legal/insurance requirements. No indefinite retention without documented basis.
- Booking/trip/vehicle snapshot: retain the minimum needed for receipts, disputes, safety and legal obligations; separate identity from historical operational records where possible.
- Trip messages and location: short default retention; extend only for a documented dispute/safety hold. Stop collecting location immediately when trip ends.
- Safety reports and evidence: restricted retention with append-only review history and controlled legal holds.
- Payment attempts/refunds/reconciliation: retain required transaction records for accounting, payment-provider and legal requirements; never erase ledger evidence to close an account.
- Notifications and transient operational data: short retention; purge after expiry unless linked to a legitimate case.
- Logs, analytics, backups and provider data: include each processor in the register; deletion from the live database does not immediately erase encrypted backups or third-party copies.

Exact retention periods must be validated against applicable Nigerian privacy, transport, employment/insurance, tax and payment obligations before they are configured. This audit does not invent legal retention periods.

## 7. Safe implementation and test gates

- Complete the backup/migration provenance gate and successful isolated restore first.
- Write an approved data map and retention register.
- Design a server-side account-closure workflow with a request table, state machine, verified ownership and admin/legal-hold controls.
- Avoid broad DELETE grants and client-side cascading deletes.
- Add a privacy export service that redacts other participants' information.
- Test with synthetic customer and driver accounts, including active trips, completed trips, open safety reports, payment attempts, private documents and public photos.
- Verify that closing one account does not delete another person's evidence, break an active trip, erase financial records or leave orphaned Storage objects.
- Verify chat/location access expiry and confirm that any legal hold is scoped, reviewed and expires.
- Record every access, hold, anonymization and deletion action in an append-only audit trail.

## Release gate

**NO-GO for account deletion features or broad user-data deletion** until the data map, retention schedule, legal review, evidence-preservation model, backup/restore proof and isolated lifecycle tests are complete.

No production changes or account actions were performed during this audit.
