import { createClient } from "npm:@supabase/supabase-js@2";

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

function cleanText(value: unknown, max: number): string | null {
  if (typeof value !== "string") return null;
  const text = value.trim().replace(/\s+/g, " ");
  return text.length >= 2 && text.length <= max ? text : null;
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
  const contentLength = Number(req.headers.get("content-length") ?? "0");
  if (contentLength > 4096) return response({ error: "Request too large" }, 413, origin);

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  if (!supabaseUrl || !anonKey) return response({ error: "FairFare service is not configured." }, 503, origin);

  const authHeader = req.headers.get("Authorization") ?? "";
  const tokenMatch = authHeader.match(/^Bearer\s+(.+)$/i);
  if (!tokenMatch) return response({ error: "Sign in required." }, 401, origin);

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

  let body: Record<string, unknown>;
  try {
    const rawBody = await req.text();
    if (new TextEncoder().encode(rawBody).byteLength > 4096) {
      return response({ error: "Request too large" }, 413, origin);
    }
    const parsed: unknown = JSON.parse(rawBody);
    if (!parsed || typeof parsed !== "object" || Array.isArray(parsed)) throw new Error("Invalid body");
    body = parsed as Record<string, unknown>;
  } catch (error) {
    if (error instanceof Error && error.message === "Request too large") {
      return response({ error: "Request too large" }, 413, origin);
    }
    return response({ error: "Invalid request body." }, 400, origin);
  }

  const vehicleId = typeof body.vehicleId === "string" ? body.vehicleId : "";
  const serviceType = body.serviceType;
  const state = cleanText(body.state, 80);
  const city = cleanText(body.city, 100);
  const fuelType = body.fuelType;
  if (!/^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(vehicleId) ||
      !["car_ride", "motorcycle_delivery"].includes(String(serviceType)) ||
      !state || !city || !["petrol", "diesel"].includes(String(fuelType))) {
    return response({ error: "A valid vehicle, service, market and fuel type are required." }, 400, origin);
  }
  if (serviceType === "motorcycle_delivery" && fuelType !== "petrol") {
    return response({ error: "Motorcycle delivery currently requires petrol fuel data." }, 400, origin);
  }

  const userId = userData.user.id;
  const { data: driver, error: driverError } = await client.from("drivers")
    .select("id,verification_status")
    .eq("id", userId)
    .maybeSingle();
  if (driverError) return response({ error: "Driver status could not be checked." }, 503, origin);
  if (!driver || driver.verification_status !== "approved") {
    return response({ error: "An approved TIMOVO driver account is required." }, 403, origin);
  }

  const { data: vehicle, error: vehicleError } = await client.from("vehicles")
    .select("id,vehicle_type,verification_status")
    .eq("id", vehicleId)
    .eq("driver_id", userId)
    .maybeSingle();
  if (vehicleError) return response({ error: "Vehicle ownership could not be checked." }, 503, origin);
  if (!vehicle || vehicle.verification_status !== "approved" ||
      (serviceType === "motorcycle_delivery" ? vehicle.vehicle_type !== "motorcycle" : vehicle.vehicle_type !== "car")) {
    return response({ error: "Choose your own approved vehicle matching this TIMOVO service." }, 403, origin);
  }

  const [{ data: licenseOk, error: licenseError }, { data: documentsOk, error: documentsError }] = await Promise.all([
    client.rpc("driver_has_current_license", { p_driver_id: userId }),
    client.rpc("vehicle_has_current_documents", { p_vehicle_id: vehicleId }),
  ]);
  if (licenseError || documentsError) return response({ error: "Current driver and vehicle documents could not be checked." }, 503, origin);
  if (licenseOk !== true || documentsOk !== true) {
    return response({ error: "Current approved driver licence and vehicle documents are required." }, 403, origin);
  }

  const { data: profile, error: profileError } = await client.from("vehicle_cost_profiles")
    .select("litres_per_100km,maintenance_per_km,depreciation_per_km,driver_time_value_per_hour,trip_overhead,vehicle_access_cost_per_trip,target_driver_earnings,fuel_type,currency,updated_at")
    .eq("vehicle_id", vehicleId)
    .eq("driver_id", userId)
    .maybeSingle();
  if (profileError) return response({ error: "Vehicle cost profile could not be loaded." }, 503, origin);

  const now = new Date();
  const freshnessCutoff = new Date(now.getTime() - 72 * 60 * 60 * 1000).toISOString();
  const { data: fuel, error: fuelError } = await client.from("fairfare_fuel_prices")
    .select("state,city,fuel_type,price_per_litre,currency,source_name,source_url,observed_at,verified_at")
    .eq("state", state)
    .eq("city", city)
    .eq("fuel_type", profile?.fuel_type || fuelType)
    .eq("currency", "NGN")
    .gte("observed_at", freshnessCutoff)
    .lte("observed_at", now.toISOString())
    .gte("verified_at", freshnessCutoff)
    .lte("verified_at", now.toISOString())
    .order("observed_at", { ascending: false })
    .limit(1)
    .maybeSingle();
  if (fuelError) return response({ error: "Verified market fuel data could not be loaded." }, 503, origin);

  const costProfileComplete = !!profile &&
    profile.currency === "NGN" &&
    ["petrol", "diesel"].includes(String(profile.fuel_type)) &&
    String(profile.fuel_type) === String(fuelType) &&
    Number.isFinite(Number(profile.litres_per_100km)) &&
    Number(profile.litres_per_100km) > 0 &&
    Number(profile.litres_per_100km) <= 100 &&
    ["maintenance_per_km", "depreciation_per_km", "driver_time_value_per_hour", "trip_overhead", "vehicle_access_cost_per_trip", "target_driver_earnings"]
      .every((key) => Number.isFinite(Number(profile[key as keyof typeof profile])) &&
        Number(profile[key as keyof typeof profile]) >= 0) &&
    Number(profile.driver_time_value_per_hour) > 0 &&
    Number(profile.target_driver_earnings) > 0;
  const fuelReady = !!fuel &&
    Number.isFinite(Number(fuel.price_per_litre)) &&
    Number(fuel.price_per_litre) > 0 &&
    fuel.currency === "NGN" &&
    typeof fuel.source_name === "string" &&
    fuel.source_name.trim().length >= 2;
  return response({
    status: "inputs_checked",
    serviceType,
    market: { state, city, fuelType },
    vehicle: { id: vehicle.id, type: vehicle.vehicle_type },
    costProfile: profile ?? null,
    readiness: {
      driverApproved: true,
      vehicleApproved: true,
      driverLicenseCurrent: true,
      vehicleDocumentsCurrent: true,
      costProfileComplete,
      vehicleFuelTypeMatchesRequest: !!profile && profile.fuel_type === fuelType,
      verifiedFuelPriceAvailable: fuelReady,
      trustedRouteProviderConfigured: false,
      fareFloorReady: false,
    },
    verifiedFuel: fuel ?? null,
    quote: null,
    message: "Driver and market inputs were checked. No fare quote or driver-protection floor is issued until a trusted server-side routing provider is configured.",
    checkedAt: now.toISOString(),
  }, 200, origin);
});
