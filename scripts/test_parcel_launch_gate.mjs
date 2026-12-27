#!/usr/bin/env node
// Static launch-gate checks for TIMOVO Express. These do not replace server-side authorization.
import assert from "node:assert/strict";
import fs from "node:fs";

const html = fs.readFileSync(new URL("../index.html", import.meta.url), "utf8");
const card = html.match(/<button class="service" data-service="express"[^>]*>[\s\S]*?<\/button>/);
assert.ok(card, "TIMOVO Express service card must exist");
assert.match(card[0], /\bdisabled\b/, "TIMOVO Express must be unavailable before approvals");
assert.match(card[0], /aria-disabled="true"/, "disabled service must be announced accessibly");
assert.match(card[0], /Available after licensing and safety approvals/,
  "customer-facing reason for the service gate must be visible");
assert.match(html,
  /if\(selectedService==="express"\)\{\s*message\("bookingMessage","TIMOVO Express is not accepting bookings yet\./,
  "booking submission must fail closed if Express is selected programmatically");
console.log("PASS: Express service card is disabled");
console.log("PASS: accessible disabled state and approval explanation are present");
console.log("PASS: booking submission blocks Express before confirmation or database writes");
console.log("LIMIT: backend/RPC authorization must independently enforce this gate before any launch");
