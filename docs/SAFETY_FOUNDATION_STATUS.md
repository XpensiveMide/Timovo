# TIMOVO Safety Foundation — implementation status

Updated: 12 December 2026

Development branch: `feature/live-driver-discovery-fair-fares`
Status: branch-only, unmerged and not deployed.

## Implemented in this branch

### Booking-bound pickup PIN
- A private `trip_security` row is created automatically when a booking first transitions to accepted.
- The passenger can request a six-digit code through `customer_get_pickup_pin`.
- Only a SHA-256 hash bound to the booking ID is stored. The raw code is returned only to the authenticated passenger RPC.
- Requesting a fresh code rotates the old one until successful verification; after verification, the code cannot be rotated.
- Only the assigned driver can call `driver_verify_pickup_pin`.
- Five wrong attempts trigger a 15-minute verification lock; the passenger can rotate the PIN after lockout, but not after successful verification.
- A database trigger blocks a newly protected trip from transitioning to `in_progress` until the PIN has been verified. This is enforced even if a client bypasses the UI.
- Passenger booking UI can reveal/regenerate the current PIN; assigned-driver UI requires verification before enabling Start Trip.

### Expiring trip-share links
- Passenger or assigned driver can create a random 256-bit token for an active trip, valid for 5–120 minutes (default 60).
- Only a token hash is stored.
- The creator can revoke the token.
- Public resolution returns trip status, city and a rounded approximate location only when a driver location update is fresh (within 120 seconds).
- It does not return names, phone numbers, vehicle registration, exact booking ID or precise coordinates.
- A separate no-index, no-referrer `trip-share.html` viewer displays the limited result.
- Passenger and driver active-trip cards can create, share and revoke the link. Each participant has at most one active link per trip.

### Emergency-contact records
- A private `trip_emergency_contacts` table stores a user's contact name, E.164 phone and relationship.
- Passengers and drivers can save and remove up to three contacts in Safety & Support. Records are explicitly unverified; browser users cannot mark a contact verified.
- No SMS/voice OTP provider is configured, and no emergency alert is sent by this migration.
- Do not call these contacts “verified trusted contacts” or promise automatic alerts until a provider-backed verification and delivery workflow exists.

## Automated checks added

The feature-branch custom schema replay now includes migration `20261212000600_trip_safety_foundation.sql` and verifies:
- All three safety tables and the pickup/share RPCs exist.
- The database trip-start guard exists.
- Authenticated users cannot read pickup PIN hashes directly.
- Anonymous users cannot read token records directly.

The inline JavaScript syntax workflow now checks both `index.html` and `trip-share.html`. The mobile browser smoke also checks that the public trip-share page loads and rejects an unknown token.

## Remaining work before production

1. Complete the isolated schema replay and inspect its actual migration result.
2. Add end-to-end database tests with synthetic passenger and driver accounts for:
   - Passenger-only PIN retrieval.
   - Wrong PIN attempt counting, five-attempt lockout and passenger recovery.
   - Correct PIN verification by the assigned driver only.
   - Trip-start blocked before verification and allowed afterwards.
   - PIN rotation invalidating the previous PIN and being blocked after verification.
   - Share token expiry, revocation, participant-only creation and limited public response.
   - Emergency-contact ownership and inability to self-mark as verified.
3. Add an OTP verification provider and a tested delivery route before enabling emergency-contact alerts.
4. Establish a staffed incident response process; the existing 112 dialler still does not dispatch TIMOVO responders.
5. Test the entire flow on physical iPhones with separate synthetic passenger and driver accounts.
6. Reconcile the migration against production schema and applied migration registry before any release. Never apply it directly to production without separate explicit approval.

## Safety and privacy notes

- The share link is a bearer credential: anyone who receives it can view the limited data until expiry or revocation. Users must be told to share it only with people they trust.
- Location is rounded and omitted when stale; this is not a substitute for a staffed emergency response service.
- Pickup PINs prove that the passenger can present the current code; they do not independently verify the passenger's legal identity or guarantee vehicle safety.
- No production database changes, real notifications, SMS charges, payment movements, deployment or merge have been performed.
