import { createClient } from "npm:@supabase/supabase-js@2";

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
  if (!paystackSecret || !supabaseUrl || !anonKey || !serviceKey) return reply({ error: "Online payments are not configured yet. No charge has been made." }, 503, origin);
  if (!/^sk_(test|live)_/.test(paystackSecret) || (paystackSecret.startsWith("sk_live_") && Deno.env.get("PAYSTACK_ALLOW_LIVE_PAYMENTS") !== "true")) return reply({ error: "Payments are locked to test mode until live launch is approved." }, 503, origin);
  const authHeader = req.headers.get("Authorization") ?? "";
  const token = authHeader.replace(/^Bearer\s+/i, "");
  if (!token || token === authHeader) return reply({ error: "Sign in required." }, 401, origin);
  const userClient = createClient(supabaseUrl, anonKey, { global: { headers: { Authorization: `Bearer ${token}` } }, auth: { persistSession: false, autoRefreshToken: false } });
  const { data: userData, error: userError } = await userClient.auth.getUser(token);
  if (userError || !userData.user?.id || !userData.user.email) return reply({ error: "Your session could not be verified." }, 401, origin);
  let body: { booking_id?: unknown; idempotency_key?: unknown };
  try {
    const parsed: unknown = await req.json();
    if (!parsed || typeof parsed !== "object" || Array.isArray(parsed)) {
      return reply({ error: "Invalid request." }, 400, origin);
    }
    body = parsed as { booking_id?: unknown; idempotency_key?: unknown };
  } catch {
    return reply({ error: "Invalid request." }, 400, origin);
  }
  const bookingId = typeof body.booking_id === "string" ? body.booking_id.trim() : "";
  const idempotencyKey = typeof body.idempotency_key === "string" ? body.idempotency_key.trim() : "";
  if (!/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(bookingId) ||
      !/^[A-Za-z0-9._:-]{16,120}$/.test(idempotencyKey)) {
    return reply({ error: "A valid booking ID and idempotency key are required." }, 400, origin);
  }
  const admin = createClient(supabaseUrl, serviceKey, { auth: { persistSession: false, autoRefreshToken: false } });
  const { data: booking, error: bookingError } = await admin.from("bookings")
    .select("id,customer_id,status,agreed_fare,currency,driver_id,vehicle_id")
    .eq("id", bookingId).maybeSingle();
  if (bookingError || !booking || booking.customer_id !== userData.user.id) return reply({ error: "Booking not found." }, 404, origin);
  if (booking.status !== "accepted" || !booking.driver_id || !booking.agreed_fare || booking.currency !== "NGN") return reply({ error: "This trip is not ready for payment. Payment is available after a driver accepts the fare and before pickup." }, 409, origin);
  if (!booking.vehicle_id) return reply({ error: "The assigned vehicle could not be confirmed. No payment was started." }, 409, origin);
  const [driverResult, vehicleResult, licenceResult, vehicleDocumentsResult] = await Promise.all([
    admin.from("drivers").select("id,verification_status").eq("id", booking.driver_id).maybeSingle(),
    admin.from("vehicles").select("id,driver_id,verification_status").eq("id", booking.vehicle_id).eq("driver_id", booking.driver_id).maybeSingle(),
    admin.rpc("driver_has_current_license", { p_driver_id: booking.driver_id }),
    admin.rpc("vehicle_has_current_documents", { p_vehicle_id: booking.vehicle_id }),
  ]);
  if (driverResult.error || vehicleResult.error || licenceResult.error || vehicleDocumentsResult.error) {
    return reply({ error: "TIMOVO could not confirm the assigned driver's current approval and documents. No payment was started. Please refresh or contact support." }, 503, origin);
  }
  if (!driverResult.data || driverResult.data.verification_status !== "approved" ||
      !vehicleResult.data || vehicleResult.data.verification_status !== "approved" ||
      licenceResult.data !== true || vehicleDocumentsResult.data !== true) {
    return reply({ error: "The assigned driver or vehicle is no longer fully approved with current documents. No payment was started. Contact TIMOVO support for the next step." }, 409, origin);
  }
  const { data: existingPaid, error: paidLookupError } = await admin.from("trip_payment_attempts")
    .select("id,status,provider_reference,amount")
    .eq("booking_id", booking.id).eq("payer_id", userData.user.id).eq("provider", "paystack")
    .in("status", ["succeeded", "partially_refunded"])
    .order("created_at", { ascending: false }).limit(1).maybeSingle();
  if (paidLookupError) return reply({ error: "Could not verify the existing payment. No new charge was started." }, 503, origin);
  if (existingPaid) return reply({
    status: "already_paid", reference: existingPaid.provider_reference,
    amount: Number(existingPaid.amount), currency: "NGN",
    message: "This booking already has a successful online payment. No second charge was started."
  }, 200, origin);
  const { data: existingPending, error: pendingLookupError } = await admin.from("trip_payment_attempts")
    .select("id,status,provider_reference,checkout_url,created_at")
    .eq("booking_id", booking.id).eq("payer_id", userData.user.id).eq("provider", "paystack")
    .eq("status", "pending").order("created_at", { ascending: false }).limit(1).maybeSingle();
  if (pendingLookupError) return reply({
    error: "Could not verify whether a previous payment is still open. No new checkout was started. Please refresh or contact TIMOVO support."
  }, 503, origin);
  if (existingPending?.checkout_url) return reply({ authorization_url: existingPending.checkout_url, reference: existingPending.provider_reference, amount: Number(booking.agreed_fare), currency: "NGN", resumed: true }, 200, origin);
  if (existingPending) {
    // A pending attempt without a saved checkout URL is a recovery case,
    // regardless of age. Verify the same provider reference before deciding
    // whether it is paid, still processing, or definitively failed. Never
    // create a second checkout based only on elapsed time.
    let verifyResponse: Response;
    try {
      verifyResponse = await fetch(`https://api.paystack.co/transaction/verify/${encodeURIComponent(existingPending.provider_reference)}`, {
        headers: { Authorization: `Bearer ${paystackSecret}` },
      });
    } catch {
      return reply({ error: "We could not reach Paystack to verify the previous payment. No second checkout was started. Please try checking again shortly." }, 503, origin);
    }
    const verification = await verifyResponse.json().catch(() => ({}));
    const tx = verification?.data;
    const expectedKobo = Math.round(Number(booking.agreed_fare) * 100);
    if (!verifyResponse.ok || !verification.status || tx?.reference !== existingPending.provider_reference ||
        tx?.currency !== booking.currency || Number(tx?.amount) !== expectedKobo ||
        String(tx?.metadata?.booking_id ?? "") !== String(booking.id)) {
      return reply({ error: "We could not safely verify the previous payment attempt. No second checkout was started. Please contact TIMOVO support if this continues." }, 409, origin);
    }
    if (tx.status === "success") {
      const { data: reconciledPayment, error: recoverError } = await admin.rpc("record_verified_paystack_success", {
        p_provider_reference: existingPending.provider_reference,
        p_paid_at: new Date().toISOString(),
      });
      if (recoverError || !reconciledPayment?.payment_status) {
        return reply({ error: "Payment is confirmed by Paystack but TIMOVO could not safely reconcile the record. Do not pay again; contact support." }, 503, origin);
      }
      return reply({ status: "already_paid", reference: existingPending.provider_reference, amount: Number(booking.agreed_fare), currency: "NGN", message: "Your payment is already successful. No second charge was started." }, 200, origin);
    }
    if (!["failed", "abandoned"].includes(String(tx.status))) {
      return reply({ error: "Your previous payment is still being processed. No second checkout was started." }, 409, origin);
    }
    const { data: failedAttempt, error: failError } = await admin.from("trip_payment_attempts")
      .update({ status: "failed", failure_code: `provider_verified_${String(tx.status)}` })
      .eq("id", existingPending.id).eq("status", "pending").select("id").maybeSingle();
    if (failError) return reply({ error: "Could not safely close the previous payment attempt. No second checkout was started." }, 503, origin);
    if (!failedAttempt) {
      const { data: currentAttempt, error: currentError } = await admin.from("trip_payment_attempts")
        .select("status").eq("id", existingPending.id).maybeSingle();
      if (currentError || currentAttempt?.status !== "failed") {
        return reply({ error: "Payment status changed during verification. No second checkout was started." }, 409, origin);
      }
    }
  }
  const amountNaira = Number(booking.agreed_fare);
  const amountKobo = Math.round(amountNaira * 100);
  if (!Number.isSafeInteger(amountKobo) || amountKobo < 10000) return reply({ error: "Invalid trip fare." }, 400, origin);
  const reference = `TIMOVO_${crypto.randomUUID().replaceAll("-", "")}`;
  const { data: attempt, error: insertError } = await admin.from("trip_payment_attempts").insert({
    booking_id: booking.id, payer_id: userData.user.id, provider: "paystack", provider_reference: reference,
    idempotency_key: idempotencyKey, amount: amountNaira, currency: "NGN", status: "pending",
  }).select("id").single();
  if (insertError || !attempt) {
    // A parallel request may have reserved this booking or reused the same idempotency key.
    const { data: recovered, error: recoveryError } = await admin.from("trip_payment_attempts")
      .select("id,booking_id,payer_id,status,provider_reference,checkout_url,amount,currency")
      .eq("booking_id", booking.id).eq("payer_id", userData.user.id).eq("provider", "paystack")
      .in("status", ["created", "pending", "succeeded", "partially_refunded"])
      .order("created_at", { ascending: false }).limit(1).maybeSingle();
    if (!recoveryError && recovered) {
      if (["succeeded", "partially_refunded"].includes(recovered.status)) {
        return reply({ status: "already_paid", reference: recovered.provider_reference,
          amount: Number(recovered.amount), currency: recovered.currency,
          message: "This booking already has a successful online payment. No second charge was started." }, 200, origin);
      }
      if (recovered.checkout_url) {
        return reply({ authorization_url: recovered.checkout_url, reference: recovered.provider_reference,
          amount: Number(recovered.amount), currency: recovered.currency, resumed: true }, 200, origin);
      }
      return reply({ error: "A payment attempt is already being prepared. Please refresh your bookings shortly." }, 409, origin);
    }
    return reply({ error: "Could not create payment record. No new charge was started." }, 500, origin);
  }
  const allowedOrigin = origin === "https://timovo.pages.dev" || /^https:\/\/[a-z0-9-]+\.timovo\.pages\.dev$/.test(origin);
  const callbackUrl = allowedOrigin ? `${origin}/?payment=return` : "https://timovo.pages.dev/?payment=return";
  let response: Response;
  try {
    response = await fetch("https://api.paystack.co/transaction/initialize", {
      method: "POST",
      headers: { Authorization: `Bearer ${paystackSecret}`, "Content-Type": "application/json", "Idempotency-Key": idempotencyKey },
      body: JSON.stringify({ email: userData.user.email, amount: amountKobo, currency: "NGN", reference, callback_url: callbackUrl, metadata: { booking_id: booking.id, timovo_payment_reference: reference } }),
    });
  } catch {
    // A network exception does not prove Paystack failed to initialize the reference.
    // Keep the attempt pending so recovery cannot create a second payable checkout.
    return reply({ error: "We could not confirm whether Paystack started this checkout. Do not try to pay again yet; refresh your bookings shortly or contact TIMOVO support." }, 503, origin);
  }
  const result = await response.json().catch(() => ({}));
  if (!response.ok || !result.status || !result.data?.authorization_url) {
    // Only close an attempt when Paystack returned a definite client-side
    // rejection. A timeout, 5xx, or malformed response may hide a successful
    // initialization; keep it pending so the next request verifies the same
    // reference instead of creating a second payable checkout.
    const definitiveRejection = response.status >= 400 && response.status < 500 && result?.status === false;
    if (definitiveRejection) {
      await admin.from("trip_payment_attempts").update({
        status: "failed", failure_code: "provider_initialization_rejected"
      }).eq("id", attempt.id).eq("status", "pending");
      return reply({ error: "Paystack rejected this checkout request. No payment was started." }, 502, origin);
    }
    return reply({
      error: "We could not confirm whether Paystack started this checkout. Do not try to pay again yet; refresh your bookings shortly or contact TIMOVO support."
    }, 503, origin);
  }
  let { data: savedCheckout, error: checkoutUrlSaveError } = await admin.from("trip_payment_attempts")
    .update({ checkout_url: result.data.authorization_url }).eq("id", attempt.id).eq("status", "pending")
    .select("id").maybeSingle();
  let checkoutUrlPersisted = Boolean(savedCheckout) && !checkoutUrlSaveError;
  if (!checkoutUrlPersisted && checkoutUrlSaveError) {
    // Retry only the database save, against the same attempt and same URL.
    // Never call Paystack initialize again to recover a persistence failure.
    const retrySave = await admin.from("trip_payment_attempts")
      .update({ checkout_url: result.data.authorization_url }).eq("id", attempt.id).eq("status", "pending")
      .select("id").maybeSingle();
    savedCheckout = retrySave.data;
    checkoutUrlSaveError = retrySave.error;
    checkoutUrlPersisted = Boolean(savedCheckout) && !checkoutUrlSaveError;
  }
  if (!checkoutUrlPersisted) {
    // Keep the already-created URL usable for this passenger. A later request
    // verifies this same provider reference before any new attempt is allowed.
    const { data: currentAttempt, error: currentAttemptError } = await admin.from("trip_payment_attempts")
      .select("status,checkout_url").eq("id", attempt.id).maybeSingle();
    console.error("Paystack checkout URL could not be persisted after retry", {
      attemptId: attempt.id,
      error: checkoutUrlSaveError?.message ?? "No pending attempt row was updated",
      currentStatus: currentAttemptError ? "unavailable" : currentAttempt?.status ?? "missing",
      urlPresent: Boolean(currentAttempt?.checkout_url),
    });
  }
  return reply({ authorization_url: result.data.authorization_url, reference, amount: amountNaira, currency: "NGN",
    checkout_url_persisted: checkoutUrlPersisted,
    message: "Continue to Paystack to complete payment." }, 200, origin);
});