import fs from "node:fs";
import assert from "node:assert/strict";
const root=new URL("../",import.meta.url);
const migration=fs.readFileSync(new URL("supabase/migrations/20270102000100_block_booking_creation_without_service_compliance.sql",root),"utf8");
const app=fs.readFileSync(new URL("index.html",root),"utf8");
const fixture=fs.readFileSync(new URL("supabase/tests/booking_creation_service_compliance_test.sql",root),"utf8");
const parcelRpc=fs.readFileSync(new URL("supabase/migrations/20261230150000_require_compliance_before_motorcycle_parcel_booking.sql",root),"utf8");

assert.match(migration,/create or replace function private\.timovo_guard_booking_creation_service_area\(\)/i);
assert.match(migration,/before insert on public\.bookings/i);
assert.match(migration,/private\.timovo_service_area_dispatch_approved\(/);
assert.match(migration,/v_mode := 'car_ride'/);
assert.match(migration,/v_mode := 'motorcycle_parcel'/);
assert.match(migration,/revoke all on function private\.timovo_guard_booking_creation_service_area\(\)[\s\S]*?from public, anon, authenticated/i);
assert.match(app,/customer_create_motorcycle_parcel_booking/);
assert.match(app,/<select id="vehicle">\\s*<option>Economy car<\\/option>/,"Default Ride booking must start with a car, not a motorcycle");
assert.match(app,/else if\\(vehicleField\\.value==="Motorcycle"\\)vehicleField\\.value="Economy car"/,"Switching from Express back to Ride must restore a valid car selection");

assert.match(parcelRpc,/timovo_service_area_dispatch_approved\(p_city,p_state,'motorcycle_parcel'\)/);
assert.ok(parcelRpc.indexOf("timovo_service_area_dispatch_approved(p_city,p_state,'motorcycle_parcel')") < parcelRpc.indexOf("insert into public.bookings"),"Parcel RPC must check compliance before creating its booking");
assert.match(parcelRpc,/values\([\s\S]*?'express'[\s\S]*?'Motorcycle'[\s\S]*?'pending'/);
assert.match(migration,/before insert on public\.bookings/i,"The common database trigger must also guard the parcel RPC's booking insert");

assert.match(app,/db\.from\("bookings"\)\.insert\(booking\)/);
assert.match(app,/bookingErrorText\.includes\("TIMOVO is not accepting this service in this city yet"\)/);
assert.match(app,/Your request was not created\. Please choose an approved service area/);
assert.match(app,/Refresh My bookings before trying again to avoid creating a duplicate request/);
assert.ok(fixture.indexOf("\\gexec") < fixture.indexOf("begin;"),"Supabase-like roles must be created with psql before the rollback transaction");
assert.match(fixture,/\\ir \.\.\/migrations\/20270102000100_block_booking_creation_without_service_compliance\.sql/);
console.log("TIMOVO booking creation service-area compliance contract passed.");
