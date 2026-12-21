import { createClient } from "npm:@supabase/supabase-js@2";

const json = (body: unknown, status = 200) => new Response(JSON.stringify(body), {
  status, headers: { "Content-Type": "application/json", "Cache-Control": "no-store" },
});
const equalSecret = (a: string, b: string) => {
  if (!a || a.length !== b.length) return false;
  let diff = 0; for (let i = 0; i < a.length; i++) diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return diff === 0;
};

Deno.serve(async (req) => {
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);
  const expectedSecret = Deno.env.get("TIMOVO_PAYOUT_WORKER_SECRET");
  const suppliedSecret = req.headers.get("x-timovo-payout-secret") ?? "";
  if (!expectedSecret || !equalSecret(expectedSecret, suppliedSecret)) return json({ error: "Unauthorized" }, 401);

  const enabled = Deno.env.get("TIMOVO_AUTOMATIC_PAYOUTS_ENABLED") === "true";
  const liveAllowed = Deno.env.get("PAYSTACK_ALLOW_LIVE_TRANSFERS") === "true";
  const url = Deno.env.get("SUPABASE_URL");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  const paystackKey = Deno.env.get("PAYSTACK_SECRET_KEY");
  if (!enabled) return json({ enabled: false, message: "Automatic payouts are disabled." }, 200);
  if (!url || !serviceKey || !paystackKey || !/^sk_(test|live)_/.test(paystackKey)) {
    return json({ error: "Payout worker is not configured." }, 503);
  }
  if (paystackKey.startsWith("sk_live_") && !liveAllowed) {
    return json({ error: "Live transfers are locked." }, 503);
  }

  const admin = createClient(url, serviceKey, { auth: { persistSession: false, autoRefreshToken: false } });
  const outcomes: Array<Record<string, unknown>> = [];

  async function recordFailure(row: any, reason: string, result: "failed" | "reversed" = "failed") {
    const { data, error } = await admin.rpc("timovo_finalize_driver_payout", {
      p_request_id: row.request_id ?? row.id,
      p_provider_reference: row.provider_reference,
      p_result: result,
      p_transfer_code: row.transfer_code ?? null,
      p_reason: reason.slice(0, 300),
    });
    if (error || !data?.finalized) throw error ?? new Error("Payout failure could not be finalized");
    outcomes.push({ request_id: row.request_id ?? row.id, status: data.status });
  }

  async function recordSuccess(row: any, transferCode?: string | null) {
    const { data, error } = await admin.rpc("timovo_finalize_driver_payout", {
      p_request_id: row.request_id ?? row.id,
      p_provider_reference: row.provider_reference,
      p_result: "success",
      p_transfer_code: transferCode ?? row.transfer_code ?? null,
      p_reason: null,
    });
    if (error || !data?.finalized) throw error ?? new Error("Payout success could not be finalized");
    outcomes.push({ request_id: row.request_id ?? row.id, status: data.status });
  }

  async function verifyTransfer(row: any) {
    const reference = String(row.provider_reference ?? "");
    if (!reference) return;
    const response = await fetch("https://api.paystack.co/transfer/verify/" + encodeURIComponent(reference), {
      headers: { Authorization: "Bearer " + paystackKey },
      signal: AbortSignal.timeout(15000),
    });
    const result = await response.json().catch(() => ({}));
    if (!response.ok || !result?.status || !result?.data) {
      outcomes.push({ request_id: row.request_id ?? row.id, status: "awaiting_provider_verification" });
      return;
    }
    const transfer = result.data;
    const amountKobo = Math.round(Number(row.amount) * 100);
    if (String(transfer.reference) !== reference || Number(transfer.amount) !== amountKobo ||
        String(transfer.currency ?? "NGN") !== "NGN") {
      outcomes.push({ request_id: row.request_id ?? row.id, status: "verification_mismatch_manual_review" });
      return;
    }
    const status = String(transfer.status ?? "").toLowerCase();
    if (status === "success") await recordSuccess(row, String(transfer.transfer_code ?? row.transfer_code ?? ""));
    else if (status === "failed" || status === "reversed") await recordFailure(row, "Paystack confirmed transfer status: " + status, status as "failed" | "reversed");
    else outcomes.push({ request_id: row.request_id ?? row.id, status: "processing" });
  }

  try {
    const { data: staleRows, error: staleError } = await admin.rpc("timovo_recover_stale_driver_payouts_v2", {
      p_age_minutes: 5, p_limit: 30,
    });
    if (staleError) throw staleError;
    for (const row of staleRows ?? []) {
      if (!row.transfer_submitted_at && !row.transfer_code) {
        const { data: released, error: releaseError } = await admin.rpc("timovo_release_unsubmitted_driver_payout", {
          p_request_id: row.request_id, p_provider_reference: row.provider_reference,
          p_reason: "Worker stopped before the transfer request was marked as submitted; safely returned to the queue.",
        });
        if (releaseError || !released?.released) {
          outcomes.push({ request_id: row.request_id, status: "unsubmitted_claim_requires_review" });
        } else {
          outcomes.push({ request_id: row.request_id, status: "requeued_after_worker_interruption" });
        }
      } else {
        await verifyTransfer(row);
      }
    }

    const { data: claimed, error: claimError } = await admin.rpc("timovo_claim_driver_payouts", { p_limit: 20 });
    if (claimError) throw claimError;
    for (const row of claimed ?? []) {
      const amountKobo = Math.round(Number(row.amount) * 100);
      if (!Number.isSafeInteger(amountKobo) || amountKobo < 100000) {
        await recordFailure(row, "Invalid payout amount.");
        continue;
      }
      // Check provider NGN liquidity before sending. The request remains reserved
      // in TIMOVO while the worker evaluates funds; no transfer is attempted if short.
      let balanceResponse: Response | null = null;
      let balanceResult: any = {};
      try {
        balanceResponse = await fetch("https://api.paystack.co/balance?currency=NGN", {
          headers: { Authorization: "Bearer " + paystackKey },
          signal: AbortSignal.timeout(15000),
        });
        balanceResult = await balanceResponse.json().catch(() => ({}));
      } catch {
        // This is a pre-transfer check: a network/timeout failure proves no
        // transfer request was sent, so the reservation can safely be released.
      }
      const ngnBalance = Array.isArray(balanceResult?.data)
        ? Number(balanceResult.data.find((entry: any) => entry?.currency === "NGN")?.balance ?? 0)
        : Number(balanceResult?.data?.balance ?? 0);
      if (!balanceResponse?.ok || !balanceResult?.status || !Number.isSafeInteger(ngnBalance)) {
        const { data: released, error: releaseError } = await admin.rpc("timovo_release_unsubmitted_driver_payout", {
          p_request_id: row.request_id, p_provider_reference: row.provider_reference,
          p_reason: "Paystack balance preflight failed or timed out; no transfer was submitted.",
        });
        if (releaseError || !released?.released) {
          outcomes.push({ request_id: row.request_id, status: "balance_unavailable_reserved_for_review" });
        } else {
          outcomes.push({ request_id: row.request_id, status: "queued_balance_check_retry" });
        }
        continue;
      }
      if (ngnBalance < amountKobo) {
        const { data: released, error: releaseError } = await admin.rpc("timovo_release_unsubmitted_driver_payout", {
          p_request_id: row.request_id, p_provider_reference: row.provider_reference,
          p_reason: "Insufficient available Paystack NGN balance; no transfer was submitted.",
        });
        if (releaseError || !released?.released) {
          outcomes.push({ request_id: row.request_id, status: "liquidity_hold_reserved_for_review" });
        } else {
          outcomes.push({ request_id: row.request_id, status: "waiting_for_payout_liquidity" });
        }
        continue;
      }
      const { data: markedSubmitted, error: markSubmittedError } = await admin.rpc("timovo_mark_driver_payout_submitted", {
        p_request_id: row.request_id, p_provider_reference: row.provider_reference,
      });
      if (markSubmittedError || markedSubmitted !== true) {
        outcomes.push({ request_id: row.request_id, status: "submission_not_marked_reserved_for_review" });
        continue;
      }
      const response = await fetch("https://api.paystack.co/transfer", {
        method: "POST",
        headers: { Authorization: "Bearer " + paystackKey, "Content-Type": "application/json" },
        body: JSON.stringify({
          source: "balance", amount: amountKobo, recipient: row.recipient_code,
          reason: "TIMOVO driver withdrawal", reference: row.provider_reference,
        }),
        signal: AbortSignal.timeout(20000),
      });
      const result = await response.json().catch(() => ({}));
      if (!response.ok || !result?.status || !result?.data) {
        // Do not release the reserved balance on an ambiguous provider response.
        // Recovery verifies the deterministic reference before any further action.
        outcomes.push({ request_id: row.request_id, status: "provider_response_requires_verification" });
        continue;
      }
      const transfer = result.data;
      if (String(transfer.reference) !== String(row.provider_reference) ||
          Number(transfer.amount) !== amountKobo || String(transfer.currency ?? "NGN") !== "NGN") {
        outcomes.push({ request_id: row.request_id, status: "provider_response_mismatch_manual_review" });
        continue;
      }
      const transferCode = String(transfer.transfer_code ?? "");
      if (transferCode) {
        await admin.from("timovo_driver_payout_requests").update({ transfer_code: transferCode })
          .eq("id", row.request_id).eq("status", "processing");
      }
      await admin.from("timovo_driver_payout_audit").upsert({
        payout_request_id: row.request_id, action: "transfer_created",
        from_status: "requested", to_status: "processing",
        provider_reference: row.provider_reference,
        event_key: "payout:" + row.request_id + ":transfer_created",
        details: { transfer_code: transferCode || null, amount: row.amount, currency: row.currency },
      }, { onConflict: "event_key", ignoreDuplicates: true });
      const status = String(transfer.status ?? "").toLowerCase();
      if (status === "success") await recordSuccess(row, transferCode);
      else if (status === "failed" || status === "reversed") await recordFailure(row, "Paystack transfer response status: " + status, status as "failed" | "reversed");
      else outcomes.push({ request_id: row.request_id, status: "processing" });
    }
    return json({ enabled: true, processed: outcomes.length, outcomes });
  } catch {
    return json({ error: "Payout worker encountered an error. Funds remain reserved pending reconciliation." }, 500);
  }
});
