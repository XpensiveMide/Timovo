import fs from "node:fs";
import assert from "node:assert/strict";

const root = new URL("../", import.meta.url);
const migrations = new URL("supabase/migrations/", root);
const names = fs.readdirSync(migrations);
const name = names.find(n => n.endsWith("_expiring_live_trip_shares.sql"));
assert.ok(name, "Missing expiring live trip share migration");
const sql = fs.readFileSync(new URL(name, migrations), "utf8");

// The passenger alone can create/revoke a link for their assigned active trip.
assert.match(sql, /b\.customer_id\s*=\s*v_user/);
assert.match(sql, /v_booking\.status\s+not\s+in\s*\('accepted','arrived','in_progress'\)/i);
assert.match(sql, /p_duration_minutes\s*<\s*15/);
assert.match(sql, /p_duration_minutes\s*>\s*120/);
assert.match(sql, /v_recent\s*>=\s*20/);
assert.match(sql, /set revoked_at\s*=\s*pg_catalog\.now\(\)/i);

// Only a SHA-256 digest is persisted; the raw 256-bit token is returned once.
assert.match(sql, /extensions\.gen_random_bytes\(32\)/);
assert.match(sql, /extensions\.digest\(v_token,'sha256'\)/);
assert.match(sql, /token_hash\s+bytea\s+not\s+null\s+unique/i);
assert.doesNotMatch(sql, /insert into private\.timovo_trip_share_tokens\s*\([^)]*token\s*,/i);

// Public reads require a 64-character hex token, an unrevoked unexpired link,
// and an active trip. Ended/cancelled trips cannot keep exposing location.
assert.match(sql, /p_token\s*!~\s*'\^\[a-f0-9\]\{64\}\$'/);
assert.match(sql, /t\.token_hash\s*=\s*extensions\.digest\(p_token,'sha256'\)/);
assert.match(sql, /t\.revoked_at\s+is\s+null/);
assert.match(sql, /t\.expires_at\s*>\s*pg_catalog\.now\(\)/);
assert.match(sql, /b\.status\s+in\s*\('accepted','arrived','in_progress'\)/i);

// The shared payload is deliberately minimal and contains no passenger/driver
// name, phone, email, plate, or account identifier.
const payload = sql.slice(sql.indexOf("'trip',pg_catalog.jsonb_build_object"), sql.indexOf("'location',case"));
for (const forbidden of ["phone", "email", "driver_id", "customer_id", "plate", "full_name"]) {
  assert.doesNotMatch(payload, new RegExp(forbidden, "i"), `Trip share payload must not expose ${forbidden}`);
}
assert.match(sql, /v_location\.updated_at\s+>=\s+pg_catalog\.now\(\)\s*-\s*interval\s+'120 seconds'/i);
assert.match(sql, /v_location\.updated_at\s+<=\s+pg_catalog\.now\(\)\s*\+\s*interval\s+'30 seconds'/i);

// Anonymous access is intentional for token holders, but no PUBLIC-wide grant
// exists and the three owner-management RPCs remain authenticated-only.
assert.match(sql, /revoke all on function public\.get_public_trip_share\(text\) from public/i);
assert.match(sql, /grant execute on function public\.get_public_trip_share\(text\) to anon,authenticated/i);
for (const signature of [
  "public.create_my_trip_share(uuid,integer)",
  "public.get_my_trip_share_status(uuid)",
  "public.revoke_my_trip_share(uuid)"
]) {
  const escaped = signature.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
  assert.match(sql, new RegExp(`revoke all on function ${escaped} from public,anon`, "i"));
  assert.match(sql, new RegExp(`grant execute on function ${escaped} to authenticated`, "i"));
}

// The 24-hour per-passenger creation quota must be serialized across bookings.
const quotaMigrationName = names.find(n => n.endsWith("_serialize_trip_share_creation_quota.sql"));
assert.ok(quotaMigrationName, "Missing serialized trip-share quota migration");
const quotaSql = fs.readFileSync(new URL(quotaMigrationName, migrations), "utf8");
assert.ok(quotaSql.includes("pg_catalog.pg_advisory_xact_lock("), "Trip-share quota must use a transaction-scoped lock");
assert.ok(quotaSql.includes("pg_catalog.hashtextextended(v_user::text, 0)"), "Quota lock must be scoped to the passenger");
assert.ok(quotaSql.indexOf("pg_advisory_xact_lock") < quotaSql.indexOf("select count(*)::integer into v_recent"), "Quota lock must be acquired before counting recent links");
assert.ok(quotaSql.includes("if v_recent >= 20 then"), "The 20-link quota must remain enforced");

console.log("TIMOVO expiring, revocable public trip-share security contracts passed.");
