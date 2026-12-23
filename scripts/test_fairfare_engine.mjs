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
    tripOverhead: 100,
    vehicleAccessCostPerTrip: 0,
    tripTimeBufferMinutes: 15,
    fuelBufferPercent: 10,
  },
  market: {
    fuel: { pricePerLitre: 1000, currency: "NGN", source: "verified test source", updatedAt: new Date(now - 3600000).toISOString() },
    maintenanceIndex: { multiplier: 1.25, updatedAt: new Date(now - 3600000).toISOString() },
    fuelFallbackPerLitre: 900
  },
  commissionRate: 0.08
});

assert.equal(result.currency, "NGN");
assert.equal(result.fareFloorReady, true);
assert.equal(result.protectsDriverFloor, true);
assert.ok(result.driverNetAtMinimum >= result.driverRequiredNet);
assert.equal(result.costBreakdown.fuel, 2904);
assert.equal(result.costBreakdown.trafficFuelMultiplier, 1.1);
assert.equal(result.costBreakdown.driverFuelBufferMultiplier, 1.1);
assert.equal(result.costBreakdown.driverTimeBufferMinutes, 15);
assert.equal(result.costBreakdown.driverTime, 1875);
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
    tripOverhead: 0,
    vehicleAccessCostPerTrip: 350,
    tripTimeBufferMinutes: 15,
    fuelBufferPercent: 10,
  },
  market: { fuel: { pricePerLitre: 950, currency: "NGN", source: "verified test source", updatedAt: new Date(now - 3600000).toISOString() } },
  delivery: { handlingCost: 100, sizeWeightSurcharge: 150 },
  commissionRate: 0.08
});
assert.equal(delivery.fareFloorReady, true);
assert.equal(delivery.protectsDriverFloor, true);
assert.equal(delivery.costBreakdown.deliveryHandling, 250);
assert.equal(delivery.costBreakdown.vehicleAccess, 350);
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
    vehicleAccessCostPerTrip: 0,
    tripTimeBufferMinutes: 15,
    fuelBufferPercent: 10,
    targetDriverEarnings: 0
  },
  market: { fuel: { pricePerLitre: 1000, currency: "NGN", source: "verified test source", updatedAt: new Date(now - 3600000).toISOString() } }
});
assert.equal(incompleteProfile.fareFloorReady, false);
assert.equal(incompleteProfile.protectsDriverFloor, false);

assert.throws(() => calculate({ serviceType: "unknown", route: { distanceKm: 1 } }));
assert.throws(() => calculate({ serviceType: "car_ride", route: { distanceKm: 0 } }));

const invalidMissingCost = calculate({
  serviceType: "car_ride",
  now,
  route: {
    source: "test-routing-provider",
    updatedAt: new Date(now - 5 * 60000).toISOString(),
    distanceKm: 5,
    durationMin: 20
  },
  vehicle: { litresPer100Km: 8 },
  costs: {
    maintenancePerKm: null,
    depreciationPerKm: "",
    driverTimeValuePerHour: 1000,
    tripOverhead: 0,
    vehicleAccessCostPerTrip: 0,
    tripTimeBufferMinutes: 15,
    fuelBufferPercent: 10,
    targetDriverEarnings: 1000
  },
  market: { fuel: { pricePerLitre: 1000, currency: "NGN", source: "verified test source", updatedAt: new Date(now - 3600000).toISOString() } }
});
assert.equal(invalidMissingCost.fareFloorReady, false);
assert.equal(invalidMissingCost.protectsDriverFloor, false);

const unsourcedFuel = calculate({
  serviceType: "car_ride",
  now,
  route: {
    source: "test-routing-provider",
    updatedAt: new Date(now - 5 * 60000).toISOString(),
    distanceKm: 5,
    durationMin: 20
  },
  vehicle: { litresPer100Km: 8 },
  costs: {
    maintenancePerKm: 10,
    depreciationPerKm: 10,
    driverTimeValuePerHour: 1000,
    tripOverhead: 0,
    targetDriverEarnings: 1000
  },
  market: { fuel: { pricePerLitre: 1000, updatedAt: new Date(now - 3600000).toISOString() } }
});
assert.equal(unsourcedFuel.fareFloorReady, false);
assert.equal(unsourcedFuel.protectsDriverFloor, false);

for (const commissionRate of [0, 0.08, 0.2, 0.25]) {
  const protectedFare = calculate({
    serviceType: "car_ride",
    now,
    route: {
      source: "test-routing-provider",
      updatedAt: new Date(now - 5 * 60000).toISOString(),
      distanceKm: 7.3,
      durationMin: 31
    },
    vehicle: { litresPer100Km: 8.4 },
    costs: {
      maintenancePerKm: 17.25,
      depreciationPerKm: 22.15,
      driverTimeValuePerHour: 1350,
      tripOverhead: 33.33,
      vehicleAccessCostPerTrip: 0,
      tripTimeBufferMinutes: 15,
      fuelBufferPercent: 10,
      targetDriverEarnings: 1777.77
    },
    market: {
      fuel: { pricePerLitre: 1234.56, currency: "NGN", source: "verified test source", updatedAt: new Date(now - 3600000).toISOString() }
    },
    commissionRate
  });
  assert.equal(protectedFare.fareFloorReady, true);
  assert.ok(protectedFare.driverNetAtMinimum + 1e-9 >= protectedFare.driverRequiredNet, JSON.stringify({ commissionRate, driverNetAtFloor: protectedFare.driverNetAtMinimum, driverRequiredNet: protectedFare.driverRequiredNet, minimumPassengerFare: protectedFare.minimumPassengerFare, platformFeeAtMinimum: protectedFare.platformFeeAtMinimum }));
}

console.log("FairFare engine tests passed.");

const missingVehicleAccessCost = calculate({
  serviceType: "car_ride",
  now,
  route: {
    source: "test-routing-provider",
    updatedAt: new Date(now - 5 * 60000).toISOString(),
    distanceKm: 5,
    durationMin: 20
  },
  vehicle: { litresPer100Km: 8 },
  costs: {
    maintenancePerKm: 10,
    depreciationPerKm: 10,
    driverTimeValuePerHour: 1000,
    tripOverhead: 0,
    targetDriverEarnings: 1000
  },
  market: {
    fuel: { pricePerLitre: 1000, currency: "NGN", source: "verified test source", updatedAt: new Date(now - 3600000).toISOString() }
  }
});
assert.equal(missingVehicleAccessCost.fareFloorReady, false);
assert.equal(missingVehicleAccessCost.protectsDriverFloor, false);
