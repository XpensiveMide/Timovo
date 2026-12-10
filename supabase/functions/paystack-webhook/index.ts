import { createClient } from "npm:@supabase/supabase-js@2";

function hex(bytes: Uint8Array) {
  return Array.from(bytes, (b) => b.toString(16).padStart(2, "0")).join("");
}

async function hmacSha512(secret: string, message: Uint8Array) {
  const key = await crypto.subtle.importKey(
    "raw", new TextEncoder().encode(secret), { name: "HMAC", hash: "SHA-512" }, false, ["sign"],
  );
  return hex(new Uint8Array(await crypto.subtle.sign("HMAC", key, message)));
}

function constantTimeEqual(a: string, b: string) {
  if (a.length !== b.length) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i++) diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return diff === 0;
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return new Response("Method not allowed", { status: 405 });

  const secretKey = Deno.env.get("PAYSTACK_SECRET_KEY");
  const webhookSecret = Deno.env.get("PAYSTACK_WEBHOOK_SECRET");
  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!secretKey || !supabaseUrl || !serviceKey) return new Response("Not configured", { status: 503 });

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
      const signed = new Uint8Array(prefix.length + raw.length);
      signed.set(prefix);
      signed.set(raw, prefix.length);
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
  const refundEventStatuses: Record<string, string> = {
    "refund.pending": "pending",
    "refund.processing": "processing",
    "refund.needs-attention": "needs-attention",
    "refund.failed": "failed",
    "refund.processed": "processed",
  };
  const isRefundEvent = Object.prototype.hasOwnProperty.call(refundEventStatuses, event?.event);
  if (event?.event !== "charge.success" && !isRefundEvent) {
    return new Response("Ignored", { status: 200 });
  }

  const reference = String(isRefundEvent
    ? event?.data?.transaction_reference ?? ""
    : event?.data?.reference ?? "");
  if (!reference) return new Response("Missing transaction reference", { status: 400 });

  const admin = createClient(supabaseUrl, serviceKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });

  if (isRefundEvent) {
    const eventAmount = Number(event.data?.amount);
    if (event.data?.currency !== "NGN" || !Number.isSafeInteger(eventAmount) || eventAmount <= 0) {
      return new Response("Invalid refund event", { status: 400 });
    }

    const { data: refundAttempt, error: refundAttemptError } = await admin
      .from("trip_payment_attempts")
      .select("id,amount,currency,status")
      .eq("provider", "paystack")
      .eq("provider_reference", reference)
      .maybeSingle();
    if (refundAttemptError) return new Response("Could not find payment attempt", { status: 500 });
    if (!refundAttempt) return new Response("Unknown payment reference", { status: 404 });
    if (!["succeeded", "partially_refunded", "refunded"].includes(refundAttempt.status)) {
      return new Response("Payment is not in a refundable recorded state", { status: 409 });
    }

    // Resolve the original transaction and then retrieve its complete refund history.
    // Recomputing the total from Paystack avoids double-counting retried webhooks.
    const verifyResponse = await fetch(
      `https://api.paystack.co/transaction/verify/${encodeURIComponent(reference)}`,
      { headers: { Authorization: `Bearer ${secretKey}` } },
    );
    const verification = await verifyResponse.json().catch(() => ({}));
    const tx = verification?.data;
    const expectedKobo = Math.round(Number(refundAttempt.amount) * 100);
    if (!verifyResponse.ok || !verification?.status ||
      tx?.reference !== reference || tx?.currency !== refundAttempt.currency ||
      Number(tx?.amount) !== expectedKobo || !Number.isSafeInteger(Number(tx?.id))) {
      return new Response("Original transaction verification mismatch", { status: 409 });
    }

    const firstRefundResponse = await fetch(
      `https://api.paystack.co/refund?transaction=${encodeURIComponent(String(tx.id))}&perPage=100&page=1`,
      { headers: { Authorization: `Bearer ${secretKey}` } },
    );
    const firstRefundPage = await firstRefundResponse.json().catch(() => ({}));
    if (!firstRefundResponse.ok || !firstRefundPage?.status || !Array.isArray(firstRefundPage?.data)) {
      return new Response("Could not retrieve Paystack refund history", { status: 503 });
    }

    const pageCount = Number(firstRefundPage?.meta?.pageCount ?? 1);
    if (!Number.isSafeInteger(pageCount) || pageCount < 1 || pageCount > 20) {
      return new Response("Refund history requires manual reconciliation", { status: 503 });
    }

    const allRefunds: any[] = [...firstRefundPage.data];
    for (let page = 2; page <= pageCount; page++) {
      const pageResponse = await fetch(
        `https://api.paystack.co/refund?transaction=${encodeURIComponent(String(tx.id))}&perPage=100&page=${page}`,
        { headers: { Authorization: `Bearer ${secretKey}` } },
      );
      const pageBody = await pageResponse.json().catch(() => ({}));
      if (!pageResponse.ok || !pageBody?.status || !Array.isArray(pageBody?.data)) {
        return new Response("Could not retrieve complete Paystack refund history", { status: 503 });
      }
      allRefunds.push(...pageBody.data);
    }

    if (allRefunds.length === 0 || !allRefunds.some((refund) =>
      Number(refund?.amount) === eventAmount && refund?.currency === "NGN"
    )) {
      return new Response("Refund event could not be matched to provider refund history", { status: 409 });
    }

    let processedRefundKobo = 0;
    let latestProviderUpdate = 0;
    for (const refund of allRefunds) {
      const refundAmount = Number(refund?.amount);
      const updatedAt = Date.parse(String(refund?.updated_at ?? refund?.updatedAt ?? ""));
      if (
        Number(refund?.transaction) !== Number(tx.id) ||
        refund?.currency !== "NGN" ||
        !Number.isSafeInteger(refundAmount) || refundAmount <= 0 ||
        !["pending", "processing", "needs-attention", "failed", "processed"].includes(refund?.status) ||
        !Number.isFinite(updatedAt)
      ) {
        return new Response("Paystack refund history contains an invalid record", { status: 503 });
      }
      if (refund.status === "processed") processedRefundKobo += refundAmount;
      latestProviderUpdate = Math.max(latestProviderUpdate, updatedAt);
    }

    if (!Number.isSafeInteger(processedRefundKobo) || processedRefundKobo > expectedKobo) {
      return new Response("Paystack refund total exceeds the original payment", { status: 409 });
    }

    const { data: reconciliation, error: reconciliationError } = await admin.rpc(
      "reconcile_paystack_refund_totals",
      {
        p_provider_reference: reference,
        p_amount_refunded_kobo: processedRefundKobo,
        p_currency: "NGN",
        p_provider_updated_at: new Date(latestProviderUpdate).toISOString(),
      },
    );
    if (reconciliationError) return new Response("Could not record refund reconciliation", { status: 500 });
    return new Response(JSON.stringify({
      received: event.event,
      reconciled: true,
      result: reconciliation,
    }), { status: 200, headers: { "Content-Type": "application/json" } });
  }

  const { data: attempt, error } = await admin
    .from("trip_payment_attempts")
    .select("id,amount,currency,status")
    .eq("provider", "paystack")
    .eq("provider_reference", reference)
    .maybeSingle();
  if (error || !attempt) return new Response("Unknown payment reference", { status: 404 });
  if (attempt.status === "succeeded") return new Response("Already processed", { status: 200 });
  if (!["created", "pending"].includes(attempt.status)) {
    return new Response("Payment is not pending", { status: 409 });
  }

  const verifyResponse = await fetch(`https://api.paystack.co/transaction/verify/${encodeURIComponent(reference)}`, {
    headers: { Authorization: `Bearer ${secretKey}` },
  });
  const verification = await verifyResponse.json().catch(() => ({}));
  const tx = verification?.data;
  const expectedKobo = Math.round(Number(attempt.amount) * 100);

  if (!verifyResponse.ok || !verification.status || tx?.status !== "success" ||
      tx?.reference !== reference || tx?.currency !== attempt.currency ||
      Number(tx?.amount) !== expectedKobo) {
    return new Response("Payment verification mismatch", { status: 409 });
  }

  const { data: updatedAttempt, error: updateError } = await admin.from("trip_payment_attempts")
    .update({ status: "succeeded", paid_at: new Date().toISOString(), failure_code: null })
    .eq("id", attempt.id)
    .in("status", ["created", "pending"])
    .select("id")
    .maybeSingle();
  if (updateError) return new Response("Could not record payment", { status: 500 });

  // A duplicate webhook may have won the status update. Confirm the stored
  // result instead of acknowledging a payment that was not actually recorded.
  if (!updatedAttempt) {
    const { data: currentAttempt, error: currentError } = await admin
      .from("trip_payment_attempts")
      .select("status")
      .eq("id", attempt.id)
      .maybeSingle();
    if (currentError) return new Response("Could not confirm payment status", { status: 500 });
    if (currentAttempt?.status !== "succeeded") {
      return new Response("Payment status changed before confirmation", { status: 409 });
    }
  }

  return new Response("OK", { status: 200 });
});
