import fs from "node:fs";
import assert from "node:assert/strict";

const migration = fs.readFileSync("supabase/migrations/20261223150000_passenger_vehicle_approval_gate.sql", "utf8");
const html = fs.readFileSync("index.html", "utf8");

assert.match(migration, /create table if not exists private\.timovo_feature_flags/i);
assert.match(migration, /values \('passenger_vehicle_approval',false\)/i);
assert.match(migration, /private\.timovo_passenger_vehicle_approval_enabled\(\)/i);
assert.match(migration, /if not private\.timovo_passenger_vehicle_approval_enabled\(\) then\s+return new;/i);
assert.match(migration, /create table if not exists public\.booking_vehicle_approvals/i);
assert.match(migration, /customer_review_assigned_vehicle\s*\(/i);
assert.match(migration, /customer_get_assigned_vehicle_decision\s*\(/i);
assert.match(migration, /private\.timovo_session_is_active\(\)/i);
assert.match(migration, /customer_id = v_user/i);
assert.match(migration, /v\.verification_status = 'approved'/i);
assert.match(migration, /public\.vehicle_has_current_documents\(id\)/i);
assert.match(migration, /old\.status = 'arrived' and new\.status = 'in_progress'/i);
assert.match(migration, /a\.decision = 'approved'/i);
assert.match(migration, /revoke all on public\.booking_vehicle_approvals from public, anon, authenticated/i);
assert.match(html, /TIMOVO_PASSENGER_VEHICLE_APPROVAL_ENABLED===true/);
assert.match(html, /customer_get_assigned_vehicle_decision/);
assert.match(html, /customer_review_assigned_vehicle/);
assert.match(html, /I approve this vehicle/);
assert.match(html, /Details do not match — cancel trip/);
assert.match(html, /customer_cancel_assigned_booking/);
assert.match(html, /renderAssignedDriverIdentity\(div,item\.id,driverIdentityByBooking\.get\(item\.id\),item\.status\)/);
console.log("Passenger vehicle approval static regression checks passed.");
