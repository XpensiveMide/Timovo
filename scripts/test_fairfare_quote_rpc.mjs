import assert from "node:assert/strict";
import { readFileSync } from "node:fs";

const migration = readFileSync(
  "supabase/migrations/20261223015100_fairfare_quote_enforced_offer_rpc.sql",
  "utf8"
);

const required = [
  "driver_submit_fare_offer_with_quote",
  "private.fairfare_quotes",
  "q.booking_id = p_booking_id",
  "q.driver_id = v_driver_id",
  "q.vehicle_id = p_vehicle_id",
  "v_quote.consumed_at is not null",
  "v_quote.expires_at <= pg_catalog.now()",
  "p_offered_fare < v_quote.minimum_passenger_fare",
  "for update",
  "consumed_at = pg_catalog.now()",
  "consumed_offer_id = v_offer_id",
  "private.timovo_session_is_active()",
  "public.driver_has_current_license(v_driver_id)",
  "public.vehicle_has_current_documents(v.id)",
  "grant execute on function public.driver_submit_fare_offer_with_quote(uuid,numeric,uuid,uuid) to authenticated",
  "from public, anon"
];
for (const fragment of required) {
  assert.ok(migration.toLowerCase().includes(fragment.toLowerCase()), `Missing quote enforcement contract: ${fragment}`);
}
assert.ok(!/grant execute on function[^;]+to anon/i.test(migration), "Anonymous users must not execute quote submission.");
console.log("FairFare quote-enforced offer RPC contract tests passed.");

const serviceMatchMigration=readFileSync("supabase/migrations/20261223054500_match_fairfare_quote_to_booking_service.sql","utf8").toLowerCase();
for(const fragment of ["v_booking.service_type = 'ride'","v_quote.service_type = 'car_ride'","v_booking.service_type = 'express'","v_booking.vehicle_type)) = 'motorcycle'","v_quote.service_type = 'motorcycle_delivery'","fairfare quote service does not match"])
 assert.ok(serviceMatchMigration.includes(fragment),"Missing quote-to-service binding: "+fragment);
