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

const migration = fs.readFileSync(new URL("../supabase/migrations/20261227100000_close_parcel_booking_at_database_boundary.sql", import.meta.url), "utf8");
assert.match(migration, /before insert or update of service_type on public\.bookings/i);
assert.match(migration, /lower\(btrim\(coalesce\(new\.service_type,''\)\)\) = 'express'/i);
assert.match(migration, /tg_op = 'INSERT'/i);
assert.match(migration, /errcode = '42501'/i);
assert.match(migration, /revoke all on function[\s\S]*from public, anon, authenticated/i);
console.log("PASS: database launch gate covers direct and RPC booking inserts (source contract)");
console.log("LIMIT: disposable PostgreSQL execution is still required");
