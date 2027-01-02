import { canApplyRefundWebhookTransition, isConcurrentRefundEventStale, fetchAuthoritativeProcessedRefundTotal, matchUniqueRefundRequest, parseRefundWebhookAmount, verifyPaystackSignature } from "./helpers.ts";
import { createClient } from "npm:@supabase/supabase-js@2";

const MAX_WEBHOOK_BODY_BYTES = 1024 * 1024;

async function readBoundedBody(req: Request): Promise<Uint8Array | null> {
  const declaredLength = req.headers.get("content-length");
  if (declaredLength && /^\d+$/.test(declaredLength) && Number(declaredLength) > MAX_WEBHOOK_BODY_BYTES) {
    return null;
  }
  if (!req.body) return new Uint8Array();
  const reader = req.body.getReader();
  const chunks: Uint8Array[] = [];
  let total = 0;
  try {
    while (true) {
      const { done, value } = await reader.read();
      if (done) break;
      total += value.byteLength;
      if (total > MAX_WEBHOOK_BODY_BYTES) {
        await reader.cancel();
        return null;
      }
      chunks.push(value);
    }
  } finally {
    reader.releaseLock();
  }
  const body = new Uint8Array(total);
  let offset = 0;
  for (const chunk of chunks) {
    body.set(chunk, offset);
    offset += chunk.byteLength;
  }
  return body;
}


Deno.serve(async (req) => {
  if (req.method !== "POST") return new Response("Method not allowed", { status: 405 });
  const secretKey = Deno.env.get("PAYSTACK_SECRET_KEY");
  const webhookSecret = Deno.env.get("PAYSTACK_WEBHOOK_SECRET");
  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!secretKey || !supabaseUrl || !serviceKey) return new Response("Not configured", { status: 503 });
  if (!/^sk_(test|live)_/.test(secretKey) || (secretKey.startsWith("sk_live_") && Deno.env.get("PAYSTACK_ALLOW_LIVE_PAYMENTS") !== "true")) return new Response("Payments are locked until live launch is approved.", { status: 503 });

  const raw = await readBoundedBody(req);
  if (!raw) return new Response("Webhook payload too large", { status: 413 });
  const hasModernSignature = req.headers.has("Paystack-Signature");
  if (hasModernSignature && !webhookSecret) {
    return new Response("Webhook signature configuration missing", { status: 503 });
  }
  const valid = await verifyPaystackSignature(raw, req.headers, webhookSecret, secretKey);
  if (!valid) return new Response("Invalid signature", { status: 401 });

  let event: any;
  try { event = JSON.parse(new TextDecoder().decode(raw)); } catch { return new Response("Invalid JSON", { status: 400 }); }
  const admin = createClient(supabaseUrl, serviceKey, { auth: { persistSession: false, autoRefreshToken: false } });

  const eventName = String(event?.event ?? "");
  const supportedEvents = new Set([
    "charge.success",
    "transfer.success", "transfer.failed", "transfer.reversed",
    "refund.pending", "refund.processing", "refund.needs-attention",
    "refund.failed", "refund.processed",
  ]);
  if (!supportedEvents.has(eventName)) return new Response("Ignored", { status: 200 });

  const data = event?.data ?? {};
  const digestBytes = new Uint8Array(await crypto.subtle.digest("SHA-256", raw));
  const payloadSha256 = Array.from(digestBytes, (b) => b.toString(16).padStart(2, "0")).join("");
  const environment = secretKey.startsWith("sk_live_") ? "live" : "test";
  let resourceReference = "";
  if (eventName === "charge.success" || eventName.startsWith("transfer.")) {
    resourceReference = String(data.reference ?? "");
  } else {
    const refundIdentity = data.id ?? data.refund_reference ?? data.reference;
    if (refundIdentity != null && String(refundIdentity).trim()) {
      resourceReference = "refund:" + String(refundIdentity).trim();
    } else {
      const transactionReference = String(data.transaction_reference ?? data.transaction?.reference ?? "unknown");
      const amount = String(data.amount ?? "unknown");
      resourceReference = "refund-fallback:" + transactionReference + ":" + amount + ":" + payloadSha256;
    }
  }
  if (!resourceReference || resourceReference.length > 512) {
    return new Response("Invalid webhook resource identity", { status: 400 });
  }
  const idempotencyKey = `paystack:${environment}:${eventName}:${resourceReference}`;
  if (idempotencyKey.length > 512) return new Response("Webhook identity too long", { status: 400 });

  const { data: claimRows, error: claimError } = await admin.rpc("claim_paystack_webhook_event", {
    p_idempotency_key: idempotencyKey,
    p_event_name: eventName,
    p_resource_reference: resourceReference,
    p_payload_sha256: payloadSha256,
    p_lease_seconds: 120,
  });
  if (claimError) return new Response("Webhook receipt could not be claimed", { status: 503 });
  const claim = Array.isArray(claimRows) ? claimRows[0] : claimRows;
  if (claim?.claim_status === "completed") return new Response("Duplicate webhook already processed", { status: 200 });
  if (claim?.claim_status === "busy") return new Response("Webhook is already being processed; retry shortly", { status: 503 });
  if (claim?.claim_status !== "claimed" || !claim?.claim_token) {
    return new Response("Webhook receipt claim was invalid", { status: 503 });
  }
  const claimToken = String(claim.claim_token);

  let response: Response;
  try {
    response = await (async (): Promise<Response> => {
        const transferEvents: Record<string, string> = {
    "transfer.success": "success",
    "transfer.failed": "failed",
    "transfer.reversed": "reversed",
  };
  if (transferEvents[event?.event]) {
    const data = event.data ?? {};
    const reference = String(data.reference ?? "");
    if (!/^[a-z0-9_-]{16,50}$/.test(reference)) return new Response("Invalid transfer reference", { status: 400 });
    const { data: transfer, error: transferError } = await admin.from("driver_payout_transfers")
      .select("reference,amount_kobo,currency,status,purpose,compensation_id,driver_id,recipient_code_snapshot").eq("reference", reference).maybeSingle();
    if (transferError || !transfer) return new Response("Unknown driver transfer reference", { status: 404 });
    const recipientCodeSnapshot = String(transfer.recipient_code_snapshot ?? "");
    if (!/^RCP_[A-Za-z0-9]+$/.test(recipientCodeSnapshot)) return new Response("Payout recipient snapshot unavailable", { status: 409 });
    const verifyResponse = await fetch(`https://api.paystack.co/transfer/verify/${encodeURIComponent(reference)}`, {
      headers: { Authorization: `Bearer ${secretKey}` },
      signal: AbortSignal.timeout(10000),
    }).catch(() => null);
    if (!verifyResponse) return new Response("Paystack verification unavailable", { status: 503 });
    const verification = await verifyResponse.json().catch(() => ({}));
    const tx = verification?.data;
    const expectedStatus = transferEvents[event.event];
    const expectedDomain = secretKey.startsWith("sk_live_") ? "live" : "test";
    if (!verifyResponse.ok || verification?.status !== true ||
      tx?.reference !== reference || tx?.status !== expectedStatus ||
      tx?.currency !== transfer.currency || Number(tx?.amount) !== Number(transfer.amount_kobo) ||
      tx?.recipient?.recipient_code !== recipientCodeSnapshot ||
      (tx?.domain && tx.domain !== expectedDomain)) {
      return new Response("Paystack transfer verification mismatch", { status: 409 });
    }
    const { error: recordError } = await admin.rpc("record_paystack_driver_transfer_event", {
      p_reference: reference,
      p_status: expectedStatus,
      p_transfer_code: String(tx?.transfer_code ?? data.transfer_code ?? ""),
      p_verified_at: new Date().toISOString(),
      p_failure_reason: expectedStatus === "failed" ? String(tx?.failures?.message ?? tx?.reason ?? "Transfer failed") : null,
    });
    if (recordError) return new Response("Verified transfer could not be reconciled", { status: 500 });
    return new Response("OK", { status: 200 });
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

    const refundStatus = refundEvents[event.event];
    const amountKobo = parseRefundWebhookAmount(
      data.amount, data.currency, attempt.currency, Math.round(Number(attempt.amount) * 100),
    );
    if (amountKobo == null) return new Response("Refund amount or currency mismatch", { status: 400 });
    const allowedStatuses = ["requested", "approved", "processing", "pending", "needs_attention", "failed", "processed"];
    let requestQuery = admin.from("trip_refund_requests").select("id,status,amount,provider_refund_id")
      .eq("payment_attempt_id", attempt.id);
    const refundReference = String(data.refund_reference ?? data.reference ?? "");
    if (refundReference) requestQuery = requestQuery.eq("provider_refund_reference", refundReference);
    else if (data.id != null) requestQuery = requestQuery.eq("provider_refund_id", String(data.id));
    else requestQuery = requestQuery.in("status", allowedStatuses);
    let { data: requests, error: requestError } = await requestQuery.order("created_at", { ascending: false }).limit(100);
    if (requestError) return new Response("Could not locate refund request", { status: 500 });
    if (!refundReference && requests?.length === 100) {
      return new Response("Refund event is ambiguous", { status: 409 });
    }
    if (requests?.length) {
      const matched = matchUniqueRefundRequest(
        requests, amountKobo, data.id == null ? null : String(data.id),
        Boolean(data.id != null && !refundReference), allowedStatuses,
      );
      requests = matched ? [matched] : [];
    }
    // A provider ID may arrive before the API response has persisted it. Match
    // one open request only when its exact amount is unique and no saved ID conflicts.
    if (!requests?.length && !requestError && !refundReference && data.id != null) {
      const fallback = await admin.from("trip_refund_requests").select("id,status,amount,provider_refund_id")
        .eq("payment_attempt_id", attempt.id).in("status", ["processing", "pending", "needs_attention"])
        .order("created_at", { ascending: false }).limit(100);
      if (fallback.error) return new Response("Could not locate refund request", { status: 500 });
      if ((fallback.data ?? []).length === 100) return new Response("Refund event is ambiguous", { status: 409 });
      const matched = matchUniqueRefundRequest(
        fallback.data ?? [], amountKobo, String(data.id), true,
        ["processing", "pending", "needs_attention"],
      );
      requests = matched ? [matched] : [];
    }
    if (!requests?.length) return new Response("Refund request not found", { status: 404 });
    if (requests.length > 1) return new Response("Refund event is ambiguous", { status: 409 });
    const request = requests[0];
    // Processed is terminal; same-state duplicate events remain idempotent.
    if (!canApplyRefundWebhookTransition(request.status, refundStatus)) {
      return new Response("Stale or invalid refund event ignored", { status: 200 });
    }
    const update: Record<string, unknown> = {
      status: refundStatus, provider_status: String(data.status ?? refundStatus),
      updated_at: new Date().toISOString(),
    };
    if (data.id != null) update.provider_refund_id = String(data.id);
    if (refundReference) update.provider_refund_reference = refundReference;
    if (refundStatus === "processed") update.processed_at = data.refunded_at ?? new Date().toISOString();
    // Compare-and-set the exact status we matched above. This closes the
    // read/check/write race where an older provider event could otherwise
    // overwrite a newer transition after both handlers read the same row.
    const { data: updatedRequest, error: updateError } = await admin.from("trip_refund_requests")
      .update(update)
      .eq("id", request.id)
      .eq("status", request.status)
      .select("id,status")
      .maybeSingle();
    if (updateError) return new Response("Could not update refund status", { status: 500 });
    if (!updatedRequest) {
      // Another webhook may have won the compare-and-set. Re-read before
      // deciding whether this is a harmless duplicate/stale event or retryable.
      const { data: currentRequest, error: currentRequestError } = await admin.from("trip_refund_requests")
        .select("id,status")
        .eq("id", request.id)
        .maybeSingle();
      if (currentRequestError || !currentRequest) {
        return new Response("Could not confirm refund status after concurrent update", { status: 503 });
      }
      if (isConcurrentRefundEventStale(currentRequest.status, refundStatus)) {
        return new Response("Duplicate or stale refund event ignored", { status: 200 });
      }
      return new Response("Refund status changed concurrently; retry webhook", { status: 409 });
    }

    if (refundStatus === "processed") {
      let providerTotals;
      try { providerTotals = await fetchAuthoritativeProcessedRefundTotal(fetch, secretKey, transactionReference, attempt.currency, Math.round(Number(attempt.amount) * 100)); }
      catch { return new Response("Refund processed but Paystack refund history could not be reconciled", { status: 500 }); }
      const { error: reconcileError } = await admin.rpc("reconcile_paystack_refund_totals", {
        p_provider_reference: transactionReference, p_amount_refunded_kobo: providerTotals.processedRefundKobo,
        p_currency: attempt.currency, p_observed_at: providerTotals.observedAt,
      });
      if (reconcileError) return new Response("Refund processed but payment totals need reconciliation", { status: 500 });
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

  const verifyResponse = await fetch(`https://api.paystack.co/transaction/verify/${encodeURIComponent(reference)}`, { headers: { Authorization: `Bearer ${secretKey}` }, signal: AbortSignal.timeout(10000) });
  const verification = await verifyResponse.json().catch(() => ({}));
  const tx = verification?.data;
  const expectedDomain = secretKey.startsWith("sk_live_") ? "live" : "test";
  const expectedKobo = Math.round(Number(attempt.amount) * 100);
  if (!verifyResponse.ok || !verification.status || tx?.status !== "success" || tx?.reference !== reference ||
      tx?.currency !== attempt.currency || Number(tx?.amount) !== expectedKobo ||
      (tx?.domain && tx.domain !== expectedDomain) ||
      String(tx?.metadata?.booking_id ?? "") !== String(attempt.booking_id)) return new Response("Payment verification mismatch", { status: 409 });

  const { data: recorded, error: updateError } = await admin.rpc("record_verified_paystack_success", {
    p_provider_reference: reference,
    p_paid_at: new Date().toISOString(),
  });
  if (updateError || !recorded?.payment_status) return new Response("Could not safely record payment and check cancellation refund status", { status: 500 });
  return new Response("OK", { status: 200 });
    })();
  } catch {
    response = new Response("Webhook processing failed; retry delivery", { status: 503 });
  }

  if (response.ok) {
    const { data: completed, error: completeError } = await admin.rpc("complete_paystack_webhook_event", {
      p_idempotency_key: idempotencyKey,
      p_payload_sha256: payloadSha256,
      p_claim_token: claimToken,
    });
    const completion = Array.isArray(completed) ? completed[0] : completed;
    if (completeError || completion !== true) {
      return new Response("Webhook side effect completed but receipt acknowledgement failed; retry delivery", { status: 503 });
    }
    return response;
  }

  const { data: failed, error: failError } = await admin.rpc("fail_paystack_webhook_event", {
    p_idempotency_key: idempotencyKey,
    p_payload_sha256: payloadSha256,
    p_claim_token: claimToken,
    p_error: `Handler returned HTTP ${response.status}`,
  });
  const failureRecorded = Array.isArray(failed) ? failed[0] : failed;
  if (failError || failureRecorded !== true) {
    return new Response("Webhook failure could not be recorded; retry delivery", { status: 503 });
  }
  return response;
});\n