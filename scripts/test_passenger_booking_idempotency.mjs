import fs from "node:fs";
import assert from "node:assert/strict";

const root=new URL("../",import.meta.url);
const html=fs.readFileSync(new URL("index.html",root),"utf8");
const migration=fs.readFileSync(new URL("supabase/migrations/20261227050000_idempotent_passenger_booking_requests.sql",root),"utf8");

assert.match(migration,/create table if not exists public\.passenger_booking_request_keys/i);
assert.match(migration,/revoke insert on public\.bookings from authenticated/i);
assert.match(migration,/drop policy if exists "Passenger accounts create their own pending bookings"/i);
assert.match(migration,/pg_advisory_xact_lock\(pg_catalog\.hashtextextended/);
assert.match(migration,/primary key \(customer_id, request_id\)/i);
assert.match(migration,/create or replace function public\.customer_create_ride_booking/i);
assert.match(migration,/p_vehicle_type not in \('Economy car','Comfort car','Executive car'\)/);
assert.match(migration,/create or replace function public\.customer_create_motorcycle_parcel_booking\s*\(\s*p_request_id uuid/i);
assert.match(migration,/customer_get_booking_request_status/);
assert.equal((migration.match(/pg_advisory_xact_lock/g)||[]).length,3);
assert.equal((migration.match(/on conflict\(customer_id,request_id\) do nothing/gi)||[]).length,2);
assert.equal((migration.match(/v_existing\.payload_fingerprint<>v_fingerprint/g)||[]).length,2);
assert.match(migration,/revoke all on function public\.customer_create_motorcycle_parcel_booking\(text,text,text,text/i);
assert.match(migration,/grant execute on function public\.customer_create_ride_booking/i);
assert.match(migration,/grant execute on function public\.customer_create_motorcycle_parcel_booking\(uuid,text,text,text,text/i);
assert.match(migration,/private\.timovo_session_is_active\(\)/);

assert.match(html,/crypto\.subtle\.digest/);
assert.match(html,/sessionStorage\.setItem\(storageKey/);
assert.match(html,/customer_get_booking_request_status/);
assert.match(html,/db\.rpc\("customer_create_ride_booking"/);
assert.match(html,/db\.rpc\("customer_create_motorcycle_parcel_booking"/);
assert.match(html,/vehicleField\.value="Motorcycle"/);
assert.match(html,/else if\(!\["Economy car","Comfort car","Executive car"\]\.includes\(vehicleField\.value\)\)/);
assert.doesNotMatch(html,/<option>Motorcycle<\/option>/);
assert.match(html,/data-service="logistics" hidden disabled aria-hidden="true" style="display:none"/);
assert.match(html,/data-service="executive" hidden disabled aria-hidden="true" style="display:none"/);
assert.match(html,/data-service="business" hidden disabled aria-hidden="true" style="display:none"/);
assert.match(html,/if\(!\["ride","express"\]\.includes\(selectedService\)\)/);
assert.match(html,/TIMOVO currently accepts car ride bookings and motorcycle parcel deliveries only/);
assert.match(html,/p_request_id:requestKey\.requestId/);
assert.doesNotMatch(html,/db\.from\("bookings"\)\.insert\(booking\)/);
assert.match(html,/Your previous request was already saved/);
assert.match(html,/sessionStorage\.removeItem\(requestKey\.storageKey\)/);

console.log("Passenger ride and parcel booking idempotency contracts passed.");
