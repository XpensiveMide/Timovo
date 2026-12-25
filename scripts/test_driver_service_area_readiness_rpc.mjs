import fs from "node:fs";
import assert from "node:assert/strict";

const root = new URL("../", import.meta.url);
const migration = fs.readFileSync(
  new URL("supabase/migrations/20261225270000_driver_service_area_readiness_rpc.sql", root),
  "utf8",
);
const html = fs.readFileSync(new URL("index.html", root), "utf8");

// The RPC must be a narrow, authenticated, active-session read for the
// requesting driver's own service-area readiness only.
assert.match(migration, /returns jsonb[\s\S]*?language plpgsql[\s\S]*?stable[\s\S]*?security definer[\s\S]*?set search_path to ''/i);
assert.match(migration, /auth\.uid\(\) is null or not private\.timovo_session_is_active\(\)/);
assert.match(migration, /where id = auth\.uid\(\)/);
assert.match(migration, /if not found then[\s\S]*?Driver profile not found/i);

// Service area lookup is restricted to Nigeria and the driver's own state/city.
assert.match(migration, /sc\.country='Nigeria'/);
assert.match(migration, /lower\(btrim\(sc\.state\)\)=lower\(btrim\(coalesce\(v_driver\.operating_state,''\)\)\)/);
assert.match(migration, /lower\(btrim\(sc\.city\)\)=lower\(btrim\(coalesce\(v_driver\.operating_city,''\)\)\)/);

// Car rides and motorcycle parcels have separate compliance snapshots and
// separate approved, currently documented vehicle requirements.
assert.match(migration, /timovo_service_area_compliance_snapshot\(v_city_id,'car_ride'\)/);
assert.match(migration, /timovo_service_area_compliance_snapshot\(v_city_id,'motorcycle_parcel'\)/);
assert.match(migration, /v\.vehicle_type='car'[\s\S]*?v\.verification_status='approved'[\s\S]*?vehicle_has_current_documents\(v\.id\)/);
assert.match(migration, /v\.vehicle_type='motorcycle'[\s\S]*?v\.verification_status='approved'[\s\S]*?vehicle_has_current_documents\(v\.id\)/);
assert.match(migration, /'ready',coalesce\(\(v_car_snapshot->>'ready'\)::boolean,false\) and v_has_car and coalesce\(v_city_active,false\)/);
assert.match(migration, /'ready',coalesce\(\(v_parcel_snapshot->>'ready'\)::boolean,false\) and v_has_motorcycle and coalesce\(v_city_active,false\)/);

// Do not expose compliance evidence, administrator notes or reviewer identities.
for (const forbidden of ["reviewer_notes", "evidence_url", "verified_by", "verified_at", "review_updated_by"]) {
  assert.ok(!migration.includes("'" + forbidden + "'"), "RPC must not return " + forbidden);
}
assert.match(migration, /revoke all on function public\.driver_service_area_readiness\(\) from public,anon/i);
assert.match(migration, /grant execute on function public\.driver_service_area_readiness\(\) to authenticated/i);

// Driver UI must fail closed if the server-side readiness RPC is unavailable.
assert.match(html, /db\.rpc\("driver_service_area_readiness"\)/);
assert.match(html, /serviceAreaReadinessError/);
assert.match(html, /serviceAreaReadiness\?\.car_ride\?\.ready===true/);
assert.match(html, /serviceAreaReadiness\?\.motorcycle_parcel\?\.ready===true/);
assert.match(html, /!serviceAreaReadinessError && hasIndependentlyApprovedService/);

console.log("TIMOVO driver service-area readiness RPC privacy and fail-closed contracts passed.");
