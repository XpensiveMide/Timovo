import { createClient } from "npm:@supabase/supabase-js@2";

const cors = {
  "Access-Control-Allow-Origin": "https://timovo.pages.dev",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Vary": "Origin",
};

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
  if (claimError || !claim?.payment_reference || !claim?.refund_reference || !Number.isSafeInteger(Number(claim.amount_kobo))) {
    return new Response(JSON.stringify({ error: claimError?.message ?? "Refund could not be prepared." }), { status: 409, headers });
  }

  const admin = createClient(url, service, { auth: { persistSession: false, autoRefreshToken: false } });
  const paystackResponse = await fetch("https://api.paystack.co/refund", {
    method: "POST",
    headers: { Authorization: `Bearer ${secret}`, "Content-Type": "application/json" },
    body: JSON.stringify({
      transaction: claim.payment_reference,
      amount: Number(claim.amount_kobo),
      currency: "NGN",
      reference: claim.refund_reference,
      customer_note: "TIMOVO trip refund",
      merchant_note: `Approved TIMOVO refund: ${claim.request_id}`,
    }),
  }).catch(() => null);

  if (!paystackResponse) return new Response(JSON.stringify({ status: "processing", message: "Submission outcome is being reconciled. Do not submit another refund." }), { status: 202, headers });
  const result = await paystackResponse.json().catch(() => ({}));
  if (!paystackResponse.ok || !result?.status || !result?.data) {
    await admin.from("trip_refund_requests").update({ status: "failed", provider_status: "submission_failed", updated_at: new Date().toISOString() })
      .eq("id", claim.request_id).eq("status", "processing");
    return new Response(JSON.stringify({ error: "Paystack did not accept the refund request. Review the request before retrying." }), { status: 502, headers });
  }

  const providerStatus = String(result.data.status ?? "pending").toLowerCase();
  const allowed = ["pending", "processing", "processed", "failed"];
  const status = providerStatus === "needs-attention" ? "needs_attention" :
    allowed.includes(providerStatus) ? providerStatus : "pending";
  const { data: saved, error: saveError } = await admin.from("trip_refund_requests").update({
    status, provider_status: providerStatus,
    provider_refund_id: result.data.id == null ? null : String(result.data.id),
    provider_refund_reference: String(result.data.reference ?? claim.refund_reference),
    updated_at: new Date().toISOString(),
    processed_at: status === "processed" ? (result.data.refunded_at ?? new Date().toISOString()) : null,
  }).eq("id", claim.request_id).eq("status", "processing")
    .select("payment_attempt_id").maybeSingle();

  if (saveError) return new Response(JSON.stringify({ error: "Paystack accepted the request but TIMOVO could not save its status. Reconcile using the refund reference.", reference: claim.refund_reference }), { status: 500, headers });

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
    const { data: completed, error: sumError } = await admin.from("trip_refund_requests")
      .select("amount").eq("payment_attempt_id", paymentAttemptId).eq("status", "processed");
    if (sumError) return new Response(JSON.stringify({ error: "Refund was processed but totals need reconciliation.", reference: claim.refund_reference }), { status: 202, headers });
    const refundedKobo = Math.round((completed ?? []).reduce((sum, row) => sum + Number(row.amount), 0) * 100);
    const { error: reconcileError } = await admin.rpc("reconcile_paystack_refund_totals", {
      p_provider_reference: claim.payment_reference,
      p_amount_refunded_kobo: refundedKobo,
      p_currency: "NGN",
      p_provider_updated_at: new Date().toISOString(),
    });
    if (reconcileError) return new Response(JSON.stringify({ error: "Refund was processed but payment totals need reconciliation.", reference: claim.refund_reference }), { status: 202, headers });
  }
  return new Response(JSON.stringify({ status, reference: claim.refund_reference, message: "Refund submitted to Paystack. The bank's processing time may vary." }), { status: 200, headers });
});
