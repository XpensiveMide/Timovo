import {
  fetchPaystackTransactionVerification,
  getAllowedRefundSourceStatuses,
  aggregateProcessedRefunds,
  fetchAllPaystackRefunds,
  hmacSha512,
  isRefundReconciliationTransactionStatus,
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


Deno.test("refund reconciliation accepts only successful or reversed source transactions", () => {
  for (const status of ["success", "reversed", "SUCCESS", "REVERSED"]) {
    if (!isRefundReconciliationTransactionStatus(status)) throw new Error(`Expected ${status} to be accepted`);
  }
  for (const status of ["pending", "failed", "abandoned", "processing", "", null, undefined]) {
    if (isRefundReconciliationTransactionStatus(status)) throw new Error(`Expected ${status} to be rejected`);
  }
});

Deno.test("returns retryable null when Paystack transaction verification network call fails", async () => {
  const result = await fetchPaystackTransactionVerification(async () => {
    throw new Error("simulated network outage");
  }, "test-secret", "TIMOVO-REF-RETRY");
  if (result !== null) throw new Error("Network failure must be surfaced as retryable null");
});

Deno.test("sends the expected authorization and encoded reference to Paystack verification", async () => {
  let requestedUrl = "";
  let authorization = "";
  const result = await fetchPaystackTransactionVerification(async (input, init) => {
    requestedUrl = String(input);
    authorization = new Headers(init?.headers).get("Authorization") ?? "";
    return new Response("{}", { status: 200 });
  }, "test-secret", "TIMOVO/REF 1");
  if (!result || requestedUrl !== "https://api.paystack.co/transaction/verify/TIMOVO%2FREF%201" || authorization !== "Bearer test-secret") {
    throw new Error("Paystack verification request was not constructed safely");
  }
});

Deno.test("webhook status write guard excludes states that cannot transition to the incoming event", () => {
  const transitions: Record<string, string[]> = {
    requested: ["pending", "processing", "needs_attention", "failed", "processed"],
    approved: ["pending", "processing", "needs_attention", "failed", "processed"],
    processing: ["needs_attention", "failed", "processed"],
    pending: ["processing", "needs_attention", "failed", "processed"],
    needs_attention: ["processing", "failed", "processed"],
    failed: ["processed"],
    processed: [],
  };
  const pendingSources = getAllowedRefundSourceStatuses("pending", transitions);
  if (pendingSources.includes("failed") || pendingSources.includes("needs_attention") || pendingSources.includes("processing")) {
    throw new Error("A stale pending event must not overwrite newer processing/attention/failed state");
  }
  const processedSources = getAllowedRefundSourceStatuses("processed", transitions);
  for (const state of ["processing", "pending", "needs_attention", "failed", "processed"]) {
    if (!processedSources.includes(state)) throw new Error(`Processed event must be allowed from ${state}`);
  }
});
