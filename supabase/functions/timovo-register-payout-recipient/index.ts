import { createClient } from "npm:@supabase/supabase-js@2";

const cors = {
  "Access-Control-Allow-Origin": Deno.env.get("TIMOVO_ALLOWED_ORIGIN") ?? "https://timovo.pages.dev",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Vary": "Origin",
};

function json(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), {
    status, headers: { ...cors, "Content-Type": "application/json", "Cache-Control": "no-store" },
  });
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);

  const authorization = req.headers.get("Authorization") ?? "";
  const token = authorization.replace(/^Bearer\s+/i, "");
  if (!token || token === authorization) return json({ error: "Sign in again to continue." }, 401);

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  const paystackKey = Deno.env.get("PAYSTACK_SECRET_KEY");
  if (!supabaseUrl || !anonKey || !serviceKey || !paystackKey ||
      !/^sk_(test|live)_/.test(paystackKey) ||
      (paystackKey.startsWith("sk_live_") && Deno.env.get("PAYSTACK_ALLOW_LIVE_PAYMENTS") !== "true")) {
    return json({ error: "Secure bank verification is not configured." }, 503);
  }

  let body: Record<string, unknown>;
  try { body = await req.json(); } catch { return json({ error: "Invalid request." }, 400); }
  const accountNumber = String(body.account_number ?? "").trim();
  const bankCode = String(body.bank_code ?? "").trim();
  if (!/^\d{10}$/.test(accountNumber) || !/^\d{2,10}$/.test(bankCode)) {
    return json({ error: "Enter a valid 10-digit account number and select a supported bank." }, 400);
  }

  const userClient = createClient(supabaseUrl, anonKey, {
    auth: { persistSession: false, autoRefreshToken: false },
    global: { headers: { Authorization: `Bearer ${token}` } },
  });
  const { data: userData, error: userError } = await userClient.auth.getUser(token);
  if (userError || !userData?.user) return json({ error: "Your session is invalid. Sign in again." }, 401);
  const userId = userData.user.id;

  const admin = createClient(supabaseUrl, serviceKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data: driver, error: driverError } = await admin.from("drivers")
    .select("id,verification_status").eq("id", userId).maybeSingle();
  if (driverError) return json({ error: "Driver verification could not be checked." }, 503);
  if (!driver || driver.verification_status !== "approved") {
    return json({ error: "Only fully approved drivers can register a payout account." }, 403);
  }

  const { data: existing, error: existingError } = await admin.from("timovo_driver_payout_recipients")
    .select("recipient_code,account_last4,account_name,bank_name").eq("driver_id", userId).maybeSingle();
  if (existingError) return json({ error: "Payout account status could not be checked." }, 503);
  if (existing) return json({
    registered: true, already_registered: true,
    account_last4: existing.account_last4, account_name: existing.account_name,
    bank_name: existing.bank_name,
    message: "A verified payout account is already registered. Contact support for a protected account-change process.",
  }, 409);

  try {
    const resolveUrl = new URL("https://api.paystack.co/bank/resolve");
    resolveUrl.searchParams.set("account_number", accountNumber);
    resolveUrl.searchParams.set("bank_code", bankCode);
    const resolvedResponse = await fetch(resolveUrl, {
      headers: { Authorization: `Bearer ${paystackKey}` },
      signal: AbortSignal.timeout(15000),
    });
    const resolved = await resolvedResponse.json().catch(() => ({}));
    const accountName = String(resolved?.data?.account_name ?? "").trim();
    if (!resolvedResponse.ok || !resolved?.status || !accountName) {
      return json({ error: "The bank could not verify these account details. Check the number and bank." }, 422);
    }

    const recipientResponse = await fetch("https://api.paystack.co/transferrecipient", {
      method: "POST",
      headers: { Authorization: `Bearer ${paystackKey}`, "Content-Type": "application/json" },
      body: JSON.stringify({
        type: "nuban", name: accountName, account_number: accountNumber,
        bank_code: bankCode, currency: "NGN",
      }),
      signal: AbortSignal.timeout(15000),
    });
    const recipient = await recipientResponse.json().catch(() => ({}));
    const recipientCode = String(recipient?.data?.recipient_code ?? "");
    if (!recipientResponse.ok || !recipient?.status || !recipientCode) {
      return json({ error: "Paystack verified the account but could not create a transfer recipient. No TIMOVO payout has been made." }, 502);
    }

    let bankName = "Verified bank code " + bankCode;
    const banksUrl = new URL("https://api.paystack.co/bank");
    banksUrl.searchParams.set("country", "nigeria");
    banksUrl.searchParams.set("perPage", "100");
    banksUrl.searchParams.set("page", "1");
    const banksResponse = await fetch(banksUrl, {
      headers: { Authorization: "Bearer " + paystackKey },
      signal: AbortSignal.timeout(15000),
    });
    const banksResult = await banksResponse.json().catch(() => ({}));
    if (banksResponse.ok && banksResult?.status && Array.isArray(banksResult?.data)) {
      const matchedBank = banksResult.data.find((bank: any) => String(bank?.code) === bankCode);
      if (matchedBank?.name) bankName = String(matchedBank.name).slice(0, 120);
    }
    const { error: saveError } = await admin.from("timovo_driver_payout_recipients").insert({
      driver_id: userId, recipient_code: recipientCode, bank_code: bankCode,
      bank_name: bankName, account_name: accountName,
      account_last4: accountNumber.slice(-4), currency: "NGN",
    });
    if (saveError) {
      // Do not return recipient codes or account data to the browser. An orphan
      // Paystack recipient is harmless until a trusted payout worker references it.
      return json({ error: "The verified recipient could not be safely linked to your driver account. Contact support before trying again." }, 503);
    }

    return json({
      registered: true, account_last4: accountNumber.slice(-4),
      account_name: accountName, bank_name: bankName,
      message: "Your bank account has been verified and linked. Withdrawals are not enabled until automatic payout safeguards are activated.",
    });
  } catch {
    return json({ error: "Bank verification is temporarily unavailable. Please try again later." }, 503);
  }
});
