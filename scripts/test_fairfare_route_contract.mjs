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
