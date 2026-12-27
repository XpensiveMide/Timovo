import { createClient } from "npm:@supabase/supabase-js@2";

const API_URL = "https://api.heigit.org/openrouteservice/v2/directions/driving-car/json";
const ATTRIBUTION = "© openrouteservice by HeiGIT | Data from OpenStreetMap";
const ALLOWED_ORIGIN = (origin: string) => origin === "https://timovo.pages.dev" ||
  /^https:\/\/[a-z0-9-]+\.timovo\.pages\.dev$/.test(origin);

function reply(body: unknown, status = 200, origin = "") {
  const headers = new Headers({ "Content-Type": "application/json", "Cache-Control": "no-store", Vary: "Origin" });
  if (ALLOWED_ORIGIN(origin)) headers.set("Access-Control-Allow-Origin", origin);
  headers.set("Access-Control-Allow-Headers", "authorization, x-client-info, apikey, content-type");
  headers.set("Access-Control-Allow-Methods", "POST, OPTIONS");
  return new Response(JSON.stringify(body), { status, headers });
}
const validUuid = (v: unknown): v is string => typeof v === "string" &&
  /^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(v);
const round = (v: number) => Math.round((v + Number.EPSILON) * 100) / 100;
const roundUp = (v: number) => Math.ceil((v - 1e-9) * 100) / 100;
function minGross(requiredNet: number, rate: number) {
  let gross = roundUp(requiredNet / (1 - rate));
  for (let i = 0; i < 1000; i++) {
    if (round(gross - round(gross * rate)) + 1e-9 >= requiredNet) return round(gross);
    gross = round(gross + 0.01);
  }
  throw new Error("Fare floor calculation failed");
}

Deno.serve(async (req: Request) => {
  const origin = req.headers.get("origin") ?? "";
  if (req.method === "OPTIONS") {
    if (origin && !ALLOWED_ORIGIN(origin)) return new Response("Forbidden", { status: 403 });
    return new Response(null, { status: 204, headers: {
      ...(ALLOWED_ORIGIN(origin) ? { "Access-Control-Allow-Origin": origin } : {}),
      "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
      "Access-Control-Allow-Methods": "POST, OPTIONS", Vary: "Origin",
    }});
  }
  if (req.method !== "POST") return reply({ error: "Method not allowed" }, 405, origin);
  if (origin && !ALLOWED_ORIGIN(origin)) return reply({ error: "Origin not allowed" }, 403, origin);

  const raw = await req.text();
  if (new TextEncoder().encode(raw).byteLength > 2048) return reply({ error: "Request too large" }, 413, origin);
  let body: Record<string, unknown>;
  try {
    const parsed: unknown = JSON.parse(raw);
    if (!parsed || typeof parsed !== "object" || Array.isArray(parsed)) throw new Error();
    body = parsed as Record<string, unknown>;
  } catch { return reply({ error: "Invalid request body" }, 400, origin); }
  if (!validUuid(body.bookingId) || !validUuid(body.vehicleId)) {
    return reply({ error: "A valid booking and vehicle are required" }, 400, origin);
  }

  const auth = req.headers.get("Authorization") ?? "";
  const match = auth.match(/^Bearer\s+(.+)$/i);
  if (!match) return reply({ error: "Sign in required" }, 401, origin);
  const url = Deno.env.get("SUPABASE_URL");
  const anon = Deno.env.get("SUPABASE_ANON_KEY");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!url || !anon || !serviceKey) return reply({ error: "FairFare quote service is not configured" }, 503, origin);

  const userClient = createClient(url, anon, { global: { headers: { Authorization: `Bearer ${match[1]}` } },
    auth: { persistSession: false, autoRefreshToken: false } });
  const { data: authData, error: authError } = await userClient.auth.getUser(match[1]);
  const userId = authData.user?.id;
  if (authError || !userId) return reply({ error: "Session could not be verified" }, 401, origin);
  const { data: sessionOk, error: sessionError } = await userClient.rpc("timovo_validate_active_session");
  if (sessionError || sessionOk !== true) return reply({ error: "Sign in again on this device" }, 401, origin);

  const coordinateApproval = Deno.env.get("ORS_USER_COORDINATES_APPROVED") === "true";
  const licenseApproval = Deno.env.get("ORS_LICENSE_APPROVED") === "true";
  const noticeApproval = Deno.env.get("ORS_PRIVACY_NOTICE_PUBLISHED") === "true";
  if (!coordinateApproval || !licenseApproval || !noticeApproval) {
    return reply({ status: "provider_approval_required", approvals: {
      coordinateAndDataTransferReview: coordinateApproval,
      routeResultsLicenseReview: licenseApproval,
      privacyNoticePublication: noticeApproval,
    }, error: "Live route pricing is disabled until all provider approvals are complete." }, 503, origin);
  }
  const orsKey = Deno.env.get("ORS_API_KEY");
  if (!orsKey) return reply({ error: "Routing provider key is not configured" }, 503, origin);
  const commissionRaw = Deno.env.get("FAIRFARE_COMMISSION_RATE");
  const commissionRate = commissionRaw === undefined ? NaN : Number(commissionRaw);
  if (!Number.isFinite(commissionRate) || commissionRate < 0 || commissionRate > 0.25) {
    return reply({ error: "A reviewed FairFare commission rate must be configured before issuing quotes" }, 503, origin);
  }

  const admin = createClient(url, serviceKey, { auth: { persistSession: false, autoRefreshToken: false } });
  const { data: quota, error: quotaError } = await userClient.rpc("fairfare_consume_route_quota");
  if (quotaError || quota !== true) return reply({ error: "Route request limit reached or unavailable" }, 429, origin);

  const { data: driver, error: driverError } = await admin.from("drivers")
    .select("id,verification_status,is_available,operating_state,operating_city")
    .eq("id", userId).maybeSingle();
  if (driverError || !driver || driver.verification_status !== "approved" || driver.is_available !== true) {
    return reply({ error: "An approved, available driver account is required" }, 403, origin);
  }
  const { data: booking, error: bookingError } = await admin.from("bookings")
    .select("id,status,driver_id,service_type,vehicle_type,state,city,pickup_latitude,pickup_longitude,destination_latitude,destination_longitude,scheduled_at")
    .eq("id", body.bookingId).maybeSingle();
  if (bookingError || !booking || booking.status !== "pending" || booking.driver_id !== null) {
    return reply({ error: "This booking is no longer accepting offers" }, 409, origin);
  }
  // This initial issuer deliberately supports car rides only. Motorcycle delivery
  // requires a distinct validated motorcycle routing profile and parcel inputs.
  const normalizedVehicleType = String(booking.vehicle_type ?? "").trim().toLowerCase();
  if (booking.service_type !== "ride" || !["car", "economy car", "comfort car", "executive car"].includes(normalizedVehicleType)) {
    return reply({ error: "This booking needs a separately validated service route profile; no fare quote was issued." }, 422, origin);
  }
  if (driver.operating_state?.toLowerCase() !== booking.state?.toLowerCase() ||
      driver.operating_city?.toLowerCase() !== booking.city?.toLowerCase()) {
    return reply({ error: "Driver operating area does not match this booking" }, 403, origin);
  }
  const rawCoords = [booking.pickup_latitude, booking.pickup_longitude, booking.destination_latitude, booking.destination_longitude];
  if (rawCoords.some(v => v === null || v === undefined || (typeof v === "string" && v.trim() === ""))) {
    return reply({ error: "Booking pickup or destination coordinates are missing or invalid" }, 422, origin);
  }
  const coords = rawCoords.map(Number);
  if (coords.some((v) => !Number.isFinite(v)) || coords[0] < -90 || coords[0] > 90 ||
      coords[2] < -90 || coords[2] > 90 || coords[1] < -180 || coords[1] > 180 ||
      coords[3] < -180 || coords[3] > 180) {
    return reply({ error: "Booking pickup or destination coordinates are missing or invalid" }, 422, origin);
  }

  const { data: vehicle, error: vehicleError } = await admin.from("vehicles")
    .select("id,driver_id,vehicle_type,verification_status")
    .eq("id", body.vehicleId).eq("driver_id", userId).maybeSingle();
  if (vehicleError || !vehicle || vehicle.verification_status !== "approved" || vehicle.vehicle_type !== "car") {
    return reply({ error: "Choose your own approved car" }, 403, origin);
  }
  const { data: documentsOk, error: documentsError } = await admin.rpc("vehicle_has_current_documents", { p_vehicle_id: vehicle.id });
  if (documentsError || documentsOk !== true) {
    return reply({ error: "Current vehicle documents are required" }, 403, origin);
  }
  const { data: licenceOk, error: licenceError } = await admin.rpc("driver_has_current_license", { p_driver_id: userId });
  if (licenceError || licenceOk !== true) return reply({ error: "A current approved driver licence is required" }, 403, origin);
  const { data: serviceCity, error: cityError } = await admin.from("service_cities")
    .select("city").eq("country", "Nigeria").eq("is_active", true)
    .ilike("state", booking.state).ilike("city", booking.city).maybeSingle();
  if (cityError || !serviceCity) return reply({ error: "This city is not currently enabled for service" }, 403, origin);
  const { data: presence, error: presenceError } = await admin.from("driver_presence")
    .select("updated_at,latitude,longitude").eq("driver_id", userId).maybeSingle();
  if (presenceError || !presence || !presence.updated_at ||
      Date.now() - Date.parse(presence.updated_at) > 90000 ||
      !Number.isFinite(Number(presence.latitude)) || !Number.isFinite(Number(presence.longitude))) {
    return reply({ error: "Your live driver location is stale. Refresh your location before quoting." }, 403, origin);
  }

  const { data: profile, error: profileError } = await admin.from("vehicle_cost_profiles")
    .select("litres_per_100km,maintenance_per_km,depreciation_per_km,driver_time_value_per_hour,trip_overhead,vehicle_access_cost_per_trip,vehicle_access_type,target_driver_earnings,trip_time_buffer_minutes,fuel_buffer_percent,fuel_type,currency,updated_at")
    .eq("driver_id", userId).eq("vehicle_id", vehicle.id).maybeSingle();
  const validVehicleAccessType = !!profile && ["owned","rented","financed","leased"].includes(profile.vehicle_access_type);
  if (profileError || !profile || profile.currency !== "NGN" || !validVehicleAccessType ||
      (profile.vehicle_access_type !== "owned" && Number(profile.vehicle_access_cost_per_trip) <= 0) ||
      !["petrol","diesel"].includes(profile.fuel_type) ||
      !Number.isFinite(Number(profile.litres_per_100km)) || Number(profile.litres_per_100km) <= 0 ||
      Number(profile.litres_per_100km) > 100 ||
      !["maintenance_per_km","depreciation_per_km","driver_time_value_per_hour","trip_overhead","vehicle_access_cost_per_trip","target_driver_earnings"]
        .every((k) => Number.isFinite(Number(profile[k as keyof typeof profile])) && Number(profile[k as keyof typeof profile]) >= 0) ||
      Number(profile.driver_time_value_per_hour) <= 0 || Number(profile.target_driver_earnings) <= 0 ||
      profile.trip_time_buffer_minutes === null || profile.trip_time_buffer_minutes === undefined ||
      !Number.isFinite(Number(profile.trip_time_buffer_minutes)) || Number(profile.trip_time_buffer_minutes) < 0 || Number(profile.trip_time_buffer_minutes) > 180 ||
      profile.fuel_buffer_percent === null || profile.fuel_buffer_percent === undefined ||
      !Number.isFinite(Number(profile.fuel_buffer_percent)) || Number(profile.fuel_buffer_percent) < 0 || Number(profile.fuel_buffer_percent) > 100) {
    return reply({ error: "Complete your vehicle operating-cost profile before requesting a protected fare" }, 422, origin);
  }
  const freshness = new Date(Date.now() - 72 * 60 * 60 * 1000).toISOString();
  const { data: fuel, error: fuelError } = await admin.from("fairfare_fuel_prices")
    .select("id,price_per_litre,currency,source_name,source_url,observed_at,verified_at")
    .eq("country","Nigeria").eq("state",booking.state).eq("city",booking.city)
    .eq("fuel_type",profile.fuel_type).eq("currency","NGN")
    .gte("observed_at",freshness).lte("observed_at",new Date().toISOString())
    .gte("verified_at",freshness).lte("verified_at",new Date().toISOString())
    .order("observed_at",{ascending:false}).limit(1).maybeSingle();
  if (fuelError || !fuel || !Number.isFinite(Number(fuel.price_per_litre)) || Number(fuel.price_per_litre) <= 0 ||
      typeof fuel.source_name !== "string" || fuel.source_name.trim().length < 2 ||
      typeof fuel.source_url !== "string" || !/^https:\/\//i.test(fuel.source_url)) {
    return reply({ error: "A fresh, verified local fuel price is not available. No protected fare was issued." }, 503, origin);
  }

  let routeResponse: Response;
  try {
    routeResponse = await fetch(API_URL, {
      method: "POST", headers: { Authorization: orsKey, "Content-Type": "application/json", Accept: "application/json" },
      body: JSON.stringify({ coordinates: [[coords[1],coords[0]],[coords[3],coords[2]]], instructions: false, units: "m" }),
      signal: AbortSignal.timeout(12000),
    });
  } catch { return reply({ error: "Trusted route service unavailable. No protected fare was issued." }, 503, origin); }
  if (!routeResponse.ok) return reply({ error: "Trusted route service could not calculate this trip. No protected fare was issued." }, 503, origin);
  const routeJson = await routeResponse.json();
  const summary = routeJson?.routes?.[0]?.summary;
  const distanceKm = Number(summary?.distance) / 1000;
  const durationMinutes = Number(summary?.duration) / 60;
  if (!Number.isFinite(distanceKm) || distanceKm <= 0 || !Number.isFinite(durationMinutes) || durationMinutes <= 0) {
    return reply({ error: "Route response was invalid. No protected fare was issued." }, 502, origin);
  }

  const driverTimeBufferMinutes = Number(profile.trip_time_buffer_minutes);
  const driverFuelBufferPercent = Number(profile.fuel_buffer_percent);
  const bufferedFuelConsumption = Number(profile.litres_per_100km) * (1 + driverFuelBufferPercent / 100);
  const estimatedDurationWithBuffer = durationMinutes + driverTimeBufferMinutes;
  const fuelCost = distanceKm * bufferedFuelConsumption / 100 * Number(fuel.price_per_litre);
  const wearCost = distanceKm * (Number(profile.maintenance_per_km) + Number(profile.depreciation_per_km));
  const timeCost = estimatedDurationWithBuffer / 60 * Number(profile.driver_time_value_per_hour);
  const operatingCost = round(fuelCost + wearCost + timeCost + Number(profile.trip_overhead) + Number(profile.vehicle_access_cost_per_trip));
  const requiredNet = roundUp(operatingCost + Number(profile.target_driver_earnings));
  const minimumFare = minGross(requiredNet, commissionRate);
  const platformFee = round(minimumFare * commissionRate);
  const driverNet = round(minimumFare - platformFee);
  if (driverNet + 0.001 < requiredNet) return reply({ error: "Fare-floor calculation did not meet the driver protection threshold" }, 500, origin);

  const now = new Date();
  const expiresAt = new Date(now.getTime() + 5 * 60 * 1000).toISOString();
  const costSnapshot = { ...profile };
  const calculation = { currency:"NGN", serviceType:"car_ride", distanceKm, durationMinutes,
    fuelCost:round(fuelCost), maintenanceAndDepreciation:round(wearCost), driverTime:round(timeCost),
    tripOverhead:Number(profile.trip_overhead), vehicleAccessCost:Number(profile.vehicle_access_cost_per_trip),
    estimatedOperatingCost:operatingCost, requiredDriverNet:requiredNet, commissionRate,
    minimumPassengerFare:minimumFare, platformFeeAtMinimum:platformFee, driverNetAtMinimum:driverNet,
    trafficDataAvailable:false, roadConditionAdjustment:1, routeSource:"heigit-openrouteservice" };
  const { data: quoteId, error: insertError } = await admin.rpc("fairfare_store_quote", { p_quote: {
    booking_id:booking.id,driver_id:userId,vehicle_id:vehicle.id,service_type:"car_ride",currency:"NGN",
    minimum_passenger_fare:minimumFare,estimated_operating_cost:operatingCost,required_driver_net:requiredNet,
    platform_fee_at_minimum:platformFee,driver_net_at_minimum:driverNet,commission_rate:commissionRate,
    route_distance_km:distanceKm,route_duration_minutes:durationMinutes,route_provider:"heigit-openrouteservice",
    route_attribution:ATTRIBUTION,fuel_price_id:fuel.id,fuel_price_per_litre:Number(fuel.price_per_litre),
    cost_profile_snapshot:costSnapshot,calculation_snapshot:calculation,expires_at:expiresAt,
  }});
  if (insertError || !quoteId) return reply({ error: "Secure quote could not be saved. No fare was issued." }, 503, origin);
  return reply({ status:"quote_ready", quoteId, currency:"NGN", serviceType:"car_ride",
    route:{ distanceKm:Number(distanceKm.toFixed(2)),durationMinutes:Number(durationMinutes.toFixed(1)),provider:"HeiGIT OpenRouteService",attribution:ATTRIBUTION,trafficAvailable:false },
    estimatedOperatingCost:operatingCost,requiredDriverNet:requiredNet,minimumPassengerFare:minimumFare,
    platformFeeAtMinimum:platformFee,driverNetAtMinimum:driverNet,commissionRate,expiresAt,
    driverTimeBufferMinutes,driverFuelBufferPercent,estimatedDurationWithBufferMinutes:Number(estimatedDurationWithBuffer.toFixed(1)),
    message:"Estimate only: live traffic is unavailable. This estimate includes the driver-declared traffic, pickup-wait and extra-fuel buffers; actual conditions may still vary." },200,origin);
});
