import fs from "node:fs";
import assert from "node:assert/strict";

const root = new URL("../", import.meta.url);
const migration = fs.readFileSync(new URL(
  "supabase/migrations/20261226193000_enforce_passenger_role_for_fairfare_guides.sql",
  root
), "utf8");

for (const functionName of ["customer_get_fair_fare_guide", "customer_get_fair_fare_guide_v2"]) {
  const start = migration.indexOf("CREATE OR REPLACE FUNCTION public." + functionName);
  assert.notEqual(start, -1, functionName + " definition exists");
  const next = migration.indexOf("CREATE OR REPLACE FUNCTION public.", start + 1);
  const block = migration.slice(start, next === -1 ? migration.length : next);
  assert.match(block, /private\.timovo_session_is_active\(\)/);
  assert.match(block, /Only passenger accounts can view FairFare market guidance/);
  assert.match(block, /EXISTS \(SELECT 1 FROM public\.admin_users a WHERE a\.user_id = auth\.uid\(\)\)/);
  assert.match(block, /EXISTS \(SELECT 1 FROM public\.drivers d WHERE d\.id = auth\.uid\(\)\)/);
  assert.match(block, /NOT EXISTS \([\s\S]*public\.profiles p[\s\S]*p\.role = 'customer'/);
  assert.match(block, /percentile_cont\(0\.25\)/);
  assert.match(block, /percentile_cont\(0\.50\)/);
  assert.match(block, /percentile_cont\(0\.75\)/);
  assert.match(block, /s\.n >= 10/);
}
assert.match(migration, /REVOKE ALL ON FUNCTION public\.customer_get_fair_fare_guide[\s\S]*FROM PUBLIC, anon/i);
assert.match(migration, /GRANT EXECUTE ON FUNCTION public\.customer_get_fair_fare_guide[\s\S]*TO authenticated/i);
assert.match(migration, /REVOKE ALL ON FUNCTION public\.customer_get_fair_fare_guide_v2[\s\S]*FROM PUBLIC, anon/i);
assert.match(migration, /GRANT EXECUTE ON FUNCTION public\.customer_get_fair_fare_guide_v2[\s\S]*TO authenticated/i);

console.log("FairFare market summaries enforce active passenger identity and retain the ten-trip aggregate privacy threshold.");
