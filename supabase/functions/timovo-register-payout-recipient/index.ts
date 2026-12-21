import { createClient } from "npm:@supabase/supabase-js@2";

const allowedOrigin = Deno.env.get("TIMOVO_ALLOWED_ORIGIN") ?? "https://timovo.pages.dev";
const cors = {
  "Access-Control-Allow-Origin": allowedOrigin,
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "GET, POST, OPTIONS",
  "Vary": "Origin",
};
function json(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), {
    status, headers: { ...cors, "Content-Type": "application/json", "Cache-Control": "no-store" },
  });
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (!["GET", "POST"].includes(req.method)) return json({ error: "Method not allowed" }, 405);

  const authorization = req.headers.get("Authorization") ?? "";
  const token = authorization.replace(/^Bearer\s+/i, "");
  if (!token || token === authorization) return json({ error: "Sign in again to continue." }, 401);

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  const paystackKey = Deno.env.get("PAYSTACK_SECRET_KEY");
  if (!supabaseUrl || !anonKey || !serviceKey || !paystackKey ||
      !/^sk_(test|live)_/.test(paystackKey) ||
      (paystackKey.startsWith("sk_live_") && Deno.env.get("PAYSTACK_ALLOW_LIVE_TRANSFERS") !== "true")) {
    return json({ error: "Secure bank verification is not configured." }, 503);
  }

  const userClient = createClient(supabaseUrl, anonKey, {
    auth: { persistSession: false, autoRefreshToken: false },
    global: { headers: { Authorization: "Bearer " + token } },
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
    return json({ error: "Only fully approved drivers can manage a payout account." }, 403);
  }

  if (req.method === "GET") {
    try {
      const banksUrl = new URL("https://api.paystack.co/bank");
      banksUrl.searchParams.set("country", "nigeria");
      banksUrl.searchParams.set("perPage", "100");
      banksUrl.searchParams.set("page", "1");
      const response = await fetch(banksUrl, {
        headers: { Authorization: "Bearer " + paystackKey },
        signal: AbortSignal.timeout(15000),
      });
      const result = await response.json().catch(() => ({}));
      if (!response.ok || !result?.status || !Array.isArray(result?.data)) {
        return json({ error: "The bank directory is temporarily unavailable." }, 502);
      }
      const banks = result.data.filter((bank: any) => bank?.active !== false && bank?.code && bank?.name)
        .map((bank: any) => ({ code: String(bank.code), name: String(bank.name) }))
        .sort((a: any, b: any) => a.name.localeCompare(b.name));
      return json({ banks });
    } catch {
      return json({ error: "The bank directory is temporarily unavailable." }, 503);
    }
  }

  let body: Record<string, unknown>;
  try { body = await req.json(); } catch { return json({ error: "Invalid request." }, 400); }
  const accountNumber = String(body.account_number ?? "").trim();
  const bankCode = String(body.bank_code ?? "").trim();
  if (!/^\d{10}$/.test(accountNumber) || !/^\d{2,10}$/.test(bankCode)) {
    return json({ error: "Enter a valid 10-digit account number and select a supported bank." }, 400);
  }

  const { data: existing, error: existingError } = await admin.from("timovo_driver_payout_recipients")
    .select("account_last4,account_name,bank_name").eq("driver_id", userId).maybeSingle();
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
      headers: { Authorization: "Bearer " + paystackKey },
      signal: AbortSignal.timeout(15000),
    });
    const resolved = await resolvedResponse.json().catch(() => ({}));
    const accountName = String(resolved?.data?.account_name ?? "").trim();
    if (!resolvedResponse.ok || !resolved?.status || !accountName) {
      return json({ error: "The bank could not verify these account details. Check the number and bank." }, 422);
    }

    const { data: profile, error: profileError } = await admin.from("profiles")
      .select("full_name").eq("id", userId).maybeSingle();
    if (profileError || !profile?.full_name) {
      return json({ error: "Your verified profile name is unavailable. Contact support before registering a payout account." }, 409);
    }
    const nameTokens = (value: string) => value.toLocaleLowerCase("en").replace(/[^a-z0-9 ]/g, " ")
      .split(/\s+/).filter((part) => part.length > 1);
    const profileTokens = nameTokens(String(profile.full_name));
    const bankTokens = new Set(nameTokens(accountName));
    if (!profileTokens.length || !profileTokens.every((part) => bankTokens.has(part))) {
      return json({ error: "The bank-account name does not match your TIMOVO profile name. Update your verified legal name or contact support; third-party payout accounts are not accepted." }, 422);
    }

    const banksUrl = new URL("https://api.paystack.co/bank");
    banksUrl.searchParams.set("country", "nigeria");
    banksUrl.searchParams.set("perPage", "100");
    banksUrl.searchParams.set("page", "1");
    const banksResponse = await fetch(banksUrl, {
      headers: { Authorization: "Bearer " + paystackKey },
      signal: AbortSignal.timeout(15000),
    });
    const banksResult = await banksResponse.json().catch(() => ({}));
    const matchedBank = banksResponse.ok && banksResult?.status && Array.isArray(banksResult?.data)
      ? banksResult.data.find((bank: any) => String(bank?.code) === bankCode)
      : null;
    if (!matchedBank?.name) return json({ error: "The selected bank could not be confirmed in Paystack's bank directory." }, 422);
    const bankName = String(matchedBank.name).slice(0, 120);

    const { data: claim, error: claimError } = await admin.rpc("timovo_claim_payout_recipient_registration", { p_driver_id: userId });
    if (claimError || !claim?.claimed || !claim?.claim_token) {
      return json({ error: claim?.state === "submitting" || claim?.state === "manual_review"
        ? "A previous bank-recipient registration may have reached Paystack. Contact support for reconciliation; do not retry."
        : "A bank-recipient registration is already in progress. Please wait and try again." }, 409);
    }
    const claimToken = String(claim.claim_token);
    const { data: submitting, error: submittingError } = await admin.rpc("timovo_mark_payout_recipient_submitting", {
      p_driver_id: userId, p_claim_token: claimToken,
    });
    if (submittingError || submitting !== true) {
      await admin.rpc("timovo_release_payout_recipient_claim", { p_driver_id: userId, p_claim_token: claimToken });
      return json({ error: "The secure registration lock expired. Please try again." }, 409);
    }

    const recipientResponse = await fetch("https://api.paystack.co/transferrecipient", {
      method: "POST",
      headers: { Authorization: "Bearer " + paystackKey, "Content-Type": "application/json" },
      body: JSON.stringify({
        type: "nuban", name: accountName, account_number: accountNumber,
        bank_code: bankCode, currency: "NGN",
      }),
      signal: AbortSignal.timeout(15000),
    });
    const recipient = await recipientResponse.json().catch(() => ({}));
    const recipientCode = String(recipient?.data?.recipient_code ?? "");
    if (!recipientResponse.ok || !recipient?.status || !recipientCode) {
      // Keep the registration in submitting state: the provider outcome may be
      // ambiguous, so another attempt could create a duplicate recipient.
      return json({ error: "Paystack's recipient-creation result could not be confirmed. Contact support for reconciliation before retrying." }, 502);
    }

    const { data: saved, error: saveError } = await admin.rpc("timovo_finalize_payout_recipient_registration", {
      p_driver_id: userId, p_claim_token: claimToken, p_recipient_code: recipientCode,
      p_bank_code: bankCode, p_bank_name: bankName, p_account_name: accountName,
      p_account_last4: accountNumber.slice(-4),
    });
    if (saveError || saved !== true) {
      return json({ error: "Paystack created a recipient but TIMOVO could not confirm the secure link. Contact support; do not retry registration." }, 503);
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
