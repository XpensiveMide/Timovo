import fs from "node:fs";
import assert from "node:assert/strict";

const html = fs.readFileSync("index.html", "utf8");
const start = html.indexOf("function addTripSafetyReport(container,bookingId)");
const end = html.indexOf("\nfunction requestCancellationReason", start);
assert.ok(start >= 0 && end > start, "Trip safety report workflow must exist");
const block = html.slice(start, end);

// These values must remain within the live database CHECK constraint.
const allowed = [
  "unsafe_driving", "harassment", "identity_mismatch", "vehicle_condition",
  "payment_dispute", "property_damage", "accident_or_injury", "other"
];
for (const value of allowed) assert.ok(block.includes('"'+value+'"'), "Missing supported safety category: "+value);
assert.match(block, /\["other","Lost property or missing item"\]/);
assert.match(block, /p_category:category\.value/);
assert.match(block, /Only passengers and assigned drivers/ === false ? /never/ : /Only passengers and assigned drivers/); // server authorization is verified separately
assert.match(block, /if\(!isReportCurrent\(\)\)return;/);
assert.match(block, /\.eq\("booking_id",bookingId\)\.eq\("reporter_id",reporterId\)/);
assert.match(block, /catch\(_\)\{\s*if\(isReportCurrent\(\)\)historyList\.textContent=/);
assert.match(block, /Call Nigeria's emergency number 112 first/);
assert.match(block, /TIMOVO does not dispatch emergency responders/);

console.log("Trip safety report contract checks passed.");
