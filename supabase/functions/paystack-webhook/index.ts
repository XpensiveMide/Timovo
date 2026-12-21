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


async function getAuthoritativeProcessedRefundTotal(secret: string, paymentReference: string, expectedCurrency: string, expectedAmountKobo: number) {
  const txResponse = await fetch(`https://api.paystack.co/transaction/verify/${encodeURIComponent(paymentReference)}`, { headers: { Authorization: `Bearer ${secret}` } });
  const txResult = await txResponse.json().catch(() => ({}));
  const tx = txResult?.data;
  if (!txResponse.ok || !txResult?.status || !["success", "reversed"].includes(String(tx?.status ?? "").toLowerCase()) || tx?.reference !== paymentReference || tx?.currency !== expectedCurrency ||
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

  // Transfer webhooks are reconciled against Paystack's transfer verification API.
  // The signed webhook alone never changes a driver's available balance.
  const transferEvents = new Set(["transfer.success", "transfer.failed", "transfer.reversed"]);
  if (transferEvents.has(String(event?.event))) {
    const data = event.data ?? {};
    const transferReference = String(data.reference ?? "");
    if (!transferReference) return new Response("Transfer reference missing", { status: 400 });
    const { data: payout, error: payoutError } = await admin.from("timovo_driver_payout_requests")
      .select("id,driver_id,amount,currency,status,provider_reference,transfer_code")
      .eq("provider_reference", transferReference).maybeSingle();
    if (payoutError || !payout) return new Response("Unknown driver payout", { status: 404 });

    const verifyResponse = await fetch("https://api.paystack.co/transfer/verify/" + encodeURIComponent(transferReference), {
      headers: { Authorization: "Bearer " + secretKey },
    });
    const verification = await verifyResponse.json().catch(() => ({}));
    const transfer = verification?.data;
    if (!verifyResponse.ok || !verification?.status || !transfer ||
        String(transfer.reference) !== transferReference ||
        Number(transfer.amount) !== Math.round(Number(payout.amount) * 100) ||
        String(transfer.currency ?? "NGN") !== "NGN") {
      return new Response("Transfer verification mismatch; payout remains reserved", { status: 409 });
    }
    const verifiedStatus = String(transfer.status ?? "").toLowerCase();
    const payoutId = payout.id;
    const transferCode = String(transfer.transfer_code ?? payout.transfer_code ?? "");
    if (verifiedStatus === "success") {
      const { error: ledgerError } = await admin.from("timovo_driver_earnings_ledger").upsert({
        driver_id: payout.driver_id, amount: -Math.abs(Number(payout.amount)),
        entry_type: "payout_debit", currency: payout.currency,
        idempotency_key: "payout-transfer:" + payoutId + ":debit",
        description: "Confirmed Paystack driver withdrawal " + transferReference,
      }, { onConflict: "idempotency_key", ignoreDuplicates: true });
      if (ledgerError) return new Response("Transfer succeeded but driver ledger needs reconciliation", { status: 500 });
      const { error: payoutUpdateError } = await admin.from("timovo_driver_payout_requests")
        .update({ status: "paid", transfer_code: transferCode || null,
          transfer_completed_at: new Date().toISOString(), processed_at: new Date().toISOString(),
          transfer_failure_reason: null })
        .eq("id", payoutId).in("status", ["processing", "failed"]);
      if (payoutUpdateError) return new Response("Transfer succeeded but payout status needs reconciliation", { status: 500 });
      const { error: auditError } = await admin.from("timovo_driver_payout_audit").upsert({
        payout_request_id: payoutId, action: "transfer_succeeded",
        from_status: payout.status, to_status: "paid", provider_reference: transferReference,
        event_key: "payout:" + payoutId + ":transfer_succeeded",
        details: { amount: payout.amount, currency: payout.currency },
      }, { onConflict: "event_key", ignoreDuplicates: true });
      if (auditError) return new Response("Transfer succeeded but audit trail needs reconciliation", { status: 500 });
      return new Response("Transfer reconciled", { status: 200 });
    }
    if (verifiedStatus === "failed" || verifiedStatus === "reversed") {
      if (payout.status === "paid" || verifiedStatus === "reversed") {
        const { error: reversalError } = await admin.from("timovo_driver_earnings_ledger").upsert({
          driver_id: payout.driver_id, amount: Math.abs(Number(payout.amount)),
          entry_type: "adjustment", currency: payout.currency,
          idempotency_key: "payout-transfer:" + payoutId + ":reversal",
          description: "Reversed Paystack driver withdrawal " + transferReference,
        }, { onConflict: "idempotency_key", ignoreDuplicates: true });
        if (reversalError) return new Response("Transfer reversal needs driver ledger reconciliation", { status: 500 });
      }
      const { error: failedUpdateError } = await admin.from("timovo_driver_payout_requests")
        .update({ status: "failed", transfer_code: transferCode || null,
          transfer_failure_reason: "Paystack confirmed transfer status: " + verifiedStatus,
          processed_at: new Date().toISOString() }).eq("id", payoutId).neq("status", "failed");
      if (failedUpdateError) return new Response("Transfer failed but payout status needs reconciliation", { status: 500 });
      const { error: auditError } = await admin.from("timovo_driver_payout_audit").upsert({
        payout_request_id: payoutId, action: "transfer_failed",
        from_status: payout.status, to_status: "failed", provider_reference: transferReference,
        event_key: "payout:" + payoutId + ":transfer_failed",
        details: { provider_status: verifiedStatus },
      }, { onConflict: "event_key", ignoreDuplicates: true });
      if (auditError) return new Response("Transfer failed but audit trail needs reconciliation", { status: 500 });
      return new Response("Transfer failure reconciled", { status: 200 });
    }
    return new Response("Transfer is still processing", { status: 200 });
  }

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
      .select("id,provider_reference,currency,amount").eq("provider", "paystack").eq("provider_reference", transactionReference).maybeSingle();
    if (attemptError || !attempt) return new Response("Unknown refund transaction", { status: 404 });

    let requestQuery = admin.from("trip_refund_requests").select("id,status,amount")
      .eq("payment_attempt_id", attempt.id);
    const refundReference = String(data.refund_reference ?? data.reference ?? "");
    if (refundReference) requestQuery = requestQuery.eq("provider_refund_reference", refundReference);
    else if (data.id != null) requestQuery = requestQuery.eq("provider_refund_id", String(data.id));
    else requestQuery = requestQuery.in("status", ["processing", "pending", "needs_attention"]);
    let { data: requests, error: requestError } = await requestQuery.order("created_at", { ascending: false }).limit(2);
    // The first webhook can arrive before the API response has saved Paystack's
    // refund ID. In that case, fall back to the single open request for the payment.
    if (!requestError && !requests?.length && !refundReference && data.id != null) {
      const fallback = await admin.from("trip_refund_requests").select("id,status,amount")
        .eq("payment_attempt_id", attempt.id).in("status", ["processing", "pending", "needs_attention"])
        .order("created_at", { ascending: false }).limit(2);
      requests = fallback.data;
      requestError = fallback.error;
    }
    const refundStatus = refundEvents[event.event];
    if (requestError) return new Response("Could not locate refund request", { status: 500 });
    if (!requests?.length) {
      // Paystack may omit refund_reference on early events. A repeated processed
      // event can still be acknowledged safely when its amount matches a prior
      // processed request for this exact payment.
      if (refundStatus === "processed" && data.id == null && !refundReference && data.amount != null) {
        const { data: completedMatch, error: completedMatchError } = await admin.from("trip_refund_requests")
          .select("id,amount").eq("payment_attempt_id", attempt.id).eq("status", "processed")
          .order("created_at", { ascending: false }).limit(20);
        if (completedMatchError) return new Response("Could not verify duplicate refund event", { status: 500 });
        const eventAmount = Number(data.amount);
        if ((completedMatch ?? []).filter((row) => Math.round(Number(row.amount) * 100) === eventAmount).length === 1) {
          return new Response("Already processed", { status: 200 });
        }
      }
      return new Response("Refund request not found", { status: 404 });
    }
    if (requests.length > 1) return new Response("Refund event is ambiguous", { status: 409 });
    const request = requests[0];
    // needs_attention can return to processing after a Paystack retry.
    // Processed remains terminal; stale pending events cannot roll states back.
    const allowedRefundTransitions: Record<string, string[]> = {
      requested: ["pending", "processing", "needs_attention", "failed", "processed"],
      approved: ["pending", "processing", "needs_attention", "failed", "processed"],
      processing: ["needs_attention", "failed", "processed"],
      pending: ["processing", "needs_attention", "failed", "processed"],
      needs_attention: ["processing", "failed", "processed"],
      failed: ["processed"],
      processed: [],
    };
    if (request.status !== refundStatus &&
        !(allowedRefundTransitions[request.status] ?? []).includes(refundStatus)) {
      return new Response("Stale or invalid refund event ignored", { status: 200 });
    }
    const update: Record<string, unknown> = {
      status: refundStatus, provider_status: String(data.status ?? refundStatus),
      updated_at: new Date().toISOString(),
    };
    if (data.id != null) update.provider_refund_id = String(data.id);
    if (refundReference) update.provider_refund_reference = refundReference;
    if (refundStatus === "processed") update.processed_at = data.refunded_at ?? new Date().toISOString();
    const { error: updateError } = await admin.from("trip_refund_requests").update(update)
      .eq("id", request.id).neq("status", "processed");
    if (updateError) return new Response("Could not update refund status", { status: 500 });

    if (refundStatus === "processed") {
      let providerTotals;
      try { providerTotals = await getAuthoritativeProcessedRefundTotal(secretKey, transactionReference, attempt.currency, Math.round(Number(attempt.amount) * 100)); }
      catch { return new Response("Refund processed but Paystack refund history could not be reconciled", { status: 500 }); }
      const { error: reconcileError } = await admin.rpc("reconcile_paystack_refund_totals", {
        p_provider_reference: transactionReference, p_amount_refunded_kobo: providerTotals.totalKobo,
        p_currency: attempt.currency, p_provider_updated_at: providerTotals.updatedAt,
      });
      if (reconcileError) return new Response("Refund processed but payment totals need reconciliation", { status: 500 });
      // Once the authoritative cumulative refund total is stored, reverse the
      // corresponding driver net and platform fee if trip earnings were posted.
      const { error: earningsRefundError } = await admin.rpc("timovo_reconcile_trip_refund", {
        p_payment_reference: transactionReference,
      });
      if (earningsRefundError) return new Response("Refund totals are recorded but trip earnings need reconciliation", { status: 500 });
    }
    return new Response("OK", { status: 200 });
  }

  if (event?.event !== "charge.success" || !event?.data?.reference) return new Response("Ignored", { status: 200 });
  const reference = String(event.data.reference);
  const { data: attempt, error } = await admin.from("trip_payment_attempts").select("id,booking_id,amount,currency,status")
    .eq("provider", "paystack").eq("provider_reference", reference).maybeSingle();
  if (error || !attempt) return new Response("Unknown payment reference", { status: 404 });
  if (["succeeded", "partially_refunded", "refunded"].includes(attempt.status)) {
    const { error: reconcileError } = await admin.rpc("record_verified_paystack_success", {
      p_provider_reference: reference,
      p_paid_at: new Date().toISOString(),
    });
    if (reconcileError) return new Response("Payment was already captured but cancellation/refund reconciliation needs retry", { status: 500 });
    return new Response("Already processed", { status: 200 });
  }
  // A delayed charge.success can arrive after a local checkout timeout or an
  // initialization/network error marked the attempt failed. Paystack verification,
  // not the local timeout label, is authoritative for whether money was captured.
  if (!["pending", "failed"].includes(attempt.status)) return new Response("Payment is not eligible for recovery", { status: 409 });

  const verifyResponse = await fetch(`https://api.paystack.co/transaction/verify/${encodeURIComponent(reference)}`, { headers: { Authorization: `Bearer ${secretKey}` } });
  const verification = await verifyResponse.json().catch(() => ({}));
  const tx = verification?.data;
  const expectedKobo = Math.round(Number(attempt.amount) * 100);
  if (!verifyResponse.ok || !verification.status || tx?.status !== "success" || tx?.reference !== reference ||
      tx?.currency !== attempt.currency || Number(tx?.amount) !== expectedKobo ||
      String(tx?.metadata?.booking_id ?? "") !== String(attempt.booking_id)) return new Response("Payment verification mismatch", { status: 409 });

  const { data: recorded, error: updateError } = await admin.rpc("record_verified_paystack_success", {
    p_provider_reference: reference,
    p_paid_at: new Date().toISOString(),
  });
  if (updateError || !recorded?.payment_status) return new Response("Could not safely record payment and check cancellation refund status", { status: 500 });
  return new Response("OK", { status: 200 });
});
