/**
 * TIMOVO route-data contract for FairFare.
 *
 * Provider-neutral boundary: adapters for any routing provider must map their
 * response into this contract. This module performs no network requests and
 * never estimates missing distance or journey duration.
 */
(function (root) {
  "use strict";

  const MAX_ROUTE_AGE_MS = 24 * 60 * 60 * 1000;
  const MAX_TRAFFIC_AGE_MS = 60 * 60 * 1000;

  function validCoordinates(point) {
    if (!point || !Number.isFinite(Number(point.latitude)) ||
        !Number.isFinite(Number(point.longitude))) return false;
    const lat = Number(point.latitude), lng = Number(point.longitude);
    return lat >= -90 && lat <= 90 && lng >= -180 && lng <= 180;
  }

  function ageOf(timestamp, now) {
    const value = Date.parse(timestamp);
    if (!Number.isFinite(value) || value > now) return null;
    return now - value;
  }

  function normalizeRoute(input, now = Date.now()) {
    if (!input || typeof input !== "object") {
      throw new TypeError("A route response is required");
    }
    if (!validCoordinates(input.origin) || !validCoordinates(input.destination)) {
      throw new TypeError("Valid origin and destination coordinates are required");
    }
    if (typeof input.source !== "string" || !input.source.trim()) {
      throw new TypeError("A routing source identifier is required");
    }
    const routeAge = ageOf(input.updatedAt, now);
    if (routeAge === null || routeAge > MAX_ROUTE_AGE_MS) {
      throw new RangeError("Route distance and base duration are missing, future-dated or stale");
    }
    const distanceMeters = Number(input.distanceMeters);
    const durationSeconds = Number(input.durationSeconds);
    if (!Number.isFinite(distanceMeters) || distanceMeters <= 0 ||
        !Number.isFinite(durationSeconds) || durationSeconds <= 0) {
      throw new RangeError("A positive road distance and base journey duration are required");
    }

    const warnings = [];
    let durationMin = durationSeconds / 60;
    let traffic = null;
    if (input.traffic) {
      const trafficAge = ageOf(input.traffic.updatedAt, now);
      const trafficDuration = Number(input.traffic.durationSeconds);
      if (trafficAge !== null && trafficAge <= MAX_TRAFFIC_AGE_MS &&
          Number.isFinite(trafficDuration) && trafficDuration > 0) {
        durationMin = trafficDuration / 60;
        traffic = {
          updatedAt: new Date(now - trafficAge).toISOString(),
          durationMin,
          fuelMultiplier: bounded(input.traffic.fuelMultiplier, 1, 1.6, 1)
        };
      } else {
        warnings.push("Traffic data is missing or stale; base route duration is used.");
      }
    } else {
      warnings.push("Traffic data is unavailable; base route duration is used.");
    }

    return Object.freeze({
      source: input.source.trim(),
      updatedAt: new Date(now - routeAge).toISOString(),
      origin: Object.freeze({ latitude: Number(input.origin.latitude), longitude: Number(input.origin.longitude) }),
      destination: Object.freeze({ latitude: Number(input.destination.latitude), longitude: Number(input.destination.longitude) }),
      distanceKm: distanceMeters / 1000,
      baseDurationMin: durationSeconds / 60,
      durationMin,
      traffic,
      roadCondition: null,
      warnings: Object.freeze(warnings)
    });
  }

  function bounded(value, min, max, fallback) {
    const n = Number(value);
    return Number.isFinite(n) ? Math.min(max, Math.max(min, n)) : fallback;
  }

  root.TIMOVORouteContract = Object.freeze({ normalizeRoute, validCoordinates });
  if (typeof module !== "undefined" && module.exports) {
    module.exports = root.TIMOVORouteContract;
  }
})(typeof globalThis !== "undefined" ? globalThis : this);
