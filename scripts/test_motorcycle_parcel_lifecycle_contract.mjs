import fs from "node:fs";
import assert from "node:assert/strict";

const root = new URL("../", import.meta.url);
const html = fs.readFileSync(new URL("index.html", root), "utf8");
const migrations = new URL("supabase/migrations/", root);
const read = name => fs.readFileSync(new URL(name, migrations), "utf8");

const booking = read("20261223053000_motorcycle_parcel_booking_protection.sql");
const tracking = read("20261223083000_motorcycle_parcel_delivery_tracking_and_recipient_pin.sql");
const pinHardening = read("20261223083200_secure_parcel_delivery_pin_generation_and_attempts.sql");
const pinPersistence = read("20261223083300_persist_parcel_delivery_pin_attempts.sql");
const evidence = read("20261223110000_private_parcel_delivery_evidence.sql");
const claims = read("20261223120000_structured_parcel_claims.sql");
const claimWriteLock = read("20261223121000_revoke_direct_parcel_claim_writes.sql");
const claimLifecycle = read("20261223122000_align_parcel_claims_to_delivery_lifecycle.sql");
const fareReadiness = read("20261223072000_tighten_motorcycle_fairfare_readiness.sql");

// Parcel request is passenger-only, location-pinned, bounded by bike capacity,
// restricted-item acknowledgement, recipient details and enabled service area.
assert.match(booking, /Only passenger accounts can create parcel requests/);
assert.match(booking, /Valid pickup and destination map pins are required/);
assert.match(booking, /p_weight_kg>20/);
assert.match(booking, /p_length_cm>60/);
assert.match(booking, /restricted_items_acknowledged boolean not null check\(restricted_items_acknowledged = true\)/);
assert.match(booking, /p_restricted_items_acknowledged,false\) is not true/);
assert.match(booking, /recipient_phone text not null check/);
assert.match(booking, /s\.is_active=true/);
assert.match(booking, /revoke all on function public\.customer_create_motorcycle_parcel_booking[\s\S]*from public,anon/i);

// Private tracking state is created only for motorcycle express bookings.
// Status is monotonically advanced and only the assigned, approved rider can
// record pickup, transit and recipient handover.
assert.match(tracking, /private\.parcel_delivery_state/);
assert.match(tracking, /service_type='express' and b\.vehicle_type='Motorcycle'/);
assert.match(tracking, /b\.driver_id=v_driver/);
assert.match(tracking, /verification_status='approved'/);
assert.match(tracking, /v_state\.delivery_status='rider_assigned'/);
assert.match(tracking, /v_state\.delivery_status='picked_up'/);
assert.match(tracking, /delivery_pin='\*\*\*\*\*\*'/);
assert.match(tracking, /b\.customer_id=auth\.uid\(\)/);

// Hardened PIN uses cryptographic random bytes. The later migration replaces
// the earlier exception path with a committed structured response; five bad
// attempts persist and lock the sixth attempt before delivery can be marked.
assert.match(pinHardening, /gen_random_bytes\(4\)/);
assert.match(pinHardening, /pin_attempts integer not null default 0 check\(pin_attempts between 0 and 5\)/);
assert.match(pinPersistence, /return jsonb_build_object\([\s\S]*'PIN_MISMATCH'/);
assert.match(pinPersistence, /return jsonb_build_object\([\s\S]*'PIN_LOCKED'/);
assert.match(pinPersistence, /pin_attempts=least\(pin_attempts\+1,5\)/);
assert.doesNotMatch(pinPersistence, /update private\.parcel_delivery_state[\s\S]*pin_attempts[\s\S]*raise exception 'Recipient delivery PIN does not match'/);
assert.match(html, /result\.data\?\.ok===false/);
assert.match(html, /attemptsRemaining/);

// Evidence files remain private, size/type bounded, hash recorded, and only
// the assigned driver can upload while the delivery is active. Participant
// and admin reads have distinct session/MFA policies.
assert.match(evidence, /public=false/);
assert.match(evidence, /file_size_limit=5242880/);
assert.match(evidence, /sha256_hex text not null check/);
assert.match(evidence, /uploaded_by=auth\.uid\(\)/);
assert.match(evidence, /b\.driver_id=auth\.uid\(\)/);
assert.match(evidence, /b\.status in \('accepted','arrived','in_progress'\)/);
assert.match(evidence, /coalesce\(auth\.jwt\(\)->>'aal','aal1'\)='aal2'/);
assert.match(evidence, /object_path like booking_id::text\|\|'\/'\|\|uploaded_by::text\|\|'\/%'/);

// Claims must belong to a passenger or assigned driver, use the same
// booking's evidence, respect the delivery state and 14-day claim window,
// prevent duplicate open claims and be opened through the RPC only.
assert.match(claims, /customer_open_parcel_claim/);
assert.match(claims, /You can only claim against an express booking involving your account/);
assert.match(claimLifecycle, /s\.customer_id=v_user or s\.driver_id=v_user/);
assert.match(claimLifecycle, /v_delivery\.delivery_status not in \('rider_assigned','picked_up','in_transit','delivered'\)/);
assert.match(claimLifecycle, /v_delivery\.delivered_at<now\(\)-interval '14 days'/);
assert.match(claimLifecycle, /e\.booking_id=p_booking_id/);
assert.match(claimLifecycle, /status not in \('resolved','closed'\)/);
assert.match(claimWriteLock, /revoke all on public\.parcel_delivery_claims from public,anon,authenticated/i);
assert.match(claimWriteLock, /grant select on public\.parcel_delivery_claims to authenticated/i);

// FairFare refuses to count a motorcycle as dispatch-ready without its
// parcel handling time and all parcel cost components.
assert.match(fareReadiness, /p\.parcel_handling_minutes is not null and p\.parcel_handling_minutes > 0/);
assert.match(fareReadiness, /p\.parcel_cost_per_kg is not null/);
assert.match(fareReadiness, /p\.parcel_cost_per_litre_volume is not null/);
assert.match(fareReadiness, /p\.fragile_parcel_surcharge is not null/);

for (const token of [
  "customer_create_motorcycle_parcel_booking",
  "customer_get_parcel_delivery_status",
  "driver_update_parcel_delivery",
  "customer_open_parcel_claim",
  "Confirm recipient handover"
]) assert.ok(html.includes(token), `front end exposes ${token}`);

console.log("TIMOVO motorcycle parcel booking, tracking, PIN, evidence and claims safety contract passed.");
