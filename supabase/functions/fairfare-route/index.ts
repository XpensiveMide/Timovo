import { createClient } from "npm:@supabase/supabase-js@2";

const API_URL = "https://api.heigit.org/openrouteservice/v2/directions/driving-car/json";
const allowedOrigin = (origin: string) =>
  origin === "https://timovo.pages.dev" ||
  /^https:\/\/[a-z0-9-]+\.timovo\.pages\.dev$/.test(origin);

function response(body: unknown, status = 200, origin = "") {
  const headers = new Headers({
    "Content-Type": "application/json",
    "Cache-Control": "no-store",
    "Vary": "Origin",
    "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
    "Access-Control-Allow-Methods": "POST, OPTIONS",
  });
  if (allowedOrigin(origin)) headers.set("Access-Control-Allow-Origin", origin);
  return new Response(JSON.stringify(body), { status, headers });
}

function validPoint(value: unknown): value is { latitude: number; longitude: number } {
  if (!value || typeof value !== "object") return false;
  const point = value as Record<string, unknown>;
  return typeof point.latitude === "number" && Number.isFinite(point.latitude) &&
    point.latitude >= -90 && point.latitude <= 90 &&
    typeof point.longitude === "number" && Number.isFinite(point.longitude) &&
    point.longitude >= -180 && point.longitude <= 180;
}

Deno.serve(async (req: Request) => {
  const origin = req.headers.get("origin") ?? "";
  if (req.method === "OPTIONS") {
    if (origin && !allowedOrigin(origin)) return new Response("Forbidden origin", { status: 403 });
    return new Response("ok", { status: 204, headers: {
      ...(allowedOrigin(origin) ? { "Access-Control-Allow-Origin": origin } : {}),
      "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
      "Access-Control-Allow-Methods": "POST, OPTIONS",
      "Vary": "Origin",
    }});
  }
  if (req.method !== "POST") return response({ error: "Method not allowed" }, 405, origin);
  if (origin && !allowedOrigin(origin)) return response({ error: "Origin not allowed" }, 403, origin);

  const authHeader = req.headers.get("Authorization") ?? "";
  const tokenMatch = authHeader.match(/^Bearer\s+(.+)$/i);
  if (!tokenMatch) return response({ error: "Sign in required." }, 401, origin);

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  if (!supabaseUrl || !anonKey) return response({ error: "Routing service is not configured." }, 503, origin);

  const client = createClient(supabaseUrl, anonKey, {
    global: { headers: { Authorization: `Bearer ${tokenMatch[1]}` } },
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data: userData, error: userError } = await client.auth.getUser(tokenMatch[1]);
  if (userError || !userData.user?.id) return response({ error: "Your session could not be verified." }, 401, origin);

  const { data: activeSession, error: sessionError } = await client.rpc("timovo_validate_active_session");
  if (sessionError || activeSession !== true) {
    return response({ error: "This TIMOVO login is no longer active. Sign in again on this device." }, 401, origin);
  }

  const rawBody = await req.text();
  if (new TextEncoder().encode(rawBody).byteLength > 2048) {
    return response({ error: "Request too large." }, 413, origin);
  }
  let body: Record<string, unknown>;
  try {
    const parsed: unknown = JSON.parse(rawBody);
    if (!parsed || typeof parsed !== "object" || Array.isArray(parsed)) throw new Error("Invalid body");
    body = parsed as Record<string, unknown>;
  } catch {
    return response({ error: "Invalid request body." }, 400, origin);
  }

  if (!validPoint(body.origin) || !validPoint(body.destination) ||
      body.serviceType !== "car_ride") {
    return response({
      error: "A valid car-ride origin and destination are required. Motorcycle routing is not enabled until a road-legal motorcycle profile is validated.",
    }, 400, origin);
  }

  // Fail closed until three separate launch approvals exist:
  // (1) coordinate/data-transfer privacy assessment and lawful-basis approval,
  // (2) written licensing review for the provider's CC-BY-SA route results,
  // (3) publication of the updated notice and applicable user-facing disclosure.
  // These are independent gates; enabling one must never enable the others.
  const coordinateApproval = Deno.env.get("ORS_USER_COORDINATES_APPROVED") === "true";
  const licenseApproval = Deno.env.get("ORS_LICENSE_APPROVED") === "true";
  const noticeApproval = Deno.env.get("ORS_PRIVACY_NOTICE_PUBLISHED") === "true";
  if (!coordinateApproval || !licenseApproval || !noticeApproval) {
    return response({
      status: "provider_approval_required",
      provider: "HeiGIT OpenRouteService",
      approvals: {
        coordinateAndDataTransferReview: coordinateApproval,
        routeResultsLicenseReview: licenseApproval,
        privacyNoticePublication: noticeApproval,
      },
      message: "Live user-coordinate routing remains disabled until all privacy, licensing and notice approvals are completed.",
    }, 503, origin);
  }

  const apiKey = Deno.env.get("ORS_API_KEY");
  if (!apiKey) return response({ error: "HeiGIT routing key is not configured." }, 503, origin);

  const { data: driver, error: driverError } = await client.from("drivers")
    .select("id,verification_status")
    .eq("id", userData.user.id)
    .maybeSingle();
  if (driverError) return response({ error: "Driver status could not be checked." }, 503, origin);
  if (!driver || driver.verification_status !== "approved") {
    return response({ error: "An approved TIMOVO driver account is required." }, 403, origin);
  }

  const { data: withinLimit, error: quotaError } = await client.rpc("fairfare_consume_route_quota");
  if (quotaError) return response({ error: "Route request limit could not be checked." }, 503, origin);
  if (withinLimit !== true) return response({ error: "Route request limit reached. Please wait before trying again." }, 429, origin);

  let providerResponse: Response;
  try {
    providerResponse = await fetch(API_URL, {
      method: "POST",
      headers: {
        "Authorization": apiKey,
        "Content-Type": "application/json",
        "Accept": "application/json",
      },
      body: JSON.stringify({
        coordinates: [
          [body.origin.longitude, body.origin.latitude],
          [body.destination.longitude, body.destination.latitude],
        ],
        instructions: false,
        units: "m",
      }),
      signal: AbortSignal.timeout(12000),
    });
  } catch {
    return response({ error: "The routing provider is temporarily unavailable. No fare floor was issued." }, 503, origin);
  }

  if (!providerResponse.ok) {
    if (providerResponse.status === 429) return response({ error: "Routing provider is busy. Try again shortly." }, 429, origin);
    if (providerResponse.status === 403) return response({ error: "Routing provider quota or access limit reached. No fare floor was issued." }, 503, origin);
    return response({ error: "A trusted route could not be calculated. No fare floor was issued." }, 503, origin);
  }

  let providerData: Record<string, unknown>;
  try {
    providerData = await providerResponse.json() as Record<string, unknown>;
  } catch {
    return response({ error: "Routing provider returned an invalid response. No fare floor was issued." }, 502, origin);
  }
  const routes = Array.isArray(providerData.routes) ? providerData.routes : [];
  const first = routes[0] as Record<string, unknown> | undefined;
  const summary = first && typeof first === "object" ? first.summary as Record<string, unknown> : null;
  const distanceMeters = Number(summary?.distance);
  const durationSeconds = Number(summary?.duration);
  if (!Number.isFinite(distanceMeters) || distanceMeters <= 0 ||
      !Number.isFinite(durationSeconds) || durationSeconds <= 0) {
    return response({ error: "No valid road route was returned. No fare floor was issued." }, 502, origin);
  }

  const checkedAt = new Date().toISOString();
  return response({
    status: "route_ready",
    route: {
      source: "heigit-openrouteservice",
      updatedAt: checkedAt,
      origin: body.origin,
      destination: body.destination,
      distanceMeters,
      durationSeconds,
      traffic: null,
    },
    attribution: "© openrouteservice by HeiGIT | Data from OpenStreetMap",
    trafficAvailable: false,
    message: "This is a road-route estimate, not live traffic navigation. Confirm route suitability before using it for driver pricing.",
  }, 200, origin);
});
