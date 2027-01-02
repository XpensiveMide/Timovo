import fs from "node:fs";
import assert from "node:assert/strict";

const html = fs.readFileSync(new URL("../index.html", import.meta.url), "utf8");
const refundRpcMigration = fs.readFileSync(new URL("../supabase/migrations/20261229170000_require_active_session_for_refund_rpcs.sql", import.meta.url), "utf8");
for (const fn of ["customer_request_trip_refund", "admin_list_trip_refund_requests", "admin_decide_trip_refund"]) {
  const start = refundRpcMigration.indexOf(`FUNCTION public.${fn}`);
  assert.ok(start >= 0, `Active-session refund migration must replace ${fn}`);
  const body = refundRpcMigration.slice(start, refundRpcMigration.indexOf("$function$;", start) + "$function$;".length);
  assert.match(body, /private\.timovo_session_is_active\(\)/, `${fn} must require an active TIMOVO session`);
}
const refundCondition = html.match(/if\(item\.status==="cancelled"&&\[([^\]]+)\]\.includes\(paymentByBooking\.get\(item\.id\)\?\.status\)\)\{/);
assert.ok(refundCondition, "Cancelled booking refund status block must exist");
const supportedStates = refundCondition[1].replaceAll('"', "").split(",").map(value => value.trim());
for (const state of ["succeeded", "partially_refunded", "refunded"]) {
  assert.ok(supportedStates.includes(state), `Cancelled booking refund UI must include ${state} payments`);
}
for (const state of ["requested", "approved", "processing", "pending", "needs_attention", "rejected", "failed", "processed"]) {
  assert.ok(html.includes(`${state}:`), `Refund status label missing for ${state}`);
}
assert.match(html, /Refund status:/);
assert.match(html, /Request payment refund/);
console.log("Cancelled-booking refund status visibility covers succeeded, partially refunded and fully refunded payment states.");
