import assert from "node:assert/strict";
import { readFileSync } from "node:fs";

const migration = readFileSync("supabase/migrations/20270101000500_minimize_route_and_demand_aggregate_disclosure.sql","utf8").toLowerCase();
const app = readFileSync("index.html","utf8");

for (const signature of [
  "create or replace function public.customer_get_fair_fare_guide(",
  "create or replace function public.customer_get_fair_fare_guide_v2("
]) {
  const start = migration.indexOf(signature);
  assert.ok(start >= 0, "Missing FairFare guide privacy correction: " + signature);
  const end = migration.indexOf("$function$;", start);
  const body = migration.slice(start, end);
  assert.ok(body.includes("case when s.n >= 10 then s.n else null end"),
    "Exact route sample count must be hidden below the ten-trip threshold.");
  assert.ok(body.includes("case when s.n >= 10 then round(s.med::numeric, 2) else null end"),
    "FairFare median must remain hidden below the ten-trip threshold.");
}

assert.ok(migration.includes("v_show_counts := v_car >= 3 and v_parcel >= 3 and (v_other = 0 or v_other >= 3)"),
  "Demand counts must be hidden if any category could be inferred below the privacy threshold.");
for (const key of ["total_requests","car_ride_requests","motorcycle_parcel_requests"]) {
  assert.ok(migration.includes("'" + key + "', case when v_show_counts then"),
    "Demand output must gate " + key + " behind the combined privacy check.");
}
assert.ok(app.includes("A guide appears once at least 10 comparable trips are available."),
  "Passenger UI must explain the minimum cohort without disclosing exact small counts.");
assert.ok(!app.includes("guide.sample_count+' of 10 required'"),
  "Passenger UI must not display exact small-cohort sample counts.");
console.log("FairFare sample privacy and demand-pulse differencing checks passed.");
