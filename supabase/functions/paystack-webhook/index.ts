import { createClient } from "npm:@supabase/supabase-js@2";

function hex(bytes: Uint8Array) { return Array.from(bytes, (b) => b.toString(16).padStart(2, "0")).join(""); }
async function hmacSha512(secret: string, message: Uint8Array) {
  const key = await crypto.subtle.importKey("raw", new TextEncoder().encode(secret), { name: "HMAC", hash: "SHA-512" }, false, ["sign"]);
  return hex(new Uint8Array(await crypto.subtle.sign("HMAC", key, message)));
}
function constantTimeEqual(a: string, b: string) {
  if (a.length !== b.length) return false;
  let diff = 0; for (let i = 0; i < a.length; i++) diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return diff === 0;
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return new Response("Method not allowed", { status: 405 });
  const secretKey = Deno.env.get("PAYSTACK_SECRET_KEY");
  const webhookSecret = Deno.env.get("PAYSTACK_WEBHOOK_SECRET");
  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!secretKey || !supabaseUrl || !serviceKey) return new Response("Not configured", { status: 503 });
  if (!/^sk_(test|live)_/.test(secretKey) || (secretKey.startsWith("sk_live_") && Deno.env.get("PAYSTACK_ALLOW_LIVE_PAYMENTS") !== "true")) return new Response("Payments are locked until live launch is approved.", { status: 503 });

  const raw = new Uint8Array(await req.arrayBuffer());
  const newSignature = req.headers.get("Paystack-Signature");
  const legacySignature = req.headers.get("x-paystack-signature");
  let valid = false;
  if (newSignature && webhookSecret) {
    const parts = newSignature.split(",");
    const timestamp = parts.find((p) => p.startsWith("t="))?.slice(2);
    const signatures = parts.filter((p) => p.startsWith("v1=")).map((p) => p.slice(3).split(":").pop() ?? "");
    const ts = Number(timestamp);
    if (Number.isFinite(ts) && Math.abs(Date.now() / 1000 - ts) <= 300) {
      const prefix = new TextEncoder().encode(`${timestamp}.`);
      const signed = new Uint8Array(prefix.length + raw.length); signed.set(prefix); signed.set(raw, prefix.length);
      const expected = await hmacSha512(webhookSecret, signed);
      valid = signatures.some((sig) => /^[a-f0-9]{128}$/i.test(sig) && constantTimeEqual(expected, sig.toLowerCase()));
    }
  } else if (legacySignature) {
    const expected = await hmacSha512(secretKey, raw);
    valid = /^[a-f0-9]{128}$/i.test(legacySignature) && constantTimeEqual(expected, legacySignature.toLowerCase());
  }
  if (!valid) return new Response("Invalid signature", { status: 401 });

  let event: any;
  try { event = JSON.parse(new TextDecoder().decode(raw)); } catch { return new Response("Invalid JSON", { status: 400 }); }
  const admin = createClient(supabaseUrl, serviceKey, { auth: { persistSession: false, autoRefreshToken: false } });

  const refundEvents: Record<string, string> = {
    "refund.pending": "pending",
    "refund.processing": "processing",
    "refund.needs-attention": "needs_attention",
    "refund.failed": "failed",
    "refund.processed": "processed",
  };
  if (refundEvents[event?.event]) {
    const data = event.data ?? {};
    const transactionReference = String(data.transaction_reference ?? data.transaction?.reference ?? "");
    if (!transactionReference) return new Response("Refund transaction reference missing", { status: 400 });
    const { data: attempt, error: attemptError } = await admin.from("trip_payment_attempts")
      .select("id,provider_reference,currency").eq("provider", "paystack").eq("provider_reference", transactionReference).maybeSingle();
    if (attemptError || !attempt) return new Response("Unknown refund transaction", { status: 404 });

    let requestQuery = admin.from("trip_refund_requests").select("id,status")
      .eq("payment_attempt_id", attempt.id);
    const refundReference = String(data.refund_reference ?? data.reference ?? "");
    if (refundReference) requestQuery = requestQuery.eq("provider_refund_reference", refundReference);
    else requestQuery = requestQuery.in("status", ["processing", "pending", "needs_attention"]);
    const { data: requests, error: requestError } = await requestQuery.order("created_at", { ascending: false }).limit(1);
    if (requestError || !requests?.length) return new Response("Refund request not found", { status: 404 });
    const refundStatus = refundEvents[event.event];
    const update: Record<string, unknown> = {
      status: refundStatus, provider_status: String(data.status ?? refundStatus),
      updated_at: new Date().toISOString(),
    };
    if (data.id != null) update.provider_refund_id = String(data.id);
    if (refundReference) update.provider_refund_reference = refundReference;
    if (refundStatus === "processed") update.processed_at = data.refunded_at ?? new Date().toISOString();
    const { error: updateError } = await admin.from("trip_refund_requests").update(update).eq("id", requests[0].id);
    if (updateError) return new Response("Could not update refund status", { status: 500 });

    if (refundStatus === "processed") {
      const { data: completed, error: sumError } = await admin.from("trip_refund_requests")
        .select("amount").eq("payment_attempt_id", attempt.id).eq("status", "processed");
      if (sumError) return new Response("Could not reconcile processed refunds", { status: 500 });
      const refundedKobo = Math.round((completed ?? []).reduce((sum, row) => sum + Number(row.amount), 0) * 100);
      const { error: reconcileError } = await admin.rpc("reconcile_paystack_refund_totals", {
        p_provider_reference: transactionReference,
        p_amount_refunded_kobo: refundedKobo,
        p_currency: "NGN",
        p_provider_updated_at: new Date().toISOString(),
      });
      if (reconcileError) return new Response("Refund processed but payment totals need reconciliation", { status: 500 });
    }
    return new Response("OK", { status: 200 });
  }

  if (event?.event !== "charge.success" || !event?.data?.reference) return new Response("Ignored", { status: 200 });
  const reference = String(event.data.reference);
  const { data: attempt, error } = await admin.from("trip_payment_attempts").select("id,amount,currency,status")
    .eq("provider", "paystack").eq("provider_reference", reference).maybeSingle();
  if (error || !attempt) return new Response("Unknown payment reference", { status: 404 });
  if (attempt.status === "succeeded") return new Response("Already processed", { status: 200 });
  if (attempt.status !== "pending") return new Response("Payment is not pending", { status: 409 });

  const verifyResponse = await fetch(`https://api.paystack.co/transaction/verify/${encodeURIComponent(reference)}`, { headers: { Authorization: `Bearer ${secretKey}` } });
  const verification = await verifyResponse.json().catch(() => ({}));
  const tx = verification?.data;
  const expectedKobo = Math.round(Number(attempt.amount) * 100);
  if (!verifyResponse.ok || !verification.status || tx?.status !== "success" || tx?.reference !== reference ||
      tx?.currency !== attempt.currency || Number(tx?.amount) !== expectedKobo) return new Response("Payment verification mismatch", { status: 409 });

  const { error: updateError } = await admin.from("trip_payment_attempts")
    .update({ status: "succeeded", paid_at: new Date().toISOString(), failure_code: null })
    .eq("id", attempt.id).eq("status", "pending");
  if (updateError) return new Response("Could not record payment", { status: 500 });
  return new Response("OK", { status: 200 });
});
