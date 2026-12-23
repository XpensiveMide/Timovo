/**
 * TIMOVO FairFare Intelligence — deterministic pricing core.
 *
 * This module deliberately does not fetch or invent live market data.
 * Callers must supply timestamped, sourced inputs from routing and approved
 * local operating-cost feeds. Missing/stale inputs are surfaced as warnings.
 *
 * Driver protection invariant:
 * driverNetAfterCommission >= estimatedOperatingCost + targetDriverEarnings
 * at the recommended floor, before any separately disclosed statutory taxes.
 */
(function (root) {
  "use strict";

  const clamp = (value, min, max) => Math.min(max, Math.max(min, value));
  const number = (value, fallback = 0) =>
    Number.isFinite(Number(value)) ? Number(value) : fallback;

  function freshness(input, now, maxAgeHours) {
    if (!input || !input.updatedAt) return { fresh: false, ageHours: null };
    const ageMs = now - Date.parse(input.updatedAt);
    if (!Number.isFinite(ageMs) || ageMs < 0) {
      return { fresh: false, ageHours: null };
    }
    const ageHours = ageMs / 3600000;
    return { fresh: ageHours <= maxAgeHours, ageHours };
  }

  function calculate(input) {
    if (!input || !["car_ride", "motorcycle_delivery"].includes(input.serviceType)) {
      throw new TypeError("serviceType must be car_ride or motorcycle_delivery");
    }

    const now = number(input.now, Date.now());
    const warnings = [];
    const route = input.route || {};
    const vehicle = input.vehicle || {};
    const costs = input.costs || {};
    const market = input.market || {};
    const isDelivery = input.serviceType === "motorcycle_delivery";

    const distanceKm = Math.max(0, number(route.distanceKm));
    const durationMin = Math.max(0, number(route.durationMin));
    if (!distanceKm) throw new RangeError("A positive route distance is required");

    const routeFreshness = freshness(route, now, 24);
    const fuelFreshness = freshness(market.fuel, now, 72);
    const trafficFreshness = freshness(route.traffic, now, 1);
    const roadFreshness = freshness(route.roadCondition, now, 24);
    const requiredCostFields = [
      "maintenancePerKm", "depreciationPerKm", "driverTimeValuePerHour",
      "tripOverhead", "vehicleAccessCostPerTrip", "targetDriverEarnings",
      "tripTimeBufferMinutes", "fuelBufferPercent"
    ];
    const hasNumericValue = value =>
      (typeof value === "number" || (typeof value === "string" && value.trim() !== "")) &&
      Number.isFinite(Number(value));
    const costProfileComplete =
      hasNumericValue(vehicle.litresPer100Km) &&
      Number(vehicle.litresPer100Km) > 0 &&
      Number(vehicle.litresPer100Km) <= 100 &&
      requiredCostFields.every(key =>
        hasNumericValue(costs[key]) && Number(costs[key]) >= 0
      ) &&
      Number(costs.driverTimeValuePerHour) > 0 &&
      Number(costs.targetDriverEarnings) > 0;
    const fuelPriceReady = fuelFreshness.fresh &&
      hasNumericValue(market.fuel && market.fuel.pricePerLitre) &&
      Number(market.fuel.pricePerLitre) > 0 &&
      market.fuel.currency === "NGN" &&
      typeof market.fuel.source === "string" &&
      market.fuel.source.trim().length >= 2;
    const routeDataReady = routeFreshness.fresh &&
      typeof route.source === "string" && route.source.trim().length > 0 && durationMin > 0;
    const fareFloorReady = routeDataReady && costProfileComplete && fuelPriceReady;

    if (!routeDataReady) warnings.push("Fare floor unavailable: validated, fresh route source, distance and duration are required.");
    if (!costProfileComplete) warnings.push("Fare floor unavailable: complete vehicle operating-cost profile is required.");
    if (!fuelPriceReady) warnings.push("Fare floor unavailable: a fresh, sourced fuel price is required.");
    if (!fuelFreshness.fresh) warnings.push("Fuel-price input missing or older than 72 hours; using the configured fallback.");
    if (!trafficFreshness.fresh) warnings.push("Live traffic input missing or older than 1 hour; using estimated journey time.");
    if (!roadFreshness.fresh) warnings.push("Road-condition input missing or older than 24 hours; using a neutral road factor.");

    const fuelPricePerLitre = Math.max(0, number(
      fuelFreshness.fresh ? market.fuel.pricePerLitre : market.fuelFallbackPerLitre
    ));
    const litresPer100Km = Math.max(0, number(vehicle.litresPer100Km));
    // Traffic and difficult roads can increase real fuel consumption. These
    // multipliers must come from a timestamped route provider, never guesses.
    const trafficFuelMultiplier = trafficFreshness.fresh
      ? clamp(number(route.traffic.fuelMultiplier, 1), 1, 1.6)
      : 1;
    const roadFuelMultiplier = roadFreshness.fresh
      ? clamp(number(route.roadCondition.fuelMultiplier, route.roadCondition.costMultiplier || 1), 1, 1.35)
      : 1;
    const driverFuelBufferMultiplier = 1 + Math.max(0, number(costs.fuelBufferPercent)) / 100;
    const effectiveLitresPer100Km = litresPer100Km *
      trafficFuelMultiplier * roadFuelMultiplier * driverFuelBufferMultiplier;
    const fuelCost = distanceKm * effectiveLitresPer100Km / 100 * fuelPricePerLitre;

    // Road multiplier is deliberately bounded to prevent untrusted data from
    // producing extreme fare spikes. A neutral 1.0 is used when data is stale.
    const roadMultiplier = roadFreshness.fresh
      ? clamp(number(route.roadCondition.costMultiplier, 1), 1, 1.35)
      : 1;

    const maintenanceIndexFreshness = freshness(market.maintenanceIndex, now, 168);
    if (!maintenanceIndexFreshness.fresh) {
      warnings.push("Maintenance-cost index missing or older than 7 days; using the driver's saved cost profile without an inflation adjustment.");
    }
    const maintenanceIndex = maintenanceIndexFreshness.fresh
      ? clamp(number(market.maintenanceIndex.multiplier, 1), 0.8, 1.5)
      : 1;
    const maintenancePerKm = Math.max(0, number(costs.maintenancePerKm));
    const depreciationPerKm = Math.max(0, number(costs.depreciationPerKm));
    const tyreAndWearCost = distanceKm *
      (maintenancePerKm + depreciationPerKm) * roadMultiplier * maintenanceIndex;

    // Traffic is represented through actual expected duration. The routing
    // provider should return traffic-aware duration when available.
    const timeCostPerHour = Math.max(0, number(costs.driverTimeValuePerHour));
    const driverTimeBufferMinutes = Math.max(0, number(costs.tripTimeBufferMinutes));
    const timeCost = (durationMin + driverTimeBufferMinutes) / 60 * timeCostPerHour;
    const operatingOverhead = Math.max(0, number(costs.tripOverhead));
    // Rental, lease, financed-vehicle or partner-owner charges allocated to this trip.
    const vehicleAccessCost = Math.max(0, number(costs.vehicleAccessCostPerTrip));
    const waitingMinutes = Math.max(0, number(route.expectedWaitingMinutes));
    const waitingCost = waitingMinutes / 60 * timeCostPerHour;

    const deliveryHandling = isDelivery
      ? Math.max(0, number(input.delivery && input.delivery.handlingCost)) +
        Math.max(0, number(input.delivery && input.delivery.sizeWeightSurcharge))
      : 0;

    const tollsAndFees = Math.max(0, number(route.tollsAndFees));
    const operatingCost = fuelCost + tyreAndWearCost + timeCost +
      waitingCost + operatingOverhead + vehicleAccessCost + deliveryHandling + tollsAndFees;

    const targetEarnings = Math.max(0, number(costs.targetDriverEarnings));
    const commissionRate = clamp(number(input.commissionRate, 0.08), 0, 0.25);
    // The required net is a monetary amount: round it upward, never downward.
    const driverRequiredNet = roundUpToCent(operatingCost + targetEarnings);

    // Gross fare is solved so the driver retains the required net after the
    // platform fee. Commission is shown separately, never hidden.
    // Round the gross fare upward to the smallest kobo amount that still
    // leaves the driver at or above the required net after rounded commission.
    const minimumFare = minimumGrossFare(driverRequiredNet, commissionRate);
    const commissionAtFloor = round(minimumFare * commissionRate);
    const driverNetAtFloor = round(minimumFare - commissionAtFloor);

    const marketAdjustment = market.demandAdjustmentFresh
      ? clamp(number(market.demandAdjustment, 1), 0.9, 1.15)
      : 1;
    const suggestedLow = minimumFare;
    const suggestedHigh = Math.max(suggestedLow, minimumFare * marketAdjustment * 1.08);

    return {
      currency: "NGN",
      serviceType: input.serviceType,
      distanceKm,
      estimatedDurationMinutes: durationMin,
      estimatedOperatingCost: round(operatingCost),
      costBreakdown: {
        fuel: round(fuelCost),
        trafficFuelMultiplier,
        roadFuelMultiplier,
        driverFuelBufferMultiplier,
        driverTimeBufferMinutes,
        maintenanceIndex,
        maintenanceAndDepreciation: round(tyreAndWearCost),
        driverTime: round(timeCost),
        waiting: round(waitingCost),
        tripOverhead: round(operatingOverhead),
        vehicleAccess: round(vehicleAccessCost),
        deliveryHandling: round(deliveryHandling),
        tollsAndFees: round(tollsAndFees)
      },
      commissionRate,
      minimumPassengerFare: round(minimumFare),
      suggestedFareRange: {
        low: round(suggestedLow),
        high: round(suggestedHigh)
      },
      platformFeeAtMinimum: round(commissionAtFloor),
      driverNetAtMinimum: round(driverNetAtFloor),
      driverRequiredNet: round(driverRequiredNet),
      fareFloorReady,
      protectsDriverFloor: fareFloorReady && driverNetAtFloor + 0.01 >= driverRequiredNet,
      dataFreshness: {
        route: routeFreshness,
        fuel: fuelFreshness,
        traffic: trafficFreshness,
        roadCondition: roadFreshness
      },
      warnings
    };
  }

  function round(value) {
    return Math.round((value + Number.EPSILON) * 100) / 100;
  }

  function roundUpToCent(value) {
    return Math.ceil((value - 1e-9) * 100) / 100;
  }

  function minimumGrossFare(requiredNet, commissionRate) {
    let gross = roundUpToCent(requiredNet / (1 - commissionRate));
    // A bounded correction handles commission rounding at the kobo boundary.
    for (let i = 0; i < 1000; i += 1) {
      const net = round(gross - round(gross * commissionRate));
      if (net + 1e-9 >= requiredNet) return round(gross);
      gross = round(gross + 0.01);
    }
    throw new RangeError("Unable to calculate a driver-protective fare floor");
  }

  const api = Object.freeze({ calculate });
  if (typeof module !== "undefined" && module.exports) module.exports = api;
  root.TIMOVOFairFare = api;
})(typeof globalThis !== "undefined" ? globalThis : this);
