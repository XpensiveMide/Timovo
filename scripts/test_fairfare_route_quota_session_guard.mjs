import assert from "node:assert/strict";
import { readFileSync } from "node:fs";

const migration = readFileSync(new URL("../supabase/migrations/20261225230000_require_active_session_for_fairfare_route_quota.sql", import.meta.url), "utf8");
assert.match(migration, /create or replace function public\.fairfare_consume_route_quota\(\)/i);
assert.match(migration, /security definer/i);
assert.match(migration, /set search_path = ''/i);
assert.match(migration, /v_user_id is null or not private\.timovo_session_is_active\(\)/i,
  "Direct quota RPC calls must reject missing or revoked device sessions");
assert.match(migration, /using errcode = '42501'/i);
assert.match(migration, /insert into private\.fairfare_route_rate_limits/i);
assert.match(migration, /where current_limit\.window_start < clock_timestamp\(\) - interval '1 minute'/i);
assert.match(migration, /return v_count <= 10/i, "Preserve the existing per-user ten-request rolling limit");
assert.match(migration, /revoke all on function public\.fairfare_consume_route_quota\(\) from public, anon/i);
assert.match(migration, /grant execute on function public\.fairfare_consume_route_quota\(\) to authenticated/i);
console.log("FairFare direct quota RPC active-session guard tests passed.");
