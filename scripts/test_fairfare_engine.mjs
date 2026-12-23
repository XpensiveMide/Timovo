import assert from "node:assert/strict";
import { createRequire } from "node:module";
const require = createRequire(import.meta.url);
const { calculate } = require("../fairfare-engine.js");

const now = Date.now();
const result = calculate({
  serviceType: "car_ride",
  now,
  route: {
    source: "test-routing-provider",
    updatedAt: new Date(now - 5 * 60000).toISOString(),
    distanceKm: 20,
    durationMin: 60,
    traffic: { updatedAt: new Date(now - 5 * 60000).toISOString(), fuelMultiplier: 1.1 },
    roadCondition: { updatedAt: new Date(now - 5 * 60000).toISOString(), costMultiplier: 1.2 },
    tollsAndFees: 100
  },
  vehicle: { litresPer100Km: 10 },
  costs: {
    maintenancePerKm: 25,
    depreciationPerKm: 20,
    driverTimeValuePerHour: 1500,
    targetDriverEarnings: 2500,
    tripOverhead: 100
  },
  market: {
    fuel: { pricePerLitre: 1000, updatedAt: new Date(now - 3600000).toISOString() },
    maintenanceIndex: { multiplier: 1.25, updatedAt: new Date(now - 3600000).toISOString() },
    fuelFallbackPerLitre: 900
  },
  commissionRate: 0.08
});

assert.equal(result.currency, "NGN");
assert.equal(result.fareFloorReady, true);
assert.equal(result.protectsDriverFloor, true);
assert.ok(result.driverNetAtMinimum >= result.driverRequiredNet);
assert.equal(result.costBreakdown.fuel, 2640);
assert.equal(result.costBreakdown.trafficFuelMultiplier, 1.1);
assert.equal(result.costBreakdown.roadFuelMultiplier, 1.2);
assert.equal(result.costBreakdown.maintenanceIndex, 1.25);
assert.equal(result.costBreakdown.maintenanceAndDepreciation, 1350);
assert.equal(result.warnings.length, 0);

const delivery = calculate({
  serviceType: "motorcycle_delivery",
  now,
  route: {
    source: "test-routing-provider",
    updatedAt: new Date(now - 5 * 60000).toISOString(),
    distanceKm: 5,
    durationMin: 25
  },
  vehicle: { litresPer100Km: 3 },
  costs: {
    maintenancePerKm: 12,
    depreciationPerKm: 8,
    driverTimeValuePerHour: 800,
    targetDriverEarnings: 500,
    tripOverhead: 0
  },
  market: { fuel: { pricePerLitre: 950, updatedAt: new Date(now - 3600000).toISOString() } },
  delivery: { handlingCost: 100, sizeWeightSurcharge: 150 },
  commissionRate: 0.08
});
assert.equal(delivery.fareFloorReady, true);
assert.equal(delivery.protectsDriverFloor, true);
assert.equal(delivery.costBreakdown.deliveryHandling, 250);
assert.ok(delivery.warnings.length >= 2);

const incompleteProfile = calculate({
  serviceType: "car_ride",
  now,
  route: {
    source: "test-routing-provider",
    updatedAt: new Date(now - 5 * 60000).toISOString(),
    distanceKm: 5,
    durationMin: 20
  },
  vehicle: { litresPer100Km: 0 },
  costs: {
    maintenancePerKm: 0,
    depreciationPerKm: 0,
    driverTimeValuePerHour: 0,
    tripOverhead: 0,
    targetDriverEarnings: 0
  },
  market: { fuel: { pricePerLitre: 1000, updatedAt: new Date(now - 3600000).toISOString() } }
});
assert.equal(incompleteProfile.fareFloorReady, false);
assert.equal(incompleteProfile.protectsDriverFloor, false);

assert.throws(() => calculate({ serviceType: "unknown", route: { distanceKm: 1 } }));
assert.throws(() => calculate({ serviceType: "car_ride", route: { distanceKm: 0 } }));
console.log("FairFare engine tests passed.");
