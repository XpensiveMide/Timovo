import {
  calculateFareAllocation,
  calculateRefundAllocation,
  nairaToKobo,
} from "./commission.ts";

Deno.test("converts naira to integer kobo without float drift", () => {
  if (nairaToKobo("5000") !== 500000) throw new Error("whole naira conversion failed");
  if (nairaToKobo("12.34") !== 1234) throw new Error("fractional conversion failed");
  if (nairaToKobo(0.1) !== 10) throw new Error("numeric decimal conversion failed");
});

Deno.test("rejects malformed or over-precision fares", () => {
  for (const value of ["-1", "1.001", "01.00", "1e3", "NaN", ""]) {
    let rejected = false;
    try { nairaToKobo(value); } catch { rejected = true; }
    if (!rejected) throw new Error(`accepted invalid fare: ${value}`);
  }
});

Deno.test("allocates the proposed 10 percent commission", () => {
  const result = calculateFareAllocation(500000);
  if (result.commissionKobo !== 50000) throw new Error("commission should be NGN 500");
  if (result.driverEarningsKobo !== 450000) throw new Error("driver share should be NGN 4,500");
  if (result.commissionKobo + result.driverEarningsKobo !== result.grossKobo) {
    throw new Error("allocation does not balance");
  }
});

Deno.test("rounds commission to nearest kobo and conserves the fare", () => {
  const result = calculateFareAllocation(105);
  if (result.commissionKobo !== 11 || result.driverEarningsKobo !== 94) {
    throw new Error("half-up kobo rounding failed");
  }
  if (result.commissionKobo + result.driverEarningsKobo !== 105) {
    throw new Error("allocation does not balance");
  }
});

Deno.test("partial and full refunds reverse commission exactly once cumulatively", () => {
  const half = calculateRefundAllocation(500000, 250000);
  if (half.commissionReversalKobo !== 25000 || half.driverEarningsReversalKobo !== 225000) {
    throw new Error("partial refund allocation failed");
  }
  const full = calculateRefundAllocation(500000, 500000);
  if (full.commissionReversalKobo !== 50000 || full.driverEarningsReversalKobo !== 450000) {
    throw new Error("full refund allocation failed");
  }
  if (half.commissionReversalKobo + half.driverEarningsReversalKobo !== 250000) {
    throw new Error("partial refund allocation does not balance");
  }
});

Deno.test("rejects invalid refund totals", () => {
  for (const value of [-1, 500001, 1.5, Number.MAX_SAFE_INTEGER + 1]) {
    let rejected = false;
    try { calculateRefundAllocation(500000, value); } catch { rejected = true; }
    if (!rejected) throw new Error(`accepted invalid refund: ${value}`);
  }
});
