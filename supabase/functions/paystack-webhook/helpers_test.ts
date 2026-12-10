import {
  aggregateProcessedRefunds,
  hmacSha512,
  refundHistoryContainsEvent,
  verifyPaystackSignature,
} from "./helpers.ts";

const encoder = new TextEncoder();
const raw = encoder.encode('{"event":"refund.processed","data":{"amount":25000}}');

Deno.test("accepts a valid timestamped Paystack signature", async () => {
  const timestamp = "1796900000";
  const prefix = encoder.encode(`${timestamp}.`);
  const signed = new Uint8Array(prefix.length + raw.length);
  signed.set(prefix);
  signed.set(raw, prefix.length);
  const digest = await hmacSha512("webhook-test-secret", signed);
  const headers = new Headers({ "Paystack-Signature": `t=${timestamp},v1=${digest}` });
  const ok = await verifyPaystackSignature(raw, headers, "webhook-test-secret", "legacy-secret", 1796900000);
  if (!ok) throw new Error("Expected valid timestamped signature to pass");
});

Deno.test("rejects an expired timestamped signature", async () => {
  const timestamp = "1796899000";
  const prefix = encoder.encode(`${timestamp}.`);
  const signed = new Uint8Array(prefix.length + raw.length);
  signed.set(prefix);
  signed.set(raw, prefix.length);
  const digest = await hmacSha512("webhook-test-secret", signed);
  const headers = new Headers({ "Paystack-Signature": `t=${timestamp},v1=${digest}` });
  const ok = await verifyPaystackSignature(raw, headers, "webhook-test-secret", "legacy-secret", 1796900000);
  if (ok) throw new Error("Expired signature must be rejected");
});

Deno.test("rejects a malformed or incorrect modern signature", async () => {
  const headers = new Headers({ "Paystack-Signature": "t=1796900000,v1=not-a-valid-signature" });
  const ok = await verifyPaystackSignature(raw, headers, "webhook-test-secret", "legacy-secret", 1796900000);
  if (ok) throw new Error("Incorrect signature must be rejected");
});

Deno.test("accepts legacy HMAC signature only when it matches", async () => {
  const digest = await hmacSha512("legacy-secret", raw);
  const good = await verifyPaystackSignature(raw, new Headers({ "x-paystack-signature": digest }), undefined, "legacy-secret");
  const bad = await verifyPaystackSignature(raw, new Headers({ "x-paystack-signature": "0".repeat(128) }), undefined, "legacy-secret");
  if (!good || bad) throw new Error("Legacy signature validation failed");
});

Deno.test("requires refund history to match transaction, amount, currency and status", () => {
  const records = [
    { transaction: 77, amount: 25000, currency: "NGN", status: "pending" },
    { transaction: 77, amount: 25000, currency: "NGN", status: "processed" },
  ];
  if (!refundHistoryContainsEvent(records, 77, 25000, "NGN", "processed")) {
    throw new Error("Expected matching refund event");
  }
  if (refundHistoryContainsEvent(records, 78, 25000, "NGN", "processed")) {
    throw new Error("Wrong transaction must not match");
  }
  if (refundHistoryContainsEvent(records, 77, 25000, "USD", "processed")) {
    throw new Error("Wrong currency must not match");
  }
  if (refundHistoryContainsEvent(records, 77, 25000, "NGN", "failed")) {
    throw new Error("Wrong status must not match");
  }
});

Deno.test("counts only processed refunds and uses newest provider update", () => {
  const result = aggregateProcessedRefunds([
    { transaction: 77, amount: 25000, currency: "NGN", status: "pending", updated_at: "2026-12-10T10:00:00Z" },
    { transaction: 77, amount: 10000, currency: "NGN", status: "failed", updatedAt: "2026-12-10T10:02:00Z" },
    { transaction: 77, amount: 30000, currency: "NGN", status: "processed", updated_at: "2026-12-10T10:01:00Z" },
  ], 77);
  if (result.processedRefundKobo !== 30000) throw new Error(`Unexpected processed total: ${result.processedRefundKobo}`);
  if (result.latestProviderUpdate !== Date.parse("2026-12-10T10:02:00Z")) {
    throw new Error("Did not select latest provider timestamp");
  }
});

Deno.test("rejects invalid refund history records", () => {
  let rejected = false;
  try {
    aggregateProcessedRefunds([
      { transaction: 77, amount: 1000, currency: "USD", status: "processed", updated_at: "2026-12-10T10:00:00Z" },
    ], 77);
  } catch {
    rejected = true;
  }
  if (!rejected) throw new Error("Invalid refund history should be rejected");
});
