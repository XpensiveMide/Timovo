import fs from "node:fs";
import assert from "node:assert/strict";

const migration = fs.readFileSync(
  "supabase/migrations/20261223150000_passenger_vehicle_approval_gate.sql",
  "utf8"
);
const html = fs.readFileSync("index.html", "utf8");

// Feature remains strictly opt-in: installing the migration cannot silently
// change the production passenger trip-start experience.
assert.match(migration, /values\s*\('passenger_vehicle_approval',false\)/i);
assert.match(migration, /enabled boolean not null default false/i);
assert.match(migration, /on conflict \(feature_key\) do nothing/i);
assert.match(migration, /if not private\.timovo_passenger_vehicle_approval_enabled\(\) then\s+return new;/i);

// Only the passenger who owns an assigned, pre-start booking can decide.
assert.match(migration, /if v_user is null or not private\.timovo_session_is_active\(\)/i);
assert.match(migration, /where id = p_booking_id and customer_id = v_user\s+for update/i);
assert.match(migration, /v_booking\.status not in \('accepted','arrived'\)/i);
assert.match(migration, /Only the passenger who booked this trip can review this vehicle/i);
assert.match(migration, /v_booking\.driver_id is null or v_booking\.vehicle_id is null/i);

// Approval is bound to the exact assigned driver and vehicle, and to current
// vehicle documents. It is not a general or reusable vehicle approval.
assert.match(migration, /where id = v_booking\.vehicle_id\s+and driver_id = v_booking\.driver_id\s+and verification_status = 'approved'\s+and public\.vehicle_has_current_documents\(id\)/i);
assert.match(migration, /booking_id,customer_id,driver_id,vehicle_id,decision,decided_at/i);
assert.match(migration, /on conflict \(booking_id\) do update/i);
assert.match(migration, /where booking_id = p_booking_id\s+and customer_id = v_user\s+and driver_id = v_booking\.driver_id\s+and vehicle_id = v_booking\.vehicle_id/i);

// Server-side transition guard requires approval of the exact assigned
// vehicle and rechecks approval/documents immediately before trip start.
assert.match(migration, /old\.status = 'arrived' and new\.status = 'in_progress'/i);
assert.match(migration, /a\.booking_id = new\.id\s+and a\.customer_id = new\.customer_id\s+and a\.driver_id = new\.driver_id\s+and a\.vehicle_id = new\.vehicle_id\s+and a\.decision = 'approved'/i);
assert.match(migration, /v\.verification_status = 'approved'\s+and public\.vehicle_has_current_documents\(v\.id\)/i);
assert.match(migration, /Passenger approval of the exact assigned vehicle is required before the trip can start/i);

// Browser experience is opt-in, passenger-scoped, current-container guarded,
// and handles both approval and mismatch without trusting the browser as the
// authority for starting a trip.
assert.match(html, /window\.TIMOVO_PASSENGER_VEHICLE_APPROVAL_ENABLED===true/);
assert.match(html, /customer_get_assigned_vehicle_decision/);
assert.match(html, /customer_review_assigned_vehicle/);
assert.match(html, /currentUser\?\.id===passengerId&&window\.timovoAccountRole==="passenger"&&container\.isConnected/);
assert.match(html, /p_decision:"approved"/);
assert.match(html, /p_decision:"rejected"/);
assert.match(html, /customer_cancel_assigned_booking/);
assert.match(html, /Vehicle approved for this booking/);
assert.match(html, /Do not board this vehicle/);

console.log("Passenger exact-vehicle approval contract: all static safety and UI integration assertions passed.");
