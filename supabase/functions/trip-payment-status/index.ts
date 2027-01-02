import { createClient } from "npm:@supabase/supabase-js@2";
import { definitivePaystackFailure } from "./payment_status_helpers.ts";

const cors = {
  "Access-Control-Allow-Origin": "https://timovo.pages.dev",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Vary": "Origin",
};

function reply(body: unknown, status = 200, origin = "") {
  const headers = { ...cors, "Content-Type": "application/json" };
  if (origin === "https://timovo.pages.dev" || /^https:\/\/[a-z0-9-]+\.timovo\.pages\.dev$/.test(origin)) {
    headers["Access-Control-Allow-Origin"] = origin;
  }
  return new Response(JSON.stringify(body), { status, headers });
}

Deno.serve(async (req) => {
  const origin = req.headers.get("origin") ?? "";
  if (req.method === "OPTIONS") {
    const allowedOrigin = origin === "https://timovo.pages.dev" ||
      /^https:\/\/[a-z0-9-]+\.timovo\.pages\.dev$/.test(origin);
    return new Response("ok", {
      headers: {
        ...cors,
        ...(allowedOrigin ? { "Access-Control-Allow-Origin": origin } : {}),
        "Vary": "Origin",
      },
    });
  }
  if (req.method !== "POST") return reply({ error: "Method not allowed" }, 405, origin);

  const paystackSecret = Deno.env.get("PAYSTACK_SECRET_KEY");
  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!paystackSecret || !supabaseUrl || !anonKey || !serviceKey) {
    return reply({ error: "Payment verification is not configured yet." }, 503, origin);
  }
  if (!/^sk_(test|live)_/.test(paystackSecret) || (paystackSecret.startsWith("sk_live_") && Deno.env.get("PAYSTACK_ALLOW_LIVE_PAYMENTS") !== "true")) return reply({ error: "Payments are locked to test mode until live launch is approved." }, 503, origin);

  const authHeader = req.headers.get("Authorization") ?? "";
  const token = authHeader.replace(/^Bearer\s+/i, "");
  if (!token || token === authHeader) return reply({ error: "Sign in required." }, 401, origin);

  const userClient = createClient(supabaseUrl, anonKey, {
    global: { headers: { Authorization: `Bearer ${token}` } },
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data: userData, error: userError } = await userClient.auth.getUser(token);
  const { data: activeSession, error: activeSessionError } = await userClient.rpc("timovo_validate_active_session");
  if (activeSessionError || activeSession !== true) return reply({ error: "This TIMOVO login is no longer active. Sign in again on this device." }, 401, origin);
  if (userError || !userData.user?.id) return reply({ error: "Your session could not be verified." }, 401, origin);

  let body: { reference?: string };
  try { body = await req.json(); } catch { return reply({ error: "Invalid request." }, 400, origin); }
  const reference = typeof body.reference === "string" ? body.reference.trim() : "";
  if (!/^TIMOVO_[A-Fa-f0-9]{32}$/.test(reference)) return reply({ error: "Invalid payment reference." }, 400, origin);

  const admin = createClient(supabaseUrl, serviceKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data: attempt, error: attemptError } = await admin.from("trip_payment_attempts")
    .select("id,booking_id,payer_id,amount,currency,status,provider_reference")
    .eq("provider", "paystack")
    .eq("provider_reference", reference)
    .eq("payer_id", userData.user.id)
    .maybeSingle();

  if (attemptError || !attempt) return reply({ error: "Payment reference was not found for this account." }, 404, origin);
  if (["succeeded", "partially_refunded", "refunded"].includes(attempt.status)) {
    const { error: reconcileError } = await admin.rpc("record_verified_paystack_success", {
      p_provider_reference: reference,
      p_paid_at: new Date().toISOString(),
    });
    if (reconcileError) return reply({ error: "Payment is recorded, but cancellation/refund reconciliation needs retry. Do not pay again; contact support." }, 503, origin);
    return reply({ status: attempt.status, reference }, 200, origin);
  }
  if (attempt.status === "failed" || attempt.status === "cancelled") {
    // A provider-confirmed final outcome is useful to the passenger return page;
    // return it as data, not a generic HTTP error that hides the final status.
    return reply({ status: attempt.status, reference }, 200, origin);
  }
  if (attempt.status !== "pending") return reply({ status: attempt.status, reference }, 409, origin);

  const verifyResponse = await fetch(`https://api.paystack.co/transaction/verify/${encodeURIComponent(reference)}`, {
    headers: { Authorization: `Bearer ${paystackSecret}` },
    signal: AbortSignal.timeout(10000),
  });
  const verification = await verifyResponse.json().catch(() => ({}));
  const tx = verification?.data;
  const expectedDomain = paystackSecret.startsWith("sk_live_") ? "live" : "test";
  const expectedKobo = Math.round(Number(attempt.amount) * 100);
  if (!verifyResponse.ok || !verification.status ||
      tx?.reference !== reference || tx?.currency !== attempt.currency ||
      Number(tx?.amount) !== expectedKobo ||
      (tx?.domain && tx.domain !== expectedDomain) ||
      String(tx?.metadata?.booking_id ?? "") !== String(attempt.booking_id)) {
    return reply({ status: "pending", reference, message: "Paystack has not verified a matching final payment status yet." }, 200, origin);
  }

  if (tx.status !== "success") {
    const definitiveFailure = definitivePaystackFailure(tx.status);
    if (!definitiveFailure) {
      return reply({ status: "pending", reference, message: "Paystack has not confirmed a final payment outcome yet." }, 200, origin);
    }
    const { data: failed, error: failureUpdateError } = await admin.from("trip_payment_attempts")
      .update({ status: "failed", failure_code: `provider_verified_${definitiveFailure}` })
      .eq("id", attempt.id).eq("status", "pending").select("id").maybeSingle();
    if (failureUpdateError) {
      return reply({ error: "Paystack confirmed that this payment did not complete, but TIMOVO could not update its record. Refresh bookings before trying again." }, 503, origin);
    }
    const { data: current, error: currentError } = await admin.from("trip_payment_attempts")
      .select("status").eq("id", attempt.id).maybeSingle();
    if (currentError || !current) return reply({ error: "Payment status changed during recovery. Refresh bookings before trying again." }, 503, origin);
    if (["succeeded", "partially_refunded", "refunded"].includes(current.status)) {
      return reply({ status: current.status, reference }, 200, origin);
    }
    if (current.status !== "failed") {
      return reply({ error: "Payment status changed during recovery. Refresh bookings before trying again." }, 409, origin);
    }
    return reply({ status: "failed", reference, message: "Paystack confirmed that this payment did not complete. You can start a new checkout." }, 200, origin);
  }

  const { data: recorded, error: updateError } = await admin.rpc("record_verified_paystack_success", {
    p_provider_reference: reference,
    p_paid_at: new Date().toISOString(),
  });

  if (updateError || !recorded?.payment_status) {
    return reply({ error: "Payment was verified but could not be safely reconciled. Do not pay again; contact TIMOVO support with the reference." }, 503, origin);
  }
  return reply({ status: "succeeded", reference }, 200, origin);
});