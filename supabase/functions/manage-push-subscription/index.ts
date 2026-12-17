import { createClient } from "npm:@supabase/supabase-js@2.120.1";
import { subscriptionOwnedByUser, validSubscription } from "./security.ts";

const ALLOWED_ORIGINS = new Set([
  "https://timovo.pages.dev",
  "https://timovo.netlify.app",
]);
const corsHeaders = {
  "Access-Control-Allow-Headers": "authorization, apikey, content-type, x-client-info",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Vary": "Origin",
};

function json(body: Record<string, unknown>, status = 200, origin = "") {
  const headers = new Headers({
    ...corsHeaders,
    "Content-Type": "application/json",
    "Cache-Control": "no-store",
  });
  if (ALLOWED_ORIGINS.has(origin)) headers.set("Access-Control-Allow-Origin", origin);
  return new Response(JSON.stringify(body), { status, headers });
}

async function endpointHash(endpoint: string): Promise<string> {
  const bytes = new TextEncoder().encode(endpoint);
  const digest = await crypto.subtle.digest("SHA-256", bytes);
  return Array.from(new Uint8Array(digest), (byte) => byte.toString(16).padStart(2, "0")).join("");
}

Deno.serve(async (req: Request) => {
  const origin = req.headers.get("origin") ?? "";
  if (req.method === "OPTIONS") {
    if (!ALLOWED_ORIGINS.has(origin)) return new Response("Forbidden", { status: 403 });
    return new Response("ok", {
      headers: { ...corsHeaders, "Access-Control-Allow-Origin": origin },
    });
  }
  if (req.method !== "POST") return json({ error: "Method not allowed." }, 405, origin);
  if (!ALLOWED_ORIGINS.has(origin)) return json({ error: "Origin not allowed." }, 403);

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!supabaseUrl || !anonKey || !serviceKey) {
    return json({ error: "Push registration is not configured." }, 503, origin);
  }

  const authorization = req.headers.get("Authorization") ?? "";
  const tokenMatch = authorization.match(/^Bearer\s+(.+)$/i);
  if (!tokenMatch?.[1]) return json({ error: "Sign in required." }, 401, origin);

  const userClient = createClient(supabaseUrl, anonKey, {
    global: { headers: { Authorization: `Bearer ${tokenMatch[1]}` } },
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data: userResult, error: userError } = await userClient.auth.getUser(tokenMatch[1]);
  const userId = userResult.user?.id;
  if (userError || !userId) return json({ error: "Your session could not be verified." }, 401, origin);

  const contentType = req.headers.get("content-type") ?? "";
  if (!contentType.toLowerCase().startsWith("application/json")) {
    return json({ error: "JSON content is required." }, 415, origin);
  }
  const declaredLength = Number(req.headers.get("content-length") ?? "0");
  if (Number.isFinite(declaredLength) && declaredLength > 16_384) {
    return json({ error: "Request is too large." }, 413, origin);
  }

  let body: Record<string, unknown>;
  try {
    const rawBody = await req.text();
    if (new TextEncoder().encode(rawBody).byteLength > 16_384) {
      return json({ error: "Request is too large." }, 413, origin);
    }
    const parsed: unknown = JSON.parse(rawBody);
    if (!parsed || typeof parsed !== "object" || Array.isArray(parsed)) {
      return json({ error: "Invalid request." }, 400, origin);
    }
    body = parsed as Record<string, unknown>;
  } catch {
    return json({ error: "Invalid request." }, 400, origin);
  }

  const admin = createClient(supabaseUrl, serviceKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });

  if (body.action === "subscribe") {
    if (!validSubscription(body.subscription)) {
      return json({ error: "Invalid push subscription." }, 400, origin);
    }
    const endpoint = body.subscription.endpoint;
    const hash = await endpointHash(endpoint);
    // Never let an endpoint already owned by another account be reassigned
    // through an upsert. The service-role client bypasses RLS, so ownership
    // must be enforced explicitly here.
    const { data: existing, error: lookupError } = await admin
      .from("push_subscriptions")
      .select("id,user_id")
      .eq("endpoint_hash", hash)
      .maybeSingle();
    if (lookupError) {
      return json({ error: "Push registration is temporarily unavailable." }, 503, origin);
    }
    if (!subscriptionOwnedByUser(existing?.user_id, userId)) {
      return json({ error: "This device subscription is already linked to another account." }, 409, origin);
    }

    const subscriptionValues = {
      user_id: userId,
      endpoint,
      endpoint_hash: hash,
      p256dh: body.subscription.keys.p256dh,
      auth: body.subscription.keys.auth,
      updated_at: new Date().toISOString(),
    };
    const write = existing
      ? await admin.from("push_subscriptions").update(subscriptionValues)
          .eq("id", existing.id).eq("user_id", userId)
      : await admin.from("push_subscriptions").insert(subscriptionValues);
    if (write.error) {
      // A concurrent insert may win the unique endpoint_hash constraint. Fail
      // closed; never retry as an upsert that could transfer ownership.
      return json({ error: "Push registration is temporarily unavailable." }, 503, origin);
    }
    return json({ ok: true }, 200, origin);
  }

  if (body.action === "unsubscribe") {
    if (typeof body.endpoint !== "string" || body.endpoint.length > 2048) {
      return json({ error: "Invalid subscription endpoint." }, 400, origin);
    }
    let endpoint: URL;
    try {
      endpoint = new URL(body.endpoint);
    } catch {
      return json({ error: "Invalid subscription endpoint." }, 400, origin);
    }
    if (endpoint.protocol !== "https:") {
      return json({ error: "Invalid subscription endpoint." }, 400, origin);
    }
    const hash = await endpointHash(body.endpoint);
    const { error } = await admin.from("push_subscriptions")
      .delete()
      .eq("user_id", userId)
      .eq("endpoint_hash", hash);
    if (error) return json({ error: "Push registration could not be removed." }, 503, origin);
    return json({ ok: true }, 200, origin);
  }

  return json({ error: "Unsupported action." }, 400, origin);
});
