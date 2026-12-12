import { createClient } from "npm:@supabase/supabase-js@2";

const allowedOrigins = new Set(["https://timovo.pages.dev"]);
const corsHeaders = {
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Vary": "Origin",
};
function reply(body: unknown, status = 200, origin = "") {
  const headers = new Headers({ ...corsHeaders, "Content-Type": "application/json" });
  if (allowedOrigins.has(origin)) headers.set("Access-Control-Allow-Origin", origin);
  return new Response(JSON.stringify(body), { status, headers });
}
function nairaToKobo(value: unknown): number | null {
  if (typeof value !== "string" && typeof value !== "number") return null;
  const input = String(value).trim();
  if (!/^(?:0|[1-9]\d{0,8})(?:\.\d{1,2})?$/.test(input)) return null;
  const [naira, fraction = ""] = input.split(".");
  const kobo = BigInt(naira) * 100n + BigInt(fraction.padEnd(2, "0") || "0");
  if (kobo <= 0n || kobo > BigInt(Number.MAX_SAFE_INTEGER)) return null;
  return Number(kobo);
}
function safeError(message: string) {
  const known = [
    "A payout bank account is required",
    "A verified payout bank account is required",
    "An approved vehicle is required before payout",
    "Only an approved driver can request a payout",
    "Driver has unresolved financial reconciliation alerts",
    "Requested payout exceeds the available driver balance",
    "A payout request is already active for this driver",
    "Payout idempotency key was already used for a different request",
  ];
  return known.find(x => message.includes(x)) || "TIMOVO could not accept this payout request. Please refresh and try again.";
}

Deno.serve(async (req) => {
  const origin = req.headers.get("origin") ?? "";
  if (req.method === "OPTIONS") {
    if (!allowedOrigins.has(origin)) return new Response("Origin not allowed", { status: 403, headers: { Vary: "Origin" } });
    return new Response("ok", { headers: { ...corsHeaders, "Access-Control-Allow-Origin": origin } });
  }
  if (req.method !== "POST") return reply({ error: "Method not allowed" }, 405, origin);
  if (origin && !allowedOrigins.has(origin)) return reply({ error: "Origin not allowed" }, 403, origin);

  const url = Deno.env.get("SUPABASE_URL");
  const anon = Deno.env.get("SUPABASE_ANON_KEY");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!url || !anon || !serviceKey) return reply({ error: "Secure payout requests are not configured." }, 503, origin);

  const authorization = req.headers.get("Authorization") ?? "";
  const token = authorization.replace(/^Bearer\s+/i, "");
  if (!token || token === authorization) return reply({ error: "Sign in to continue." }, 401, origin);
  const userClient = createClient(url, anon, {
    global: { headers: { Authorization: "Bearer " + token } },
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data: authData, error: authError } = await userClient.auth.getUser(token);
  const driverId = authData.user?.id;
  if (authError || !driverId) return reply({ error: "Your session could not be verified." }, 401, origin);

  let body: any;
  try { body = await req.json(); } catch { return reply({ error: "Invalid request." }, 400, origin); }
  const admin = createClient(url, serviceKey, { auth: { persistSession: false, autoRefreshToken: false } });
  const { data: driver, error: driverError } = await admin.from("drivers")
    .select("id,verification_status").eq("id", driverId).maybeSingle();
  if (driverError || !driver || driver.verification_status !== "approved") {
    return reply({ error: "Only an approved driver can request a payout." }, 403, origin);
  }

  if (body?.action === "get_summary") {
    const { data, error } = await admin.rpc("timovo_get_driver_payout_summary", { p_driver_id: driverId });
    if (error) return reply({ error: safeError(error.message) }, 409, origin);
    return reply({ summary: data }, 200, origin);
  }

  if (body?.action !== "request") return reply({ error: "Unsupported payout action." }, 400, origin);
  const amountKobo = nairaToKobo(body.amount_ngn);
  const idempotencyKey = typeof body.idempotency_key === "string" ? body.idempotency_key : "";
  if (amountKobo === null || !/^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(idempotencyKey)) {
    return reply({ error: "Enter a valid payout amount and retry reference." }, 400, origin);
  }

  const { data: bank, error: bankError } = await admin.from("timovo_driver_payout_bank_accounts")
    .select("provider_recipient_code,status").eq("driver_id", driverId).maybeSingle();
  if (bankError || !bank || bank.status !== "verified") {
    return reply({ error: "Verify your payout bank account before requesting a payout." }, 409, origin);
  }

  const { data: request, error: requestError } = await admin.rpc("timovo_request_driver_payout", {
    p_driver_id: driverId,
    p_amount_kobo: amountKobo,
    p_provider_recipient_code: bank.provider_recipient_code,
    p_idempotency_key: idempotencyKey,
  });
  if (requestError) return reply({ error: safeError(requestError.message) }, 409, origin);

  const { data: summary } = await admin.rpc("timovo_get_driver_payout_summary", { p_driver_id: driverId });
  return reply({
    payout_request: request,
    summary: summary || null,
    transfer_sent: false,
    message: "Your payout request is recorded for administrator review. No bank transfer has been sent.",
  }, 200, origin);
});
