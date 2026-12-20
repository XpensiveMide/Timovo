import { findVerifiedPaystackRefund, submitOrReconcilePaystackRefund } from "./refund_submission.ts";


Deno.test("first claim sends one POST then reconciles the stable reference after timeout", async () => {
  const calls: string[] = [];
  const fakeFetch: typeof fetch = async (input, init) => {
    const url = String(input);
    const method = init?.method ?? "GET";
    calls.push(`${method} ${url}`);
    if (method === "POST") throw new Error("simulated connection timeout after provider acceptance");
    if (url.includes("/refund?")) return Response.json({ status: true, data: [{
      id: 55, reference: "TIMOVO_REFUND_abc", transaction: 9001,
      amount: 25000, currency: "NGN", status: "pending",
    }] });
    if (url.includes("/transaction/verify/")) return Response.json({ status: true, data: {
      id: 9001, reference: "PAY-REF-1", amount: 100000, currency: "NGN",
    } });
    throw new Error("Unexpected request");
  };
  const found = await submitOrReconcilePaystackRefund(fakeFetch, "test-secret", {
    request_id: "request-1", payment_reference: "PAY-REF-1",
    refund_reference: "TIMOVO_REFUND_abc", amount_kobo: 25000,
    submission_allowed: true,
  });
  if (!found || found.id !== 55 || calls.filter((x) => x.startsWith("POST ")).length !== 1 ||
    calls.length !== 3) throw new Error("Expected exactly one POST followed by verified GET reconciliation");
});

Deno.test("recovery-only claim performs no POST even when the provider lookup is absent", async () => {
  const calls: string[] = [];
  const fakeFetch: typeof fetch = async (input, init) => {
    const url = String(input);
    calls.push(`${init?.method ?? "GET"} ${url}`);
    if (url.includes("/refund?")) return Response.json({ status: true, data: [] });
    return Response.json({ status: true, data: { id: 9001, reference: "PAY-REF-1" } });
  };
  const found = await submitOrReconcilePaystackRefund(fakeFetch, "test-secret", {
    request_id: "request-1", payment_reference: "PAY-REF-1",
    refund_reference: "TIMOVO_REFUND_abc", amount_kobo: 25000,
    submission_allowed: false, reconciliation_only: true,
  });
  if (found || calls.some((x) => x.startsWith("POST "))) {
    throw new Error("Recovery-only claim must never issue a POST");
  }
});

Deno.test("recovers an accepted refund after an ambiguous POST timeout using reference lookup only", async () => {
  const calls: string[] = [];
  const fakeFetch: typeof fetch = async (input, init) => {
    const url = String(input);
    calls.push(`${init?.method ?? "GET"} ${url}`);
    if (url.includes("/refund?")) {
      return Response.json({ status: true, data: [{
        id: 55, reference: "TIMOVO_REFUND_abc", transaction: 9001,
        amount: 25000, currency: "NGN", status: "pending",
      }] });
    }
    if (url.includes("/transaction/verify/")) {
      return Response.json({ status: true, data: {
        id: 9001, reference: "PAY-REF-1", amount: 100000, currency: "NGN",
      } });
    }
    throw new Error("Unexpected request");
  };
  const found = await findVerifiedPaystackRefund(
    fakeFetch, "test-secret", "PAY-REF-1", "TIMOVO_REFUND_abc", 25000,
  );
  if (!found || found.id !== 55 || calls.length !== 2 || calls.some((call) => call.startsWith("POST "))) {
    throw new Error("Expected safe lookup recovery without a second POST");
  }
});

Deno.test("does not accept a refund with the wrong transaction, amount, currency, or duplicate references", async () => {
  const cases = [
    { transaction: 9999, amount: 25000, currency: "NGN" },
    { transaction: 9001, amount: 25001, currency: "NGN" },
    { transaction: 9001, amount: 25000, currency: "USD" },
  ];
  for (const record of cases) {
    const fakeFetch: typeof fetch = async (input) => String(input).includes("/refund?")
      ? Response.json({ status: true, data: [{ reference: "TIMOVO_REFUND_abc", ...record, status: "pending" }] })
      : Response.json({ status: true, data: { id: 9001, reference: "PAY-REF-1" } });
    const found = await findVerifiedPaystackRefund(
      fakeFetch, "test-secret", "PAY-REF-1", "TIMOVO_REFUND_abc", 25000,
    );
    if (found) throw new Error("Mismatched provider refund must not be accepted");
  }
  const duplicateFetch: typeof fetch = async (input) => String(input).includes("/refund?")
    ? Response.json({ status: true, data: [
      { reference: "TIMOVO_REFUND_abc", transaction: 9001, amount: 25000, currency: "NGN", status: "pending" },
      { reference: "TIMOVO_REFUND_abc", transaction: 9001, amount: 25000, currency: "NGN", status: "pending" },
    ] })
    : Response.json({ status: true, data: { id: 9001, reference: "PAY-REF-1" } });
  const duplicate = await findVerifiedPaystackRefund(
    duplicateFetch, "test-secret", "PAY-REF-1", "TIMOVO_REFUND_abc", 25000,
  );
  if (duplicate) throw new Error("Ambiguous duplicate references must not be accepted");
});

Deno.test("fails closed when Paystack lookup is unavailable or the reference is absent", async () => {
  const unavailable: typeof fetch = async () => new Response("unavailable", { status: 503 });
  const absent: typeof fetch = async (input) => String(input).includes("/refund?")
    ? Response.json({ status: true, data: [] })
    : Response.json({ status: true, data: { id: 9001, reference: "PAY-REF-1" } });
  for (const fetcher of [unavailable, absent]) {
    const found = await findVerifiedPaystackRefund(
      fetcher, "test-secret", "PAY-REF-1", "TIMOVO_REFUND_abc", 25000,
    );
    if (found) throw new Error("Unavailable or absent provider refund must pause for manual reconciliation");
  }
});
