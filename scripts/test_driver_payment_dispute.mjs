import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
const sql=readFileSync("supabase/migrations/20261223024500_driver_payment_dispute_intake.sql","utf8").toLowerCase();
const app=readFileSync("index.html","utf8");
for(const part of ["private.timovo_session_is_active()","b.status='completed'","b.driver_id=v_driver","p_issue_type not in","char_length(btrim(coalesce(p_description,''))) not between 10 and 1500","revoke all on function public.driver_open_payment_dispute","to authenticated"])
 assert.ok(sql.includes(part.toLowerCase()),"Missing payment dispute safeguard: "+part);
assert.ok(app.includes('db.rpc("driver_open_payment_dispute"'),"Driver completed-trip screen must submit disputes through the guarded RPC.");
assert.ok(app.includes("Report a payment issue"),"Driver must have a visible payment issue action.");
console.log("Driver payment dispute intake contract tests passed.");

const migration=readFileSync("supabase/migrations/20261223031000_classify_assigned_trip_cancellation_actor.sql","utf8").toLowerCase();
for(const part of ["new.cancelled_by=old.customer_id","new.cancelled_by=old.driver_id","cancelled_by_role","revoke all on function public.record_driver_cancellation_review"])
 assert.ok(migration.includes(part.toLowerCase()),"Missing cancellation actor audit safeguard: "+part);
assert.ok(app.includes('id="adminDriverProtection"'),"Admin driver protection review queue must exist.");
assert.ok(app.includes('db.from("driver_cancellation_reviews").update'),"Admins must be able to record cancellation review outcomes.");
assert.ok(app.includes('db.from("driver_payment_disputes").update'),"Admins must be able to resolve payment disputes.");

const mfaMigration=readFileSync("supabase/migrations/20261223032000_require_admin_mfa_for_driver_protection_reviews.sql","utf8").toLowerCase();
assert.ok((mfaMigration.match(/auth\.jwt\(\)->>'aal'/g)||[]).length>=2,"Admin review policies must require MFA AAL2.");
