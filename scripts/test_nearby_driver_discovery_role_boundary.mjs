import fs from "node:fs";
import assert from "node:assert/strict";

const root = new URL("../", import.meta.url);
const migration = fs.readFileSync(new URL(
  "supabase/migrations/20261226192000_exclude_non_passenger_accounts_from_driver_discovery.sql",
  root
), "utf8");

assert.match(migration, /private\.timovo_session_is_active\(\)/);
assert.match(migration, /Only passenger accounts can discover nearby drivers/);
assert.match(migration, /NOT EXISTS\s*\(\s*SELECT 1 FROM public\.profiles p\s+WHERE p\.id = auth\.uid\(\) AND p\.role = 'customer'/i);
assert.match(migration, /EXISTS\s*\(SELECT 1 FROM public\.admin_users a WHERE a\.user_id = auth\.uid\(\)\)/i);
assert.match(migration, /EXISTS\s*\(SELECT 1 FROM public\.drivers d WHERE d\.id = auth\.uid\(\)\)/i);
assert.match(migration, /REVOKE ALL ON FUNCTION public\.customer_find_nearby_drivers[\s\S]*FROM PUBLIC, anon/i);
assert.match(migration, /GRANT EXECUTE ON FUNCTION public\.customer_find_nearby_drivers[\s\S]*TO authenticated/i);
assert.match(migration, /round\(e\.latitude::numeric, 3\)/);
assert.match(migration, /dp\.updated_at >= pg_catalog\.now\(\) - interval '90 seconds'/);
assert.match(migration, /d\.verification_status = 'approved'/);
assert.match(migration, /public\.driver_has_current_license\(d\.id\)/);
assert.match(migration, /public\.vehicle_has_current_documents\(vv\.id\)/);
assert.match(migration, /NOT EXISTS \([\s\S]*b\.status IN \('accepted','arrived','in_progress'\)/);

console.log("Nearby driver discovery rejects driver/admin accounts, preserves passenger role/session checks, privacy rounding and eligibility gates.");
