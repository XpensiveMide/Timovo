import fs from "node:fs";
import assert from "node:assert/strict";

const html = fs.readFileSync(new URL("../index.html", import.meta.url), "utf8");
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
