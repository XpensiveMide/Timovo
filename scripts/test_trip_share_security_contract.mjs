import fs from "node:fs";
import assert from "node:assert/strict";

const root = new URL("../", import.meta.url);
const migrations = new URL("supabase/migrations/", root);
const names = fs.readdirSync(migrations);
const originalName = names.find(n => n.endsWith("_expiring_live_trip_shares.sql"));
assert.ok(originalName, "Missing expiring live trip share migration");
const original = fs.readFileSync(new URL(originalName, migrations), "utf8");

assert.match(original, /b\.customer_id\s*=\s*v_user/);
assert.match(original, /v_booking\.status\s+not\s+in\s*\('accepted','arrived','in_progress'\)/i);
assert.match(original, /p_duration_minutes\s*<\s*15/);
assert.match(original, /p_duration_minutes\s*>\s*120/);
assert.match(original, /v_recent\s*>=\s*20/);
assert.match(original, /set revoked_at\s*=\s*pg_catalog\.now\(\)/i);
assert.match(original, /extensions\.gen_random_bytes\(32\)/);
assert.match(original, /extensions\.digest\(v_token,'sha256'\)/);
assert.match(original, /token_hash\s+bytea\s+not\s+null\s+unique/i);
assert.match(original, /p_token\s*!~\s*'\^\[a-f0-9\]\{64\}\$'/);
assert.match(original, /t\.token_hash\s*=\s*extensions\.digest\(p_token,'sha256'\)/);
assert.match(original, /t\.revoked_at\s+is\s+null/);
assert.match(original, /t\.expires_at\s*>\s*pg_catalog\.now\(\)/);
assert.match(original, /b\.status\s+in\s*\('accepted','arrived','in_progress'\)/i);
const payload = original.slice(original.indexOf("'trip',pg_catalog.jsonb_build_object"), original.indexOf("'location',case"));
for (const forbidden of ["phone", "email", "driver_id", "customer_id", "plate", "full_name"]) {
  assert.doesNotMatch(payload, new RegExp(forbidden, "i"));
}
assert.match(original, /v_location\.updated_at\s+>=\s+pg_catalog\.now\(\)\s*-\s*interval\s+'120 seconds'/i);
assert.match(original, /v_location\.updated_at\s+<=\s*pg_catalog\.now\(\)\s*\+\s*interval\s+'30 seconds'/i);

assert.ok(original.includes("revoke all on function public.create_my_trip_share(uuid,integer) from public,anon"));
assert.ok(original.includes("grant execute on function public.create_my_trip_share(uuid,integer) to authenticated"));
assert.ok(original.includes("revoke all on function public.get_my_trip_share_status(uuid) from public,anon"));
assert.ok(original.includes("grant execute on function public.get_my_trip_share_status(uuid) to authenticated"));
assert.ok(original.includes("revoke all on function public.revoke_my_trip_share(uuid) from public,anon"));
assert.ok(original.includes("grant execute on function public.revoke_my_trip_share(uuid) to authenticated"));
const rateName = names.find(n => n.endsWith("_public_trip_share_rate_limit.sql"));");
  assert.match(original, new RegExp("revoke all on function " + escaped + " from public,anon", "i"));
  assert.match(original, new RegExp("grant execute on function " + escaped + " to authenticated", "i"));
}
const rateName = names.find(n => n.endsWith("_public_trip_share_rate_limit.sql"));
assert.ok(rateName, "Missing public trip-share rate-limit migration");
const rate = fs.readFileSync(new URL(rateName, migrations), "utf8");
assert.match(rate, /token_hash\s+bytea\s+primary key/i);
assert.match(rate, /v_count\s*<=\s*12/i);
assert.match(rate, /interval\s+'1 minute'/i);
assert.match(rate, /updated_at\s*<\s*v_now\s*-\s*interval\s+'24 hours'/i);
assert.match(rate, /limit\s+100\s+for update skip locked/i);
assert.match(rate, /revoke all on function public\.consume_public_trip_share_rate_limit\(bytea\) from public, anon, authenticated/i);
assert.match(rate, /grant execute on function public\.consume_public_trip_share_rate_limit\(bytea\) to service_role/i);
const cutoverName = names.find(n => n.endsWith("_retire_direct_public_trip_share_rpc.sql"));
assert.ok(cutoverName, "Missing staged public trip-share RPC cutover migration");
const cutover = fs.readFileSync(new URL(cutoverName, migrations), "utf8");
assert.match(cutover, /revoke all on function public\\.get_public_trip_share\\(text\\) from public, anon, authenticated/i);
assert.match(cutover, /grant execute on function public\\.get_public_trip_share\\(text\\) to service_role/i);

const edge = fs.readFileSync(new URL("supabase/functions/public-trip-share/index.ts", root), "utf8");
assert.match(edge, /consume_public_trip_share_rate_limit/);
assert.match(edge, /get_public_trip_share/);
assert.match(edge, /Cache-Control.*no-store/i);
assert.match(edge, /,\s*429,\s*origin/);
assert.match(edge, /p_token_hash:\s*tokenHashHex/);
assert.doesNotMatch(edge, /console\.(log|info|warn|error).*token/i);

const config = fs.readFileSync(new URL("supabase/config.toml", root), "utf8");
assert.match(config, /\[functions\.public-trip-share\]\s*verify_jwt\s*=\s*false/);
const page = fs.readFileSync(new URL("trip-share.html", root), "utf8");
assert.match(page, /functions\/v1\/public-trip-share/);
assert.doesNotMatch(page, /\/rest\/v1\/rpc\/get_public_trip_share/);
assert.match(page, /15000/);
assert.match(page, /apikey.*SUPABASE_KEY/);

console.log("TIMOVO protected public trip-share contracts passed.");
