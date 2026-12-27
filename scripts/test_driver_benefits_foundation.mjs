import fs from "node:fs";
import assert from "node:assert/strict";
const html=fs.readFileSync(new URL("../index.html",import.meta.url),"utf8");
const migration=fs.readFileSync(new URL("../supabase/migrations/20261227061000_driver_benefits_disabled_foundation.sql",import.meta.url),"utf8");
for(const part of [
 "driver_benefits_program","enabled boolean not null default false check (enabled=false)",
 "driver_benefits_accounts","driver_benefits_ledger","points_delta bigint not null check(points_delta<>0)",
 "revoke all on public.driver_benefits_ledger from public,anon,authenticated",
 "revoke update,delete,truncate,references,trigger on public.driver_benefits_ledger from service_role",
 "driver_benefits_ledger_immutable","driver_get_benefits_summary",
 "private.timovo_session_is_active()","public.drivers","public.admin_users",
 "No points, cash bonuses, gifts or welfare credits are currently active or redeemable",
 "grant execute on function public.driver_get_benefits_summary() to authenticated"
]) assert.ok(migration.includes(part),"Missing driver benefits safeguard: "+part);
assert.match(html,/id="driverBenefitsSummary"/);
assert.match(html,/driver_get_benefits_summary/);
assert.match(html,/Benefits & welfare/);
assert.match(html,/Nothing is promised or payable until a programme is formally funded, published and activated/);
assert.match(html,/Points are separate from trip earnings and are not cash or payout funds/);
console.log("Driver benefits foundation and truthful dashboard status checks passed.");
