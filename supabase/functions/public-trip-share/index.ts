import { createClient } from "npm:@supabase/supabase-js@2";

const ALLOWED_ORIGIN = (origin: string) =>
  origin === "https://timovo.pages.dev" ||
  /^https:\/\/[a-z0-9-]+\.timovo\.pages\.dev$/.test(origin);

function reply(body: unknown, status = 200, origin = "") {
  const headers = new Headers({
    "Content-Type": "application/json",
    "Cache-Control": "no-store, private",
    "Pragma": "no-cache",
    "Vary": "Origin",
    "Access-Control-Allow-Headers": "apikey, content-type",
    "Access-Control-Allow-Methods": "POST, OPTIONS",
  });
  if (ALLOWED_ORIGIN(origin)) headers.set("Access-Control-Allow-Origin", origin);
  return new Response(JSON.stringify(body), { status, headers });
}

async function sha256(value: string): Promise<Uint8Array> {
  return new Uint8Array(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(value)));
}

Deno.serve(async (req: Request) => {
  const origin = req.headers.get("origin") ?? "";
  if (req.method === "OPTIONS") {
    if (origin && !ALLOWED_ORIGIN(origin)) return new Response("Forbidden origin", { status: 403 });
    return new Response(null, { status: 204, headers: {
      ...(ALLOWED_ORIGIN(origin) ? { "Access-Control-Allow-Origin": origin } : {}),
      "Access-Control-Allow-Headers": "apikey, content-type",
      "Access-Control-Allow-Methods": "POST, OPTIONS",
      "Vary": "Origin",
    }});
  }
  if (req.method !== "POST") return reply({ error: "Method not allowed." }, 405, origin);
  if (origin && !ALLOWED_ORIGIN(origin)) return reply({ error: "Origin not allowed." }, 403, origin);

  const raw = await req.text();
  if (new TextEncoder().encode(raw).byteLength > 512) return reply({ error: "Request too large." }, 413, origin);
  let body: Record<string, unknown>;
  try {
    const parsed: unknown = JSON.parse(raw);
    if (!parsed || typeof parsed !== "object" || Array.isArray(parsed)) throw new Error("Invalid body");
    body = parsed as Record<string, unknown>;
  } catch {
    return reply({ error: "Invalid request." }, 400, origin);
  }
  const token = typeof body.token === "string" ? body.token : "";
  if (!/^[a-f0-9]{64}$/.test(token)) {
    return reply({ valid: false, message: "This trip link is invalid or has expired." }, 200, origin);
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!supabaseUrl || !serviceKey) return reply({ error: "Trip sharing is temporarily unavailable." }, 503, origin);

  const admin = createClient(supabaseUrl, serviceKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const tokenHash = await sha256(token);
  const tokenHashHex = "\\x" + Array.from(tokenHash).map(byte => byte.toString(16).padStart(2, "0")).join("");
  const { data: withinLimit, error: limitError } = await admin.rpc(
    "consume_public_trip_share_rate_limit",
    { p_token_hash: tokenHashHex },
  );
  if (limitError || typeof withinLimit !== "boolean") {
    return reply({ error: "Trip sharing is temporarily unavailable." }, 503, origin);
  }
  if (!withinLimit) return reply({ error: "Too many refreshes for this link. Please wait a minute and try again." }, 429, origin);

  const { data, error } = await admin.rpc("get_public_trip_share", { p_token: token });
  if (error) return reply({ error: "The trip link could not be checked right now." }, 503, origin);
  return reply(data ?? { valid: false, message: "This trip link is invalid or has expired." }, 200, origin);
});
