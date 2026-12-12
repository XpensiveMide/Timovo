import { createClient } from "npm:@supabase/supabase-js@2";

const allowedOrigins = new Set([
  "https://timovo.pages.dev",
  "https://timovo.netlify.app",
]);
const corsHeaders = {
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Vary": "Origin",
};
function reply(body: unknown, status = 200, origin = "") {
  const headers = new Headers({ ...corsHeaders, "Content-Type": "application/json" });
  if (allowedOrigins.has(origin) || /^https:\/\/[a-z0-9-]+\.timovo\.pages\.dev$/.test(origin)) {
    headers.set("Access-Control-Allow-Origin", origin);
  }
  return new Response(JSON.stringify(body), { status, headers });
}
function normaliseName(value: string) {
  return value.normalize("NFKD").replace(/[\u0300-\u036f]/g, "")
    .toLowerCase().replace(/[^a-z0-9]+/g, " ").trim().replace(/\s+/g, " ");
}
async function paystackRequest(path: string, secret: string, init?: RequestInit) {
  const response = await fetch("https://api.paystack.co" + path, {
    ...init,
    headers: {
      Authorization: "Bearer " + secret,
      "Content-Type": "application/json",
      ...(init?.headers || {}),
    },
    signal: AbortSignal.timeout(15000),
  });
  let payload: any;
  try { payload = await response.json(); } catch { throw new Error("Payment provider returned an unreadable response."); }
  if (!response.ok || payload?.status !== true) {
    throw new Error("Payment provider could not complete this bank verification. Check the details and try again.");
  }
  return payload.data;
}

Deno.serve(async (req) => {
  const origin = req.headers.get("origin") ?? "";
  if (req.method === "OPTIONS") {
    if (!(allowedOrigins.has(origin) || /^https:\/\/[a-z0-9-]+\.timovo\.pages\.dev$/.test(origin))) {
      return new Response("Origin not allowed", { status: 403, headers: { Vary: "Origin" } });
    }
    return new Response("ok", { headers: { ...corsHeaders, "Access-Control-Allow-Origin": origin } });
  }
  if (req.method !== "POST") return reply({ error: "Method not allowed" }, 405, origin);

  const secret = Deno.env.get("PAYSTACK_SECRET_KEY");
  const url = Deno.env.get("SUPABASE_URL");
  const anon = Deno.env.get("SUPABASE_ANON_KEY");
  const service = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!secret || !url || !anon || !service) {
    return reply({ error: "Secure bank verification is not configured yet. No bank details were saved." }, 503, origin);
  }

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
  const admin = createClient(url, service, { auth: { persistSession: false, autoRefreshToken: false } });

  const { data: driver, error: driverError } = await admin.from("drivers")
    .select("id,verification_status").eq("id", driverId).maybeSingle();
  if (driverError || !driver || driver.verification_status !== "approved") {
    return reply({ error: "Only fully approved TIMOVO drivers can register a payout bank account." }, 403, origin);
  }
  const { data: approvedVehicle, error: vehicleError } = await admin.from("vehicles")
    .select("id").eq("driver_id", driverId).eq("verification_status", "approved").limit(1).maybeSingle();
  if (vehicleError || !approvedVehicle) {
    return reply({ error: "An approved vehicle is required before payout bank onboarding." }, 403, origin);
  }

  if (body?.action === "get_status") {
    const { data: saved, error: savedError } = await admin.from("timovo_driver_payout_bank_accounts")
      .select("bank_name,account_name,account_last4,status,verified_at")
      .eq("driver_id", driverId).maybeSingle();
    if (savedError) return reply({ error: "Could not load your saved payout account." }, 503, origin);
    return reply({ bank_account: saved ? {
      bank_name: saved.bank_name,
      account_name: saved.account_name,
      account_last4: saved.account_last4,
      status: saved.status,
      verified_at: saved.verified_at,
    } : null }, 200, origin);
  }

  if (body?.action === "list_banks") {
    try {
      const banks = await paystackRequest("/bank?country=nigeria&perPage=100", secret);
      const clean = (Array.isArray(banks) ? banks : [])
        .filter((b: any) => b?.active === true && b?.code && b?.name)
        .map((b: any) => ({ code: String(b.code), name: String(b.name) }))
        .sort((a: any, b: any) => a.name.localeCompare(b.name));
      return reply({ banks: clean }, 200, origin);
    } catch (error) {
      return reply({ error: error instanceof Error ? error.message : "Could not load supported banks." }, 502, origin);
    }
  }

  if (body?.action !== "verify_and_save") return reply({ error: "Unsupported bank action." }, 400, origin);
  const accountNumber = typeof body.account_number === "string" ? body.account_number.replace(/\s/g, "") : "";
  const bankCode = typeof body.bank_code === "string" ? body.bank_code.trim() : "";
  if (!/^\d{10}$/.test(accountNumber) || !/^[A-Za-z0-9_-]{2,20}$/.test(bankCode) ||
      body.confirm_account_name !== true) {
    return reply({ error: "Enter a valid 10-digit account number, choose a bank and confirm the verified account name." }, 400, origin);
  }

  const { data: profile, error: profileError } = await admin.from("profiles")
    .select("full_name").eq("id", driverId).maybeSingle();
  if (profileError || !profile?.full_name?.trim()) {
    return reply({ error: "Complete your legal name in your TIMOVO profile before adding a payout account." }, 409, origin);
  }

  try {
    const [resolved, banks] = await Promise.all([
      paystackRequest("/bank/resolve?account_number=" + encodeURIComponent(accountNumber) +
        "&bank_code=" + encodeURIComponent(bankCode), secret),
      paystackRequest("/bank?country=nigeria&perPage=100", secret),
    ]);
    const bank = (Array.isArray(banks) ? banks : []).find((b: any) => String(b.code) === bankCode && b.active === true);
    if (!bank) return reply({ error: "Choose an active Nigerian bank from the list." }, 400, origin);
    const resolvedName = String(resolved?.account_name || "").trim();
    if (!resolvedName || normaliseName(resolvedName) !== normaliseName(profile.full_name)) {
      return reply({
        error: "The verified bank account name must match your TIMOVO legal profile name. Update your profile or use your own matching account.",
        verified_account_name: resolvedName || null,
      }, 409, origin);
    }

    const recipient = await paystackRequest("/transferrecipient", secret, {
      method: "POST",
      body: JSON.stringify({
        type: "nuban",
        name: resolvedName,
        account_number: accountNumber,
        bank_code: bankCode,
        currency: "NGN",
      }),
    });
    const recipientCode = String(recipient?.recipient_code || "");
    if (!/^RCP_[A-Za-z0-9_-]{4,180}$/.test(recipientCode)) {
      return reply({ error: "The payment provider did not return a valid transfer recipient. No payout account was activated." }, 502, origin);
    }

    const { error: saveError } = await admin.from("timovo_driver_payout_bank_accounts").upsert({
      driver_id: driverId,
      provider: "paystack",
      provider_recipient_code: recipientCode,
      bank_code: bankCode,
      bank_name: String(bank.name),
      account_name: resolvedName,
      account_last4: accountNumber.slice(-4),
      verified_at: new Date().toISOString(),
      status: "verified",
    }, { onConflict: "driver_id" });
    if (saveError) return reply({ error: "The account was verified by the provider but TIMOVO could not securely save its recipient reference. Contact support before retrying." }, 503, origin);

    // Raw account number is deliberately not stored, returned, or logged.
    return reply({
      saved: true,
      bank_name: String(bank.name),
      account_name: resolvedName,
      account_last4: accountNumber.slice(-4),
      verified_at: new Date().toISOString(),
    }, 200, origin);
  } catch (error) {
    return reply({ error: error instanceof Error ? error.message : "Bank verification failed. Please retry." }, 502, origin);
  }
});
