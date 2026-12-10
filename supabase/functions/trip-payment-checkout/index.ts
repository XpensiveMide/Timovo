import { createClient } from "npm:@supabase/supabase-js@2";

const cors = {
  "Access-Control-Allow-Origin": "https://timovo.pages.dev",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Vary": "Origin",
};

function isAllowedOrigin(origin: string) {
  return origin === "https://timovo.pages.dev" ||
    origin === "https://timovo.netlify.app" ||
    /^https:\/\/[a-z0-9-]+\.timovo\.pages\.dev$/.test(origin);
}

function reply(body: unknown, status = 200, origin = "") {
  const headers = { ...cors, "Content-Type": "application/json" };
  if (isAllowedOrigin(origin)) headers["Access-Control-Allow-Origin"] = origin;
  return new Response(JSON.stringify(body), { status, headers });
}

Deno.serve(async (req) => {
  const origin = req.headers.get("origin") ?? "";
  if (req.method === "OPTIONS") {
    if (!isAllowedOrigin(origin)) {
      return new Response("Origin not allowed", {
        status: 403,
        headers: { "Vary": "Origin" },
      });
    }
    return new Response("ok", {
      headers: { ...cors, "Access-Control-Allow-Origin": origin, "Vary": "Origin" },
    });
  }
  if (req.method !== "POST") return reply({ error: "Method not allowed" }, 405, origin);

  const paystackSecret = Deno.env.get("PAYSTACK_SECRET_KEY");
  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!paystackSecret || !supabaseUrl || !anonKey || !serviceKey) {
    return reply({ error: "Online payments are not configured yet. No charge has been made." }, 503, origin);
  }

  const authHeader = req.headers.get("Authorization") ?? "";
  const token = authHeader.replace(/^Bearer\s+/i, "");
  if (!token || token === authHeader) return reply({ error: "Sign in required." }, 401, origin);

  const userClient = createClient(supabaseUrl, anonKey, {
    global: { headers: { Authorization: `Bearer ${token}` } },
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data: userData, error: userError } = await userClient.auth.getUser(token);
  if (userError || !userData.user?.id || !userData.user.email) {
    return reply({ error: "Your session could not be verified." }, 401, origin);
  }

  let body: { booking_id?: string; idempotency_key?: string };
  try {
    body = await req.json();
  } catch {
    return reply({ error: "Invalid request." }, 400, origin);
  }
  if (
    typeof body.booking_id !== "string" || !body.booking_id.trim() ||
    typeof body.idempotency_key !== "string" || !body.idempotency_key.trim() ||
    body.idempotency_key.length > 120
  ) {
    return reply({ error: "Booking and idempotency key are required." }, 400, origin);
  }

  const admin = createClient(supabaseUrl, serviceKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data: booking, error: bookingError } = await admin.from("bookings")
    .select("id,customer_id,status,agreed_fare,currency,driver_id")
    .eq("id", body.booking_id).maybeSingle();
  if (bookingError || !booking || booking.customer_id !== userData.user.id) {
    return reply({ error: "Booking not found." }, 404, origin);
  }
  if (
    booking.status !== "accepted" || !booking.driver_id || !booking.agreed_fare ||
    booking.currency !== "NGN"
  ) {
    return reply({
      error: "This trip is not ready for payment. Payment is available after a driver accepts the fare and before pickup.",
    }, 409, origin);
  }

  // A partially or fully refunded/reversed payment must never silently
  // fall through to a fresh checkout. Require support reconciliation first.
  const refundedPaymentLookup = await admin.from("trip_payment_attempts")
    .select("provider_reference,status,amount_refunded")
    .eq("booking_id", booking.id).eq("payer_id", userData.user.id).eq("provider", "paystack")
    .in("status", ["partially_refunded", "refunded"])
    .order("updated_at", { ascending: false }).limit(1).maybeSingle();

  if (refundedPaymentLookup.error) {
    return reply({ error: "Could not confirm the refund status for this trip. Please retry shortly." }, 503, origin);
  }
  if (refundedPaymentLookup.data) {
    return reply({
      error: "A previous payment for this trip has been refunded or reversed. Please contact TIMOVO support before making another payment.",
      reference: refundedPaymentLookup.data.provider_reference,
      payment_status: refundedPaymentLookup.data.status,
      amount_refunded: Number(refundedPaymentLookup.data.amount_refunded),
      currency: "NGN",
    }, 409, origin);
  }

  // Never initialize a second charge for a booking that already has a
  // successful Paystack payment recorded.
  const { data: successfulPayment, error: successfulLookupError } = await admin.from("trip_payment_attempts")
    .select("provider_reference,amount,currency,paid_at")
    .eq("booking_id", booking.id).eq("payer_id", userData.user.id).eq("provider", "paystack")
    .eq("status", "succeeded")
    .order("paid_at", { ascending: false }).limit(1).maybeSingle();

  if (successfulLookupError) {
    return reply({ error: "Could not confirm whether this trip has already been paid. Please retry shortly." }, 503, origin);
  }
  if (successfulPayment) {
    return reply({
      message: "This trip already has a confirmed online payment.",
      reference: successfulPayment.provider_reference,
      amount: Number(successfulPayment.amount),
      currency: successfulPayment.currency,
      paid: true,
    }, 200, origin);
  }

  // Reuse any open attempt. The database partial unique index is the final
  // concurrency guard when two checkout requests pass this read together.
  const { data: existingPending, error: existingLookupError } = await admin.from("trip_payment_attempts")
    .select("id,status,provider_reference,checkout_url,created_at")
    .eq("booking_id", booking.id).eq("payer_id", userData.user.id).eq("provider", "paystack")
    .in("status", ["created", "pending"])
    .order("created_at", { ascending: false }).limit(1).maybeSingle();

  if (existingLookupError) {
    return reply({ error: "Could not check the current payment attempt. Please retry shortly." }, 503, origin);
  }
  if (existingPending) {
    // Always verify an existing reference before resuming its checkout URL.
    // A delayed webhook must not make an already-paid link look payable again.
    // Never expire an attempt merely because time has passed; its link may remain usable.
    let verification: any;
    try {
      const verifyResponse = await fetch(
        `https://api.paystack.co/transaction/verify/${encodeURIComponent(existingPending.provider_reference)}`,
        { headers: { Authorization: `Bearer ${paystackSecret}` } },
      );
      verification = await verifyResponse.json().catch(() => null);
      if (!verifyResponse.ok || !verification?.status || !verification?.data) {
        return reply({
          error: "A previous payment is awaiting confirmation. Please do not start another payment. Try again shortly.",
        }, 409, origin);
      }
    } catch {
      return reply({
        error: "We could not confirm the previous payment attempt. Please do not pay again yet.",
      }, 503, origin);
    }

    const prior = verification.data;
    const expectedKobo = Math.round(Number(booking.agreed_fare) * 100);
    if (
      prior.reference !== existingPending.provider_reference ||
      prior.currency !== "NGN" ||
      Number(prior.amount) !== expectedKobo
    ) {
      return reply({
        error: "The previous payment details need support review. Do not make another payment.",
      }, 409, origin);
    }
    if (prior.status === "success") {
      const { data: reconciled, error: reconcileError } = await admin.from("trip_payment_attempts")
        .update({ status: "succeeded", paid_at: new Date().toISOString(), failure_code: null })
        .eq("id", existingPending.id).in("status", ["created", "pending"])
        .select("id").maybeSingle();
      if (reconcileError) {
        return reply({ error: "Payment was found but could not yet be recorded. Please refresh shortly." }, 503, origin);
      }
      if (!reconciled) {
        const { data: current, error: currentError } = await admin.from("trip_payment_attempts")
          .select("status").eq("id", existingPending.id).maybeSingle();
        if (currentError || current?.status !== "succeeded") {
          return reply({ error: "Payment was found, but its record changed during confirmation. Please contact TIMOVO support before retrying." }, 409, origin);
        }
      }
      return reply({
        message: "Payment confirmed.",
        reference: existingPending.provider_reference,
        amount: Number(booking.agreed_fare),
        currency: "NGN",
        paid: true,
      }, 200, origin);
    }
    if (prior.status === "failed" || prior.status === "abandoned") {
      const { error: closeError } = await admin.from("trip_payment_attempts")
        .update({ status: "failed", failure_code: `provider_${prior.status}` })
        .eq("id", existingPending.id).in("status", ["created", "pending"]);
      if (closeError) {
        return reply({ error: "The previous payment outcome is confirmed, but the record needs a retry. Please try again shortly." }, 503, origin);
      }
    } else if (["ongoing", "pending", "processing"].includes(prior.status)) {
      if (existingPending.checkout_url) {
        return reply({
          authorization_url: existingPending.checkout_url,
          reference: existingPending.provider_reference,
          amount: Number(booking.agreed_fare),
          currency: "NGN",
          resumed: true,
        }, 200, origin);
      }
      return reply({
        error: "A previous payment is still processing. Please wait for confirmation before trying again.",
      }, 409, origin);
    } else {
      // Reversed or unknown provider states must never be treated as a payable checkout.
      return reply({
        error: "The previous payment has an unusual status and needs support review. Do not make another payment yet.",
      }, 409, origin);
    }
  }

  const amountNaira = Number(booking.agreed_fare);
  const amountKobo = Math.round(amountNaira * 100);
  if (!Number.isSafeInteger(amountKobo) || amountKobo < 10000) {
    return reply({ error: "Invalid trip fare." }, 400, origin);
  }

  const reference = `TIMOVO_${crypto.randomUUID().replaceAll("-", "")}`;
  const { data: attempt, error: insertError } = await admin.from("trip_payment_attempts").insert({
    booking_id: booking.id,
    payer_id: userData.user.id,
    provider: "paystack",
    provider_reference: reference,
    idempotency_key: body.idempotency_key,
    amount: amountNaira,
    currency: "NGN",
    status: "pending",
  }).select("id").single();

  if (insertError || !attempt) {
    // SQLSTATE 23505 is expected when another request wins the open-attempt
    // race. Re-read that attempt and resume it if Paystack has supplied a URL.
    if (insertError?.code === "23505") {
      const { data: concurrentAttempt, error: concurrentLookupError } = await admin.from("trip_payment_attempts")
        .select("provider_reference,checkout_url")
        .eq("booking_id", booking.id).eq("payer_id", userData.user.id).eq("provider", "paystack")
        .in("status", ["created", "pending"])
        .order("created_at", { ascending: false }).limit(1).maybeSingle();

      if (concurrentLookupError) {
        return reply({
          error: "A payment attempt may already be starting. Please refresh your bookings shortly.",
        }, 409, origin);
      }
      if (concurrentAttempt?.checkout_url) {
        return reply({
          authorization_url: concurrentAttempt.checkout_url,
          reference: concurrentAttempt.provider_reference,
          amount: amountNaira,
          currency: "NGN",
          resumed: true,
        }, 200, origin);
      }
      return reply({
        error: "A payment attempt is already being prepared. Please refresh your bookings shortly.",
      }, 409, origin);
    }
    return reply({ error: "Could not create payment record." }, 500, origin);
  }

  const callbackUrl = isAllowedOrigin(origin)
    ? `${origin}/?payment=return`
    : "https://timovo.pages.dev/?payment=return";
  let response: Response;
  try {
    response = await fetch("https://api.paystack.co/transaction/initialize", {
      method: "POST",
      headers: {
        Authorization: `Bearer ${paystackSecret}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        email: userData.user.email,
        amount: amountKobo,
        currency: "NGN",
        reference,
        callback_url: callbackUrl,
        metadata: { booking_id: booking.id, timovo_payment_reference: reference },
      }),
    });
  } catch {
    // The request may have reached Paystack even if the response was lost.
    // Keep the attempt pending so a second checkout cannot create a duplicate.
    return reply({
      error: "Checkout could not be confirmed. Do not pay again yet; TIMOVO is keeping this attempt safe while its status is checked.",
    }, 503, origin);
  }
  const result = await response.json().catch(() => null);
  if (response.status >= 500) {
    // A provider/server error can occur after the transaction was created.
    // Keep the reference pending and reconcile it through the verify endpoint.
    return reply({
      error: "Paystack could not confirm checkout creation. Do not pay again yet; TIMOVO will check this reference before another attempt.",
    }, 503, origin);
  }
  if (!response.ok) {
    // A provider 4xx response is a definitive initialization rejection.
    const { error: closeError } = await admin.from("trip_payment_attempts").update({
      status: "failed",
      failure_code: "provider_initialization_rejected",
    }).eq("id", attempt.id).eq("status", "pending");
    if (closeError) {
      return reply({ error: "The payment provider rejected checkout, but TIMOVO could not update its record. Please retry shortly." }, 503, origin);
    }
    return reply({ error: "Payment provider rejected checkout. No payment was completed." }, 502, origin);
  }
  if (!result?.status || !result.data?.authorization_url || result.data.reference !== reference) {
    // A malformed success response is ambiguous. Preserve the pending attempt.
    return reply({
      error: "Checkout response needs confirmation. Do not start another payment yet.",
    }, 503, origin);
  }

  const { error: saveUrlError } = await admin.from("trip_payment_attempts").update({
    checkout_url: result.data.authorization_url,
  }).eq("id", attempt.id).eq("status", "pending");
  // The URL is already available to this request, so return it even if saving
  // the resumable copy fails. The webhook can still reconcile the reference.
  return reply({
    authorization_url: result.data.authorization_url,
    reference,
    amount: amountNaira,
    currency: "NGN",
    message: saveUrlError
      ? "Continue to Paystack now. TIMOVO is also checking the payment record; keep this checkout link until payment is confirmed."
      : "Continue to Paystack to complete payment.",
  }, 200, origin);
});
