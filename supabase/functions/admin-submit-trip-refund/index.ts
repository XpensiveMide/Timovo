import { createClient } from "npm:@supabase/supabase-js@2";
import { isRefundReconciliationTransactionStatus } from "../paystack-webhook/helpers.ts";
import { submitOrReconcilePaystackRefund } from "./refund_submission.ts";

const cors = {
  "Access-Control-Allow-Origin": "https://timovo.pages.dev",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Vary": "Origin",
};


async function getAuthoritativeProcessedRefundTotal(secret: string, paymentReference: string, expectedCurrency: string, expectedAmountKobo: number) {
  const txResponse = await fetch(`https://api.paystack.co/transaction/verify/${encodeURIComponent(paymentReference)}`, { headers: { Authorization: `Bearer ${secret}` } });
  const txResult = await txResponse.json().catch(() => ({}));
  const tx = txResult?.data;
  if (!txResponse.ok || !txResult?.status || !isRefundReconciliationTransactionStatus(tx?.status) || tx?.reference !== paymentReference || tx?.currency !== expectedCurrency ||
      Number(tx?.amount) !== expectedAmountKobo || !Number.isSafeInteger(Number(tx?.id))) throw new Error("Paystack transaction verification failed");
  let totalKobo = 0, latestUpdatedAt = "", page = 1, pageCount = 1;
  do {
    const url = new URL("https://api.paystack.co/refund");
    url.searchParams.set("transaction", String(tx.id)); url.searchParams.set("perPage", "100"); url.searchParams.set("page", String(page));
    const response = await fetch(url, { headers: { Authorization: `Bearer ${secret}` } });
    const result = await response.json().catch(() => ({}));
    if (!response.ok || !result?.status || !Array.isArray(result?.data)) throw new Error("Paystack refund history unavailable");
    pageCount = Number(result?.meta?.pageCount ?? page);
    if (!Number.isSafeInteger(pageCount) || pageCount < 1 || pageCount > 100) throw new Error("Unsafe refund pagination result");
    for (const refund of result.data) {
      const refundTransaction = typeof refund?.transaction === "object" ? refund.transaction?.id : refund?.transaction;
      if (String(refundTransaction) !== String(tx.id)) continue;
      if (refund?.currency !== expectedCurrency) throw new Error("Refund currency mismatch");
      if (String(refund?.status).toLowerCase() === "processed") {
        const amount = Number(refund?.amount);
        if (!Number.isSafeInteger(amount) || amount < 0) throw new Error("Invalid processed refund amount");
        totalKobo += amount;
      }
      const updated = String(refund?.updatedAt ?? refund?.updated_at ?? refund?.refunded_at ?? "");
      if (updated && (!latestUpdatedAt || updated > latestUpdatedAt)) latestUpdatedAt = updated;
    }
    page += 1;
  } while (page <= pageCount);
  if (totalKobo > expectedAmountKobo) throw new Error("Refund total exceeds original payment");
  return { totalKobo, updatedAt: latestUpdatedAt ? new Date(latestUpdatedAt).toISOString() : new Date().toISOString() };
}

Deno.serve(async (req) => {
  const origin = req.headers.get("origin") ?? "";
  const headers = { ...cors, "Content-Type": "application/json" };
  if (origin === "https://timovo.pages.dev" || /^https:\/\/[a-z0-9-]+\.timovo\.pages\.dev$/.test(origin)) headers["Access-Control-Allow-Origin"] = origin;
  if (req.method === "OPTIONS") return new Response("ok", { headers });
  if (req.method !== "POST") return new Response(JSON.stringify({ error: "Method not allowed" }), { status: 405, headers });

  const secret = Deno.env.get("PAYSTACK_SECRET_KEY");
  const url = Deno.env.get("SUPABASE_URL");
  const anon = Deno.env.get("SUPABASE_ANON_KEY");
  const service = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!secret || !url || !anon || !service) return new Response(JSON.stringify({ error: "Refund service is not configured." }), { status: 503, headers });
  if (!/^sk_(test|live)_/.test(secret) || (secret.startsWith("sk_live_") && Deno.env.get("PAYSTACK_ALLOW_LIVE_PAYMENTS") !== "true")) return new Response(JSON.stringify({ error: "Refunds are locked until live payments are approved." }), { status: 503, headers });

  const auth = req.headers.get("Authorization") ?? "";
  const token = auth.replace(/^Bearer\s+/i, "");
  if (!token || token === auth) return new Response(JSON.stringify({ error: "Sign in required." }), { status: 401, headers });

  const userClient = createClient(url, anon, { global: { headers: { Authorization: `Bearer ${token}` } }, auth: { persistSession: false, autoRefreshToken: false } });
  const { data: user, error: userError } = await userClient.auth.getUser(token);
  if (userError || !user.user?.id) return new Response(JSON.stringify({ error: "Session could not be verified." }), { status: 401, headers });

  let body: { request_id?: string };
  try { body = await req.json(); } catch { return new Response(JSON.stringify({ error: "Invalid request." }), { status: 400, headers }); }
  if (!body.request_id || !/^[0-9a-f-]{36}$/i.test(body.request_id)) return new Response(JSON.stringify({ error: "A valid refund request is required." }), { status: 400, headers });

  const { data: claim, error: claimError } = await userClient.rpc("admin_claim_trip_refund_submission", { p_request_id: body.request_id });
  if (claimError || !claim?.payment_reference || !claim?.refund_reference ||
      !Number.isSafeInteger(Number(claim.amount_kobo)) ||
      !Number.isSafeInteger(Number(claim.payment_amount_kobo)) ||
      claim.currency !== "NGN" ||
      (claim.submission_allowed !== true && claim.reconciliation_only !== true)) {
    return new Response(JSON.stringify({ error: claimError?.message ?? "Refund could not be prepared." }), { status: 409, headers });
  }

  const admin = createClient(url, service, { auth: { persistSession: false, autoRefreshToken: false } });
  const refundData = await submitOrReconcilePaystackRefund(fetch, secret, {
    request_id: claim.request_id,
    payment_reference: claim.payment_reference,
    refund_reference: claim.refund_reference,
    amount_kobo: Number(claim.amount_kobo),
    payment_amount_kobo: Number(claim.payment_amount_kobo),
    currency: claim.currency,
    submission_allowed: claim.submission_allowed === true,
    reconciliation_only: claim.reconciliation_only === true,
  });

  if (!refundData) {
    await admin.from("trip_refund_requests").update({
      status: "needs_attention",
      provider_status: "submission_outcome_unconfirmed",
      provider_refund_reference: claim.refund_reference,
      updated_at: new Date().toISOString(),
    }).eq("id", claim.request_id).in("status", ["processing", "pending", "needs_attention"]);
    return new Response(JSON.stringify({
      status: "needs_attention",
      reference: claim.refund_reference,
      message: "Paystack's refund could not be verified. Automatic resubmission is blocked; another attempt can only look up this reference.",
    }), { status: 202, headers });
  }

  // Bind every Paystack response (including the normal success response) to
  // the exact payment, amount, currency and stable refund reference we submitted.
  const verifiedTransactionResponse = await fetch(
    `https://api.paystack.co/transaction/verify/${encodeURIComponent(claim.payment_reference)}`,
    { headers: { Authorization: `Bearer ${secret}` } },
  ).catch(() => null);
  const verifiedTransactionResult = verifiedTransactionResponse
    ? await verifiedTransactionResponse.json().catch(() => ({}))
    : {};
  const verifiedTransaction = verifiedTransactionResult?.data;
  const refundTransactionId = typeof refundData?.transaction === "object" && refundData.transaction !== null
    ? (refundData.transaction as Record<string, unknown>).id
    : refundData?.transaction;
  const refundMatchesSubmission = Boolean(
    verifiedTransactionResponse?.ok && verifiedTransactionResult?.status &&
    verifiedTransaction?.reference === claim.payment_reference &&
    verifiedTransaction?.currency === "NGN" &&
    Number(verifiedTransaction?.amount) === Number(claim.payment_amount_kobo) &&
    Number.isSafeInteger(Number(verifiedTransaction?.id)) &&
    refundTransactionId != null &&
    String(refundTransactionId) === String(verifiedTransaction.id) &&
    String(refundData?.reference ?? "") === claim.refund_reference &&
    refundData?.currency === "NGN" &&
    Number(refundData?.amount) === Number(claim.amount_kobo)
  );
  if (!refundMatchesSubmission) {
    await admin.from("trip_refund_requests").update({
      status: "needs_attention",
      provider_status: "submission_response_unverified",
      updated_at: new Date().toISOString(),
    }).eq("id", claim.request_id).in("status", ["processing", "pending", "needs_attention"]);
    return new Response(JSON.stringify({
      status: "needs_attention",
      message: "Paystack's refund response could not be matched to this exact payment and refund request. TIMOVO has paused further action for manual reconciliation.",
    }), { status: 202, headers });
  }

  const providerStatus = String(refundData.status ?? "pending").toLowerCase();
  const allowed = ["pending", "processing", "processed", "failed"];
  let status = providerStatus === "needs-attention" ? "needs_attention" :
    allowed.includes(providerStatus) ? providerStatus : "pending";
  let saveQuery = admin.from("trip_refund_requests").update({
    status, provider_status: providerStatus,
    provider_refund_id: refundData.id == null ? null : String(refundData.id),
    provider_refund_reference: String(refundData.reference ?? claim.refund_reference),
    updated_at: new Date().toISOString(),
    processed_at: status === "processed" ? (refundData.refunded_at ?? new Date().toISOString()) : null,
  }).eq("id", claim.request_id);

  // A stale provider snapshot must not roll back a newer webhook transition.
  // Only the untouched first-claim state may become pending from the initial POST.
  if (status === "pending" && claim.submission_allowed === true) {
    saveQuery = saveQuery.or("and(status.eq.processing,provider_status.eq.submission_claimed),status.eq.pending");
  } else {
    const allowedCurrentStatuses: Record<string, string[]> = {
      pending: ["pending"],
      processing: ["processing", "pending", "needs_attention"],
      needs_attention: ["processing", "pending", "needs_attention"],
      failed: ["processing", "pending", "needs_attention", "failed"],
      processed: ["requested", "approved", "processing", "pending", "needs_attention", "failed", "processed"],
    };
    saveQuery = saveQuery.in("status", allowedCurrentStatuses[status] ?? []);
  }

  // A stale provider lookup must never move a locally processed refund
  // backwards. Enforce this in the UPDATE predicate to protect concurrent
  // webhook/admin requests, then recover the already-processed row if blocked.
  if (status !== "processed") saveQuery = saveQuery.neq("status", "processed");
  const { data: savedRow, error: saveError } = await saveQuery
    .select("payment_attempt_id").maybeSingle();

  if (saveError) return new Response(JSON.stringify({ error: "Paystack accepted the request but TIMOVO could not save its status. Reconcile using the refund reference.", reference: claim.refund_reference }), { status: 500, headers });

  let saved = savedRow;
  if (!saved) {
    const { data: currentRequest, error: currentError } = await admin.from("trip_refund_requests")
      .select("payment_attempt_id,status").eq("id", claim.request_id).maybeSingle();
    if (currentError || !currentRequest) {
      return new Response(JSON.stringify({ error: "Refund status could not be confirmed in TIMOVO. Reconcile using the refund reference.", reference: claim.refund_reference }), { status: 202, headers });
    }
    if (currentRequest.status === "processed") {
      status = "processed";
      saved = { payment_attempt_id: currentRequest.payment_attempt_id };
    } else {
      return new Response(JSON.stringify({ error: "Refund status changed during reconciliation. Retry the lookup; no new refund will be submitted.", reference: claim.refund_reference }), { status: 202, headers });
    }
  }

  if (status === "processed") {
    let paymentAttemptId = saved?.payment_attempt_id;
    if (!paymentAttemptId) {
      const { data: currentRequest, error: currentError } = await admin.from("trip_refund_requests")
        .select("payment_attempt_id,status").eq("id", claim.request_id).maybeSingle();
      if (currentError || currentRequest?.status !== "processed") {
        return new Response(JSON.stringify({ error: "Refund was processed by Paystack; TIMOVO is reconciling the payment record.", reference: claim.refund_reference }), { status: 202, headers });
      }
      paymentAttemptId = currentRequest.payment_attempt_id;
    }
    const { data: paymentAttempt, error: paymentLookupError } = await admin.from("trip_payment_attempts").select("amount,currency").eq("id", paymentAttemptId).maybeSingle();
    if (paymentLookupError || !paymentAttempt) return new Response(JSON.stringify({ error: "Refund was processed but payment details need reconciliation.", reference: claim.refund_reference }), { status: 202, headers });
    let providerTotals;
    try { providerTotals = await getAuthoritativeProcessedRefundTotal(secret, claim.payment_reference, paymentAttempt.currency, Math.round(Number(paymentAttempt.amount) * 100)); }
    catch { return new Response(JSON.stringify({ error: "Refund was processed but Paystack refund history could not be reconciled.", reference: claim.refund_reference }), { status: 202, headers }); }
    const { error: reconcileError } = await admin.rpc("reconcile_paystack_refund_totals", {
      p_provider_reference: claim.payment_reference, p_amount_refunded_kobo: providerTotals.totalKobo,
      p_currency: paymentAttempt.currency, p_provider_updated_at: providerTotals.updatedAt,
    });
    if (reconcileError) return new Response(JSON.stringify({ error: "Refund was processed but payment totals need reconciliation.", reference: claim.refund_reference }), { status: 202, headers });
  }
  return new Response(JSON.stringify({ status, reference: claim.refund_reference, message: "Refund submitted to Paystack. The bank's processing time may vary." }), { status: 200, headers });
});
