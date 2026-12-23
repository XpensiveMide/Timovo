import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
const app=readFileSync("index.html","utf8");
const admin=readFileSync("supabase/migrations/20261223025500_admin_mfa_driver_protection_review_workflow.sql","utf8").toLowerCase();
const payout=readFileSync("supabase/migrations/20261223030000_store_driver_payment_resolution_reference.sql","utf8").toLowerCase();
for(const token of ["private.timovo_session_is_active()","coalesce(auth.jwt()->>'aal','aal1')<>'aal2'","public.admin_users","revoke all on function public.admin_list_driver_cancellation_reviews","revoke all on function public.admin_review_driver_cancellation","revoke all on function public.admin_list_driver_payment_disputes"])
 assert.ok(admin.includes(token.toLowerCase()),"Missing admin MFA safeguard: "+token);
assert.ok(payout.includes("p_status='resolved_driver_paid' and char_length(btrim(coalesce(p_resolution_reference,'')))<5"),"Paid resolution must require a transfer reference.");
assert.ok(payout.includes("resolution_reference=case when p_status='resolved_driver_paid'"),"Transfer reference must be stored.");
assert.ok(app.includes('db.rpc("admin_list_driver_cancellation_reviews"'),"Admin cancellation queue is not wired.");
assert.ok(app.includes('db.rpc("admin_list_driver_payment_disputes"'),"Admin payment dispute queue is not wired.");
assert.ok(app.includes('db.rpc("admin_review_driver_cancellation"'),"Admin cancellation review is not wired.");
assert.ok(app.includes('db.rpc("admin_review_driver_payment_dispute"'),"Admin payment review is not wired.");
assert.ok(app.includes("adminDriverProtectionDetails?.addEventListener"),"Queue should load on deliberate expansion.");
assert.ok(app.includes("driverProtectionStatus.textContent=\"Administrator MFA verification required.\""),"Admin private review queue must clear when access locks.");
console.log("Admin driver protection review contract tests passed.");
