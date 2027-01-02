import {
  buildPaystackWebhookIdentity,\n  aggregateProcessedRefunds,
  canApplyRefundWebhookTransition,
  isConcurrentRefundEventStale,
  matchUniqueRefundRequest,
  parseRefundWebhookAmount,
  fetchAuthoritativeProcessedRefundTotal,
  fetchAllPaystackRefunds,
  hmacSha512,
  refundHistoryContainsEvent,
  verifyPaystackSignature,
  verifyPaystackTransaction,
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


Deno.test("verifies successful charge against exact reference, amount and currency", async () => {
  const calls: string[] = [];
  const fakeFetch: typeof fetch = async (input, init) => {
    calls.push(String(input));
    if (new Headers(init?.headers).get("Authorization") !== "Bearer test-secret") {
      throw new Error("Missing provider authorization");
    }
    return Response.json({
      status: true,
      data: { id: 9001, reference: "TIMOVO-REF-1", amount: 125000, currency: "NGN", status: "success" },
    });
  };
  const tx = await verifyPaystackTransaction(fakeFetch, "test-secret", "TIMOVO-REF-1", 125000, "NGN", true);
  if (tx?.id !== 9001 || calls.length !== 1) throw new Error("Expected exact successful transaction");
});

Deno.test("rejects mismatched or non-success transaction verification", async () => {
  const mismatchFetch: typeof fetch = async () => Response.json({
    status: true,
    data: { id: 9001, reference: "OTHER-REF", amount: 125000, currency: "NGN", status: "success" },
  });
  const pendingFetch: typeof fetch = async () => Response.json({
    status: true,
    data: { id: 9001, reference: "TIMOVO-REF-1", amount: 125000, currency: "NGN", status: "pending" },
  });
  const mismatch = await verifyPaystackTransaction(mismatchFetch, "test-secret", "TIMOVO-REF-1", 125000, "NGN", true);
  const pending = await verifyPaystackTransaction(pendingFetch, "test-secret", "TIMOVO-REF-1", 125000, "NGN", true);
  if (mismatch !== null || pending !== null) throw new Error("Invalid charge verification must fail closed");
});

Deno.test("fetches all refund pages and stops only on a short page", async () => {
  const urls: string[] = [];
  const fakeFetch: typeof fetch = async (input) => {
    const url = String(input);
    urls.push(url);
    const page = Number(new URL(url).searchParams.get("page"));
    const rows = page === 1
      ? Array.from({ length: 100 }, (_, i) => ({ transaction: 77, amount: 100, currency: "NGN", status: "processed" }))
      : [{ transaction: 77, amount: 200, currency: "NGN", status: "pending" }];
    return Response.json({ status: true, data: rows });
  };
  const result = await fetchAllPaystackRefunds(fakeFetch, "test-secret", 77);
  if (result?.length !== 101 || urls.length !== 2) throw new Error("Expected two-page refund history");
});

Deno.test("fails closed when a refund page errors or page cap is reached", async () => {
  const failedFetch: typeof fetch = async () => new Response("provider error", { status: 502 });
  const failed = await fetchAllPaystackRefunds(failedFetch, "test-secret", 77);
  const fullPageFetch: typeof fetch = async () => Response.json({
    status: true,
    data: Array.from({ length: 100 }, () => ({ transaction: 77, amount: 1, currency: "NGN", status: "processed" })),
  });
  const capped = await fetchAllPaystackRefunds(fullPageFetch, "test-secret", 77, 2);
  if (failed !== null || capped !== null) throw new Error("Incomplete refund history must not be accepted");
});

Deno.test("refund aggregate uses observation-start time, not a refund row's updatedAt", async () => {
  const calls: string[] = [];
  const fake: typeof fetch = async (input) => {
    const url = String(input);
    calls.push(url);
    if (url.includes("/transaction/verify/")) {
      return Response.json({ status: true, data: { id: 77, reference: "TIMOVO-PAYMENT-1", amount: 100000, currency: "NGN", status: "success" } });
    }
    return Response.json({ status: true, data: [
      { id: 91, transaction: 77, amount: 25000, currency: "NGN", status: "processed", updated_at: "2026-01-01T10:00:00Z" },
      { id: 92, transaction: 77, amount: 10000, currency: "NGN", status: "pending", updatedAt: "2026-01-01T10:05:00Z" },
    ] });
  };
  const result = await fetchAuthoritativeProcessedRefundTotal(
    fake, "test-secret", "TIMOVO-PAYMENT-1", "NGN", 100000, "2026-12-21T10:00:00.000Z",
  );
  if (result.processedRefundKobo !== 25000) throw new Error("Only processed refunds should be counted");
  if (result.observedAt !== "2026-12-21T10:00:00.000Z") throw new Error("Expected observation-start timestamp");
  if (calls.length !== 3) throw new Error("Expected transaction verification and two complete stable scans");
});

Deno.test("refund aggregate fails closed when paginated history changes between scans", async () => {
  let refundCalls = 0;
  const fake: typeof fetch = async (input) => {
    const url = String(input);
    if (url.includes("/transaction/verify/")) {
      return Response.json({ status: true, data: { id: 77, reference: "TIMOVO-PAYMENT-1", amount: 100000, currency: "NGN", status: "success" } });
    }
    refundCalls++;
    const amount = refundCalls === 1 ? 25000 : 30000;
    return Response.json({ status: true, data: [
      { id: 91, transaction: 77, amount, currency: "NGN", status: "processed", updated_at: "2026-01-01T10:00:00Z" },
    ] });
  };
  let rejected = false;
  try {
    await fetchAuthoritativeProcessedRefundTotal(fake, "test-secret", "TIMOVO-PAYMENT-1", "NGN", 100000);
  } catch {
    rejected = true;
  }
  if (!rejected || refundCalls !== 2) throw new Error("Changing refund history must fail closed");
});

Deno.test("matches duplicate processed webhook by exact provider refund ID when reference is omitted", () => {
  const rows = [
    { id: "a", status: "processed", amount: 250, provider_refund_id: "901" },
    { id: "b", status: "processed", amount: 250, provider_refund_id: "902" },
  ];
  const exact = matchUniqueRefundRequest(rows, 25000, "902");
  const wrong = matchUniqueRefundRequest(rows, 25000, "999");
  if (exact?.id !== "b" || wrong !== null) throw new Error("Processed refund ID matching was not exact");
});

Deno.test("uses amount-only processed fallback only when unique and provider ID is absent", () => {
  const unique = [{ id: "a", status: "processed", amount: 250, provider_refund_id: null }];
  const ambiguous = [...unique, { id: "b", status: "processed", amount: 250, provider_refund_id: null }];
  if (matchUniqueRefundRequest(unique, 25000)?.id !== "a") throw new Error("Unique no-ID fallback failed");
  if (matchUniqueRefundRequest(ambiguous, 25000) !== null) throw new Error("Ambiguous no-ID fallback was accepted");
  if (matchUniqueRefundRequest(unique, 25000, "901") !== null) throw new Error("Missing provider ID must not satisfy an ID-bearing event");
});

Deno.test("early processed events can match one open request without a saved provider ID", () => {
  const rows = [
    { id: "a", status: "processing", amount: 250, provider_refund_id: null },
    { id: "b", status: "processing", amount: 300, provider_refund_id: null },
  ];
  const match = matchUniqueRefundRequest(rows, 25000, "901", true);
  if (match?.id !== "a") throw new Error("Exact amount should uniquely identify the open request");
  const conflict = matchUniqueRefundRequest([{ ...rows[0], provider_refund_id: "902" }], 25000, "901", true);
  if (conflict !== null) throw new Error("Conflicting saved provider ID must be rejected");
});

Deno.test("processed webhook with no reference does not steal a same-amount open request", () => {
  const rows = [
    { id: "open", status: "processing", amount: 250, provider_refund_id: null },
    { id: "done", status: "processed", amount: 250, provider_refund_id: null },
  ];
  const match = matchUniqueRefundRequest(rows, 25000, null, false, ["processing", "pending", "needs_attention", "processed"]);
  if (match !== null) throw new Error("Ambiguous processed event must not select an open or completed request");
});

Deno.test("a failed refund remains matchable for a later processed retry", () => {
  const rows = [{ id: "a", status: "failed", amount: 250, provider_refund_id: "901" }];
  const match = matchUniqueRefundRequest(rows, 25000, "901", false, ["processing", "pending", "needs_attention", "failed", "processed"]);
  if (match?.id !== "a") throw new Error("Failed refund retry could not match its exact provider ID");
});


Deno.test("refund webhook transition rules keep processed terminal and accept duplicate events", () => {
  if (!canApplyRefundWebhookTransition("processed", "processed")) {
    throw new Error("A duplicate processed event should be idempotently accepted");
  }
  if (canApplyRefundWebhookTransition("processed", "pending") ||
      canApplyRefundWebhookTransition("processed", "failed") ||
      canApplyRefundWebhookTransition("processed", "processing")) {
    throw new Error("A processed refund must never roll back");
  }
  if (!canApplyRefundWebhookTransition("needs_attention", "processing") ||
      !canApplyRefundWebhookTransition("failed", "processed")) {
    throw new Error("Documented provider retry transitions should remain allowed");
  }
  if (canApplyRefundWebhookTransition("failed", "pending")) {
    throw new Error("A failed refund must not move backwards to pending");
  }
});

Deno.test("refund webhook requires matching currency and a positive safe integer amount within the payment", () => {
  const validString = parseRefundWebhookAmount("25000", "NGN", "NGN", 100000);
  const validNumber = parseRefundWebhookAmount(25000, "NGN", "NGN", 100000);
  const wrongCurrency = parseRefundWebhookAmount("25000", "USD", "NGN", 100000);
  const tooLarge = parseRefundWebhookAmount("100001", "NGN", "NGN", 100000);
  const decimal = parseRefundWebhookAmount("25000.5", "NGN", "NGN", 100000);
  const missing = parseRefundWebhookAmount(undefined, "NGN", "NGN", 100000);
  const zero = parseRefundWebhookAmount("0", "NGN", "NGN", 100000);
  if (validString !== 25000 || validNumber !== 25000) throw new Error("Valid refund amount was rejected");
  if (wrongCurrency !== null || tooLarge !== null || decimal !== null || missing !== null || zero !== null) {
    throw new Error("Invalid refund amount or currency was accepted");
  }
});


Deno.test("does not downgrade a modern signature header to legacy HMAC", async () => {
  const legacyDigest = await hmacSha512("legacy-secret", raw);
  const headers = new Headers({
    "Paystack-Signature": "t=1796900000,v1=invalid",
    "x-paystack-signature": legacyDigest,
  });
  const accepted = await verifyPaystackSignature(raw, headers, undefined, "legacy-secret", 1796900000);
  if (accepted) throw new Error("A modern header without its secret must not fall back to legacy HMAC");
});

Deno.test("uses legacy HMAC only when the modern signature header is absent", async () => {
  const legacyDigest = await hmacSha512("legacy-secret", raw);
  const headers = new Headers({ "x-paystack-signature": legacyDigest });
  const accepted = await verifyPaystackSignature(raw, headers, undefined, "legacy-secret", 1796900000);
  if (!accepted) throw new Error("Expected legacy-only signature to remain supported");
});


Deno.test("concurrent refund compare-and-set losers ignore duplicate and stale events", () => {
  if (!isConcurrentRefundEventStale("processed", "pending")) {
    throw new Error("A stale pending event must not overwrite processed");
  }
  if (!isConcurrentRefundEventStale("processing", "processing")) {
    throw new Error("A duplicate event is harmless");
  }
  if (isConcurrentRefundEventStale("processing", "processed")) {
    throw new Error("A valid forward transition should remain retryable");
  }
});


Deno.test("builds stable environment- and resource-scoped webhook identities", () => {
  const { buildPaystackWebhookIdentity } = requireIdentity;
  const a = buildPaystackWebhookIdentity("test", "charge.success", { reference: "TIMOVO-REF-1" }, "a".repeat(64));
  const b = buildPaystackWebhookIdentity("live", "charge.success", { reference: "TIMOVO-REF-1" }, "a".repeat(64));
  if (!a || !b || a.idempotencyKey === b.idempotencyKey) throw new Error("Test and live receipts must be isolated");
  const refund1 = buildPaystackWebhookIdentity("test", "refund.processed", { id: 123, amount: 25000 }, "a".repeat(64));
  const refund2 = buildPaystackWebhookIdentity("test", "refund.processed", { id: 123, amount: 25000 }, "b".repeat(64));
  if (!refund1 || !refund2 || refund1.idempotencyKey !== refund2.idempotencyKey) {
    throw new Error("Provider refund ID should remain the stable resource identity");
  }
  const fallback1 = buildPaystackWebhookIdentity("test", "refund.processed", { transaction_reference: "PAY-1", amount: 25000 }, "a".repeat(64));
  const fallback2 = buildPaystackWebhookIdentity("test", "refund.processed", { transaction_reference: "PAY-1", amount: 25000 }, "b".repeat(64));
  if (!fallback1 || !fallback2 || fallback1.idempotencyKey === fallback2.idempotencyKey) {
    throw new Error("ID-less same-amount refunds must not be conflated");
  }
  if (buildPaystackWebhookIdentity("test", "customer.created", {}, "a".repeat(64)) !== null ||
      buildPaystackWebhookIdentity("test", "charge.success", { reference: "x" }, "invalid") !== null) {
    throw new Error("Unsupported events or invalid digests must be rejected");
  }
});

import { buildPaystackWebhookIdentity as requireIdentity } from "./helpers.ts";
