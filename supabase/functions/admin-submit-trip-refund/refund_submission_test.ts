import {
  findVerifiedPaystackRefund,
  submitOrReconcilePaystackRefund,
  type RefundSubmissionClaim,
} from "./refund_submission.ts";

const claim: RefundSubmissionClaim = {
  request_id: "request-1",
  payment_reference: "PAY-REF-1",
  refund_reference: "TIMOVO_REFUND_abc",
  amount_kobo: 25000,
  payment_amount_kobo: 100000,
  currency: "NGN",
  submission_allowed: true,
};

function verifiedRefund() {
  return {
    id: 55, reference: claim.refund_reference, transaction: 9001,
    amount: 25000, currency: "NGN", status: "pending",
  };
}
function verifiedTransaction() {
  return {
    id: 9001, reference: claim.payment_reference,
    amount: 100000, currency: "NGN", status: "success",
  };
}

Deno.test("first approved claim sends exactly one POST and accepts the verified response", async () => {
  const calls: string[] = [];
  const fakeFetch: typeof fetch = async (input, init) => {
    calls.push(`${init?.method ?? "GET"} ${String(input)}`);
    if (init?.method === "POST") return Response.json({ status: true, data: verifiedRefund() });
    if (String(input).includes("/transaction/verify/")) {
      return Response.json({ status: true, data: verifiedTransaction() });
    }
    throw new Error("Unexpected request");
  };
  const found = await submitOrReconcilePaystackRefund(fakeFetch, "test-secret", claim);
  if (!found || found.id !== 55 || calls.filter((x) => x.startsWith("POST ")).length !== 1) {
    throw new Error("Expected one provider POST and a refund response");
  }
});

Deno.test("ambiguous POST timeout is reconciled by stable-reference GET without a second POST", async () => {
  const calls: string[] = [];
  const fakeFetch: typeof fetch = async (input, init) => {
    const url = String(input);
    calls.push(`${init?.method ?? "GET"} ${url}`);
    if (init?.method === "POST") throw new Error("simulated timeout after provider acceptance");
    if (url.includes("/refund?")) return Response.json({ status: true, data: [verifiedRefund()] });
    if (url.includes("/transaction/verify/")) {
      return Response.json({ status: true, data: verifiedTransaction() });
    }
    throw new Error("Unexpected request");
  };
  const found = await submitOrReconcilePaystackRefund(fakeFetch, "test-secret", claim);
  if (!found || calls.filter((x) => x.startsWith("POST ")).length !== 1 ||
    calls.filter((x) => x.startsWith("GET ")).length !== 2) {
    throw new Error("Expected one POST followed by two verification GETs");
  }
});

Deno.test("recovery-only retry never issues a POST", async () => {
  const calls: string[] = [];
  const fakeFetch: typeof fetch = async (input, init) => {
    calls.push(`${init?.method ?? "GET"} ${String(input)}`);
    if (String(input).includes("/refund?")) {
      return Response.json({ status: true, data: [verifiedRefund()] });
    }
    return Response.json({ status: true, data: verifiedTransaction() });
  };
  const found = await submitOrReconcilePaystackRefund(fakeFetch, "test-secret", {
    ...claim, submission_allowed: false, reconciliation_only: true,
  });
  if (!found || calls.some((x) => x.startsWith("POST "))) {
    throw new Error("Recovery-only claims must be GET-only");
  }
});

Deno.test("recovery-only claim fails closed when reference is absent or lookup is unavailable", async () => {
  const absent: typeof fetch = async (input) => String(input).includes("/refund?")
    ? Response.json({ status: true, data: [] })
    : Response.json({ status: true, data: verifiedTransaction() });
  const unavailable: typeof fetch = async () => new Response("unavailable", { status: 503 });
  for (const fetcher of [absent, unavailable]) {
    const found = await submitOrReconcilePaystackRefund(fetcher, "test-secret", {
      ...claim, submission_allowed: false, reconciliation_only: true,
    });
    if (found) throw new Error("Unverified refund must remain paused");
  }
});

Deno.test("rejects mismatched transaction, payment amount, refund amount, currency and duplicate references", async () => {
  const cases = [
    { refund: { ...verifiedRefund(), transaction: 9999 }, tx: verifiedTransaction() },
    { refund: verifiedRefund(), tx: { ...verifiedTransaction(), amount: 100001 } },
    { refund: { ...verifiedRefund(), amount: 25001 }, tx: verifiedTransaction() },
    { refund: { ...verifiedRefund(), currency: "USD" }, tx: verifiedTransaction() },
    { refund: verifiedRefund(), tx: { ...verifiedTransaction(), currency: "USD" } },
  ];
  for (const item of cases) {
    const fakeFetch: typeof fetch = async (input) => String(input).includes("/refund?")
      ? Response.json({ status: true, data: [item.refund] })
      : Response.json({ status: true, data: item.tx });
    const found = await findVerifiedPaystackRefund(fakeFetch, "test-secret", {
      ...claim, submission_allowed: false, reconciliation_only: true,
    });
    if (found) throw new Error("Mismatched provider record must not be accepted");
  }

  const duplicateFetch: typeof fetch = async (input) => String(input).includes("/refund?")
    ? Response.json({ status: true, data: [verifiedRefund(), verifiedRefund()] })
    : Response.json({ status: true, data: verifiedTransaction() });
  const duplicate = await findVerifiedPaystackRefund(duplicateFetch, "test-secret", {
    ...claim, submission_allowed: false, reconciliation_only: true,
  });
  if (duplicate) throw new Error("Duplicate stable references must remain ambiguous");
});
