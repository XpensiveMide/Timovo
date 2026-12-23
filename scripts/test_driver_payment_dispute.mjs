import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
const sql=readFileSync("supabase/migrations/20261223024500_driver_payment_dispute_intake.sql","utf8").toLowerCase();
const app=readFileSync("index.html","utf8");
for(const part of ["private.timovo_session_is_active()","b.status='completed'","b.driver_id=v_driver","p_issue_type not in","char_length(btrim(coalesce(p_description,''))) not between 10 and 1500","revoke all on function public.driver_open_payment_dispute","to authenticated"])
 assert.ok(sql.includes(part.toLowerCase()),"Missing payment dispute safeguard: "+part);
assert.ok(app.includes('db.rpc("driver_open_payment_dispute"'),"Driver completed-trip screen must submit disputes through the guarded RPC.");
assert.ok(app.includes("Report a payment issue"),"Driver must have a visible payment issue action.");
console.log("Driver payment dispute intake contract tests passed.");
