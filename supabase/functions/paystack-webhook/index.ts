import { createClient } from "npm:@supabase/supabase-js@2";
import {
  aggregateProcessedRefunds,
  fetchAllPaystackRefunds,
  refundHistoryContainsEvent,
  verifyPaystackSignature,
  verifyPaystackTransaction,
} from "./helpers.ts";

Deno.serve(async (req) => {
  if (req.method !== "POST") return new Response("Method not allowed", { status: 405 });

  const secretKey = Deno.env.get("PAYSTACK_SECRET_KEY");
  const webhookSecret = Deno.env.get("PAYSTACK_WEBHOOK_SECRET");
  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!secretKey || !supabaseUrl || !serviceKey) return new Response("Not configured", { status: 503 });

  const raw = new Uint8Array(await req.arrayBuffer());
  const valid = await verifyPaystackSignature(raw, req.headers, webhookSecret, secretKey);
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
    if (
      event.data?.status !== refundEventStatuses[event.event] ||
      event.data?.currency !== "NGN" ||
      !Number.isSafeInteger(eventAmount) || eventAmount <= 0
    ) {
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
      // Provider events can arrive out of order. A charge-success webhook may
      // still be in flight when a refund event arrives; ask Paystack to retry.
      if (["created", "pending"].includes(refundAttempt.status)) {
        return new Response("Payment confirmation is still pending; retry refund reconciliation", { status: 503 });
      }
      return new Response("Payment is not in a refundable recorded state", { status: 409 });
    }

    // Resolve the original transaction and then retrieve its complete refund history.
    // Recomputing the total from Paystack avoids double-counting retried webhooks.
    const expectedKobo = Math.round(Number(refundAttempt.amount) * 100);
    const tx = await verifyPaystackTransaction(
      fetch, secretKey, reference, expectedKobo, refundAttempt.currency, false,
    );
    if (!tx) return new Response("Original transaction verification mismatch", { status: 409 });

    const allRefunds = await fetchAllPaystackRefunds(fetch, secretKey, tx.id);
    if (!allRefunds) {
      return new Response("Could not retrieve complete Paystack refund history", { status: 503 });
    }

    if (!refundHistoryContainsEvent(
      allRefunds,
      Number(tx.id),
      eventAmount,
      "NGN",
      refundEventStatuses[event.event],
    )) {
      // Paystack may deliver the webhook before the refund appears in the list endpoint.
      // Return a retryable response rather than acknowledge and lose the reconciliation.
      return new Response("Refund is not visible in provider history yet; retry required", { status: 503 });
    }

    let processedRefundKobo: number;
    let latestProviderUpdate: number;
    try {
      ({ processedRefundKobo, latestProviderUpdate } = aggregateProcessedRefunds(allRefunds, Number(tx.id)));
    } catch {
      return new Response("Paystack refund history contains an invalid record", { status: 503 });
    }

    if (processedRefundKobo > expectedKobo) {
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

    // The database trigger normally reconciles the ledger atomically with the
    // refund aggregate update. Retry explicitly through the service-only RPC
    // so a previously held or concurrently updated settlement can be revisited.
    const { data: refundAttemptAfter, error: refundAttemptAfterError } = await admin
      .from("trip_payment_attempts")
      .select("id")
      .eq("provider", "paystack")
      .eq("provider_reference", reference)
      .maybeSingle();
    if (refundAttemptAfterError || !refundAttemptAfter) {
      return new Response("Refund was recorded but financial reconciliation needs retry", { status: 503 });
    }
    const { error: ledgerReconcileError } = await admin.rpc(
      "timovo_reconcile_trip_financials",
      { p_payment_attempt_id: refundAttemptAfter.id },
    );
    if (ledgerReconcileError) {
      return new Response("Refund was recorded but financial ledger reconciliation needs retry", { status: 503 });
    }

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

  const expectedKobo = Math.round(Number(attempt.amount) * 100);
  const tx = await verifyPaystackTransaction(
    fetch, secretKey, reference, expectedKobo, attempt.currency, true,
  );
  if (!tx) return new Response("Payment verification mismatch", { status: 409 });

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

  // Retry the server-side settlement reconciliation explicitly. The payment
  // row trigger also invokes it, making the operation safe to repeat by key.
  const { error: ledgerReconcileError } = await admin.rpc(
    "timovo_reconcile_trip_financials",
    { p_payment_attempt_id: attempt.id },
  );
  if (ledgerReconcileError) {
    return new Response("Payment was recorded but financial ledger reconciliation needs retry", { status: 503 });
  }

  return new Response("OK", { status: 200 });
});
