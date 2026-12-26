import fs from "node:fs";
import assert from "node:assert/strict";

const root = new URL("../", import.meta.url);
const migration = fs.readFileSync(new URL(
  "supabase/migrations/20261226195000_enforce_passenger_and_support_role_boundaries.sql",
  root
), "utf8");

const passengerOnly = [
  "customer_get_parcel_delivery_status",
  "create_my_trip_share",
  "get_my_trip_share_status",
  "revoke_my_trip_share"
];
for (const name of passengerOnly) {
  const start = migration.indexOf("CREATE OR REPLACE FUNCTION public." + name);
  assert.notEqual(start, -1, name + " definition exists");
  const next = migration.indexOf("CREATE OR REPLACE FUNCTION public.", start + 1);
  const block = migration.slice(start, next === -1 ? migration.length : next);
  assert.match(block, /private\.timovo_session_is_active\(\)/, name + " active session");
  assert.match(block, /public\.drivers d WHERE d\.id = v_user/, name + " driver exclusion");
  assert.match(block, /public\.admin_users a WHERE a\.user_id = v_user/, name + " admin exclusion");
  assert.match(block, /public\.profiles p WHERE p\.id = v_user AND p\.role = 'customer'/, name + " passenger profile");
}
const parcel = migration.slice(
  migration.indexOf("CREATE OR REPLACE FUNCTION public.customer_get_parcel_delivery_status"),
  migration.indexOf("CREATE OR REPLACE FUNCTION public.create_my_trip_share")
);
assert.match(parcel, /'deliveryPin'/);
assert.match(parcel, /b\.customer_id = v_user/);

const supportNames = ["customer_list_support_cases", "customer_send_support_message"];
for (const name of supportNames) {
  const start = migration.indexOf("CREATE OR REPLACE FUNCTION public." + name);
  const next = migration.indexOf("CREATE OR REPLACE FUNCTION public.", start + 1);
  const block = migration.slice(start, next === -1 ? migration.length : next);
  assert.match(block, /public\.admin_users a WHERE a\.user_id = v_user/, name + " admin exclusion");
  assert.doesNotMatch(block, /public\.drivers d WHERE d\.id = v_user/, name + " retains legitimate driver support access");
}
assert.match(migration, /t\.customer_id = v_user/);
assert.match(migration, /b\.customer_id = v_user/);
assert.match(migration, /FROM PUBLIC, anon/);
assert.match(migration, /TO authenticated/);

console.log("Parcel PIN and trip-share controls enforce passenger identity; general support remains available to non-admin drivers and passengers.");
