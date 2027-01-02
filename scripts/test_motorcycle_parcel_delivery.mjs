import fs from "node:fs";
import assert from "node:assert/strict";
const html=fs.readFileSync(new URL("../index.html",import.meta.url),"utf8");
const migrationDir=new URL("../supabase/migrations/",import.meta.url);
const migrations=fs.readdirSync(migrationDir).filter(x=>x.includes("motorcycle_parcel_delivery")||x.includes("secure_parcel_delivery_pin")||x.includes("persist_parcel_delivery_pin_attempts")||x.includes("revalidate_parcel_rider_before_pickup"));
const sql=migrations.map(x=>fs.readFileSync(new URL(x,migrationDir),"utf8")).join("\n");
assert.match(html,/customer_get_parcel_delivery_status/);
assert.match(html,/driver_update_parcel_delivery/);
assert.match(html,/Recipient delivery PIN/);
assert.match(html,/Confirm parcel collected/);
assert.match(html,/Mark parcel in transit/);
assert.match(html,/Confirm recipient handover/);
assert.match(sql,/private\.parcel_delivery_state/);
assert.match(sql,/private\.parcel_delivery_events/);
assert.match(sql,/gen_random_bytes/);
assert.match(sql,/pin_attempts>=5/);
assert.match(sql,/b\.driver_id=v_driver/);
assert.match(sql,/b\.customer_id=auth\.uid\(\)/);
assert.match(sql,/p_delivery_pin<>v_state\.delivery_pin/);
assert.match(sql,/for update of s/);

// Pickup is a separate compliance checkpoint: current licence, exact assigned
// motorcycle documents and city approval are rechecked before collection.
// Once collection is recorded, the rider can complete the safe handover.
const pickupGate=fs.readFileSync(new URL("../supabase/migrations/20261231003000_revalidate_parcel_rider_before_pickup.sql",import.meta.url),"utf8");
assert.match(pickupGate,/p_next_status='picked_up'[\s\S]*?driver_has_current_license/);
assert.match(pickupGate,/vehicle_has_current_documents\(v\.id\)/);
assert.match(pickupGate,/timovo_service_area_dispatch_approved\([\s\S]*?'motorcycle_parcel'/);
assert.ok(pickupGate.indexOf("driver_has_current_license") < pickupGate.indexOf("set delivery_status='picked_up'"),"Licence must be rechecked before collection is recorded");
assert.ok(pickupGate.indexOf("vehicle_has_current_documents") < pickupGate.indexOf("set delivery_status='picked_up'"),"Motorcycle documents must be rechecked before collection is recorded");
assert.ok(pickupGate.indexOf("timovo_service_area_dispatch_approved") < pickupGate.indexOf("set delivery_status='picked_up'"),"City approval must be rechecked before collection is recorded");
assert.match(pickupGate,/p_next_status='in_transit'[\s\S]*?delivery_status='in_transit'/);
assert.match(pickupGate,/p_next_status='delivered'[\s\S]*?PIN_LOCKED/);


// The latest RPC must return on a bad PIN rather than raise after updating,
// otherwise PostgreSQL rolls back the incremented attempt counter.
const fix=fs.readFileSync(new URL("../supabase/migrations/20261223083300_persist_parcel_delivery_pin_attempts.sql",import.meta.url),"utf8");
assert.match(fix,/return jsonb_build_object\([\s\S]*'PIN_MISMATCH'/);
assert.match(fix,/return jsonb_build_object\([\s\S]*'PIN_LOCKED'/);
assert.match(fix,/pin_attempts=least\(pin_attempts\+1,5\)/);
assert.doesNotMatch(fix,/update private\.parcel_delivery_state[\s\S]*pin_attempts[\s\S]*raise exception 'Recipient delivery PIN does not match'/);
assert.match(html,/result\.data\?\.ok===false/);
assert.match(html,/attemptsRemaining/);
console.log("Motorcycle parcel delivery tracking, persisted PIN attempts and five-try lockout checks passed.");
