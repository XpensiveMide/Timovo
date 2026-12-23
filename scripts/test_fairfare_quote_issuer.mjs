import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
const source = readFileSync("supabase/functions/fairfare-quote/index.ts","utf8");
for (const part of [
  "ORS_USER_COORDINATES_APPROVED",
  "ORS_LICENSE_APPROVED",
  "ORS_PRIVACY_NOTICE_PUBLISHED",
  "FAIRFARE_COMMISSION_RATE",
  "SUPABASE_SERVICE_ROLE_KEY",
  "fairfare_consume_route_quota",
  "timovo_validate_active_session",
  "booking.pickup_latitude",
  "booking.destination_latitude",
  "vehicle_cost_profiles",
  "trip_time_buffer_minutes === null",
  "fuel_buffer_percent === null",
  "trip_time_buffer_minutes",
  "fuel_buffer_percent",
  "estimatedDurationWithBuffer",
  "bufferedFuelConsumption",
  "fairfare_fuel_prices",
  "fairfare_store_quote",
  "expires_at:expiresAt",
  "service_type !== \"ride\"",
  "vehicle_type",
  "No protected fare was issued"
]) assert.ok(source.includes(part), `Missing quote issuer safeguard: ${part}`);
assert.ok(!source.includes("admin.schema(\"private\")"), "Private schema must not be accessed through exposed PostgREST schema.");
console.log("FairFare quote issuer contract tests passed.");
