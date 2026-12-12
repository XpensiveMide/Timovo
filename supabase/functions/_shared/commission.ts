/**
 * Server-authoritative TIMOVO fare allocation.
 *
 * All monetary values are integer kobo. Never accept a commission rate or
 * calculated net amount from a browser/client.
 */
export const TIMOVO_COMMISSION_BPS = 1_000; // 10.00%
const BASIS_POINTS = 10_000;
const MAX_SAFE = BigInt(Number.MAX_SAFE_INTEGER);

function assertSafeKobo(value: bigint, label: string): number {
  if (value < 0n || value > MAX_SAFE) throw new RangeError(`${label} is outside the supported range`);
  return Number(value);
}

/** Parse a NGN decimal amount without binary floating-point arithmetic. */
export function nairaToKobo(value: string | number): number {
  const text = typeof value === "number" ? String(value) : value.trim();
  if (!/^(?:0|[1-9]\d{0,9})(?:\.\d{1,2})?$/.test(text)) {
    throw new TypeError("Fare must be a non-negative NGN amount with at most two decimal places");
  }
  const [whole, fraction = ""] = text.split(".");
  const kobo = BigInt(whole) * 100n + BigInt((fraction + "00").slice(0, 2));
  return assertSafeKobo(kobo, "Fare");
}

/** Round half-up to the nearest kobo; the rate is fixed server-side at 10%. */
export function calculateFareAllocation(grossKobo: number) {
  if (!Number.isSafeInteger(grossKobo) || grossKobo <= 0) {
    throw new RangeError("Gross fare must be a positive safe integer number of kobo");
  }
  const gross = BigInt(grossKobo);
  const fee = (gross * BigInt(TIMOVO_COMMISSION_BPS) + 5_000n) / 10_000n;
  const commissionKobo = assertSafeKobo(fee, "Commission");
  return {
    grossKobo,
    commissionRateBps: TIMOVO_COMMISSION_BPS,
    commissionKobo,
    driverEarningsKobo: grossKobo - commissionKobo,
  };
}

/**
 * Calculate the cumulative commission reversal for a cumulative processed
 * refund. This makes repeated/partial refund webhooks idempotent when the
 * caller records only the difference from the previously posted reversal.
 */
export function calculateRefundAllocation(grossKobo: number, cumulativeRefundKobo: number) {
  const original = calculateFareAllocation(grossKobo);
  if (
    !Number.isSafeInteger(cumulativeRefundKobo) ||
    cumulativeRefundKobo < 0 ||
    cumulativeRefundKobo > grossKobo
  ) {
    throw new RangeError("Cumulative refund must be between zero and the original fare");
  }
  const retainedFareKobo = grossKobo - cumulativeRefundKobo;
  const retained = retainedFareKobo === 0
    ? { commissionKobo: 0 }
    : calculateFareAllocation(retainedFareKobo);
  const commissionReversalKobo = original.commissionKobo - retained.commissionKobo;
  return {
    cumulativeRefundKobo,
    commissionReversalKobo,
    driverEarningsReversalKobo: cumulativeRefundKobo - commissionReversalKobo,
    retainedFareKobo,
    retainedCommissionKobo: retained.commissionKobo,
    retainedDriverEarningsKobo: retainedFareKobo - retained.commissionKobo,
  };
}
