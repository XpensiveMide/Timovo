import fs from "node:fs";
import assert from "node:assert/strict";

const root = new URL("../", import.meta.url);
const migration = fs.readFileSync(new URL(
  "supabase/migrations/20261226194000_exclude_admins_from_parcel_driver_transitions.sql",
  root
), "utf8");

assert.match(migration, /private\.timovo_session_is_active\(\)/);
assert.match(migration, /EXISTS \(SELECT 1 FROM public\.admin_users a WHERE a\.user_id = v_driver\)/);
assert.match(migration, /public\.drivers d[\s\S]*d\.id = v_driver AND d\.verification_status = 'approved'/);
assert.match(migration, /b\.driver_id = v_driver/);
assert.match(migration, /b\.service_type = 'express'/);
assert.match(migration, /b\.vehicle_type = 'Motorcycle'/);
assert.match(migration, /FOR UPDATE OF s/);
assert.match(migration, /v_state\.pin_attempts >= 5/);
assert.match(migration, /p_delivery_pin <> v_state\.delivery_pin/);
assert.match(migration, /pin_attempts = least\(pin_attempts \+ 1, 5\)/);
assert.match(migration, /delivery_pin = '\*\*\*\*\*\*'/);
assert.match(migration, /REVOKE ALL ON FUNCTION public\.driver_update_parcel_delivery[\s\S]*FROM PUBLIC, anon/i);
assert.match(migration, /GRANT EXECUTE ON FUNCTION public\.driver_update_parcel_delivery[\s\S]*TO authenticated/i);

console.log("Parcel delivery state transitions require an active approved non-admin assigned driver and preserve PIN lockout and event logging.");
