import fs from "node:fs";
import assert from "node:assert/strict";
const html=fs.readFileSync(new URL("../index.html",import.meta.url),"utf8");
const migrationDir=new URL("../supabase/migrations/",import.meta.url);
const migrations=fs.readdirSync(migrationDir).filter(x=>x.includes("motorcycle_parcel_delivery")||x.includes("secure_parcel_delivery_pin")||x.includes("persist_parcel_delivery_pin_attempts")||x.includes("parcel_delivery_participant_timeline"));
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

const fix=fs.readFileSync(new URL("../supabase/migrations/20261223083300_persist_parcel_delivery_pin_attempts.sql",import.meta.url),"utf8");
assert.match(fix,/return jsonb_build_object\([\s\S]*'PIN_MISMATCH'/);
assert.match(fix,/return jsonb_build_object\([\s\S]*'PIN_LOCKED'/);
assert.match(fix,/pin_attempts=least\(pin_attempts\+1,5\)/);
assert.doesNotMatch(fix,/update private\.parcel_delivery_state[\s\S]*pin_attempts[\s\S]*raise exception 'Recipient delivery PIN does not match'/);
assert.match(html,/result\.data\?\.ok===false/);
assert.match(html,/attemptsRemaining/);\nassert.match(html,/customer_get_parcel_delivery_tracking/);\nassert.match(html,/rider_get_parcel_delivery_tracking/);\nassert.match(html,/Delivery history/);

const timeline=fs.readFileSync(new URL("../supabase/migrations/20261226070000_parcel_delivery_participant_timeline.sql",import.meta.url),"utf8");
for(const fn of ["customer_get_parcel_delivery_tracking","rider_get_parcel_delivery_tracking"]) {
  assert.ok(timeline.includes("function public."+fn+"(p_booking_id uuid)"),"Missing timeline RPC: "+fn);
  assert.ok(timeline.includes("grant execute on function public."+fn+"(uuid) to authenticated"),"Missing authenticated grant: "+fn);
}
assert.match(timeline,/private\.timovo_session_is_active\(\)/);
assert.match(timeline,/b\.customer_id = auth\.uid\(\)/);
assert.match(timeline,/s\.driver_id = auth\.uid\(\)/);
assert.match(timeline,/b\.driver_id = auth\.uid\(\)/);
assert.match(timeline,/d\.verification_status = 'approved'/);
assert.match(timeline,/jsonb_agg\([\s\S]*'event', e\.event_type[\s\S]*'at', e\.created_at/);
assert.doesNotMatch(timeline,/delivery_pin|object_path|uploaded_by|actor_id/i);
assert.match(timeline,/revoke all on function public\.customer_get_parcel_delivery_tracking\(uuid\) from public, anon/i);
assert.match(timeline,/revoke all on function public\.rider_get_parcel_delivery_tracking\(uuid\) from public, anon/i);
console.log("Motorcycle parcel delivery PIN, evidence, claims and participant-scoped timeline contracts passed.");
