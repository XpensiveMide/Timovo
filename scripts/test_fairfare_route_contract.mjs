import assert from "node:assert/strict";
import { createRequire } from "node:module";
const require = createRequire(import.meta.url);
const { normalizeRoute, validCoordinates } = require("../fairfare-route-contract.js");

const now = Date.now();
const valid = {
  source: "configured-routing-adapter",
  updatedAt: new Date(now - 5 * 60000).toISOString(),
  origin: { latitude: 7.623, longitude: 5.221 },
  destination: { latitude: 7.700, longitude: 5.300 },
  distanceMeters: 12500,
  durationSeconds: 1800,
  traffic: {
    updatedAt: new Date(now - 2 * 60000).toISOString(),
    durationSeconds: 2400,
    fuelMultiplier: 1.12
  }
};
const route = normalizeRoute(valid, now);
assert.equal(route.distanceKm, 12.5);
assert.equal(route.baseDurationMin, 30);
assert.equal(route.durationMin, 40);
assert.equal(route.traffic.fuelMultiplier, 1.12);
assert.equal(route.warnings.length, 0);
assert.equal(validCoordinates(valid.origin), true);

const staleTraffic = normalizeRoute({
  ...valid,
  traffic: { updatedAt: new Date(now - 2 * 3600000).toISOString(), durationSeconds: 3600 }
}, now);
assert.equal(staleTraffic.durationMin, 30);
assert.equal(staleTraffic.traffic, null);
assert.equal(staleTraffic.warnings.length, 1);

assert.throws(() => normalizeRoute({ ...valid, distanceMeters: 0 }, now), /positive road distance/);
assert.throws(() => normalizeRoute({ ...valid, updatedAt: new Date(now - 25 * 3600000).toISOString() }, now), /stale/);
assert.throws(() => normalizeRoute({ ...valid, origin: { latitude: 200, longitude: 5 } }, now), /coordinates/);
assert.throws(() => normalizeRoute({ ...valid, source: "" }, now), /source identifier/);
const futureTraffic = normalizeRoute({ ...valid, traffic: { updatedAt: new Date(now + 1000).toISOString(), durationSeconds: 1 } }, now);
assert.equal(futureTraffic.traffic, null);
assert.equal(futureTraffic.durationMin, 30);
console.log("FairFare route-contract tests passed.");

import { readFileSync } from "node:fs";
const adapter = readFileSync(new URL("../supabase/functions/fairfare-route/index.ts", import.meta.url), "utf8");
const coordinateGate = adapter.indexOf('Deno.env.get("ORS_USER_COORDINATES_APPROVED") === "true"');
const licenseGate = adapter.indexOf('Deno.env.get("ORS_LICENSE_APPROVED") === "true"');
const noticeGate = adapter.indexOf('Deno.env.get("ORS_PRIVACY_NOTICE_PUBLISHED") === "true"');
const providerFetch = adapter.indexOf('providerResponse = await fetch(API_URL');
assert.ok(coordinateGate >= 0, "Coordinate and data-transfer review must have an explicit approval switch");
assert.ok(licenseGate > coordinateGate, "Route-results licensing must have a separate approval switch");
assert.ok(noticeGate > licenseGate, "Privacy notice publication must have a separate approval switch");
assert.ok(providerFetch > noticeGate, "All approval switches must run before any provider request");
assert.match(adapter, /https:\/\/api\.heigit\.org\/openrouteservice\/v2\/directions\/driving-car\/json/);
assert.match(adapter, /timovo_validate_active_session/);
assert.match(adapter, /verification_status/);
assert.match(adapter, /fairfare_consume_route_quota/);
assert.match(adapter, /body\.serviceType !== "car_ride"/, "Motorcycle delivery must not use the car route profile");
assert.match(adapter, /No fare floor was issued/, "Provider failures must not produce a fare floor");
const outboundStart = adapter.indexOf('body: JSON.stringify({', providerFetch);
const outboundEnd = adapter.indexOf('}),', outboundStart);
const outboundBody = adapter.slice(outboundStart, outboundEnd);
assert.match(outboundBody, /body\.origin\.longitude/);
assert.match(outboundBody, /body\.destination\.latitude/);
assert.doesNotMatch(outboundBody, /email|phone|user_id|account|name/i, "No direct account identifiers may be sent to the routing provider");
console.log("FairFare HeiGIT privacy and provider-adapter checks passed.");


const carQuote = readFileSync(new URL("../supabase/functions/fairfare-quote/index.ts", import.meta.url), "utf8");
const carCoordinateGate = carQuote.indexOf('Deno.env.get("ORS_USER_COORDINATES_APPROVED") === "true"');
const carLicenseGate = carQuote.indexOf('Deno.env.get("ORS_LICENSE_APPROVED") === "true"');
const carNoticeGate = carQuote.indexOf('Deno.env.get("ORS_PRIVACY_NOTICE_PUBLISHED") === "true"');
const carProviderFetch = carQuote.indexOf('routeResponse = await fetch(API_URL');
assert.ok(carCoordinateGate >= 0 && carLicenseGate > carCoordinateGate && carNoticeGate > carLicenseGate,
  "Car fare quotes require three independent ORS approvals");
assert.ok(carProviderFetch > carNoticeGate, "Car route provider must not be contacted before every approval");
assert.ok(carQuote.indexOf('Deno.env.get("ORS_API_KEY")') > carNoticeGate,
  "Car route API key is read only after approval");
assert.match(carQuote, /booking\.service_type !== "ride"/);
assert.match(carQuote, /No protected fare was issued/);

const motorcycleQuote = readFileSync(new URL("../supabase/functions/fairfare-motorcycle-quote/index.ts", import.meta.url), "utf8");
const motoCoordinateGate = motorcycleQuote.indexOf('Deno.env.get("GOOGLE_ROUTES_COORDINATES_APPROVED")==="true"');
const motoBillingGate = motorcycleQuote.indexOf('Deno.env.get("GOOGLE_ROUTES_BILLING_APPROVED")==="true"');
const motoNoticeGate = motorcycleQuote.indexOf('Deno.env.get("GOOGLE_ROUTES_NOTICE_PUBLISHED")==="true"');
const motoProviderFetch = motorcycleQuote.indexOf('const routeResponse=await fetch(ROUTES_URL');
assert.ok(motoCoordinateGate >= 0 && motoBillingGate > motoCoordinateGate && motoNoticeGate > motoBillingGate,
  "Motorcycle quotes require separate coordinate, billing/terms and notice approvals");
assert.ok(motoProviderFetch > motoNoticeGate, "Google Routes must not be contacted before every approval");
assert.ok(motorcycleQuote.indexOf('Deno.env.get("GOOGLE_MAPS_ROUTES_API_KEY")') > motoNoticeGate,
  "Google Routes API key is read only after approval");
assert.match(motorcycleQuote, /travelMode:"TWO_WHEELER"/);
assert.match(motorcycleQuote, /booking\.service_type!==\"express\"/);
assert.match(motorcycleQuote, /No fare was issued/);
console.log("FairFare car and motorcycle provider approval-gate checks passed.");
