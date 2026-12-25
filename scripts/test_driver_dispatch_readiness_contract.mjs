import fs from "node:fs";
import assert from "node:assert/strict";

const root = new URL("../", import.meta.url);
const html = fs.readFileSync(new URL("index.html", root), "utf8");
const dir = new URL("supabase/migrations/", root);
const read = name => fs.readFileSync(new URL(name, dir), "utf8");

const discovery = read("20261214002500_restrict_pending_booking_visibility_to_fully_eligible_drivers.sql");
const tripRecheck = read("20261214005000_recheck_driver_and_vehicle_eligibility_before_trip_start.sql");
const currentLicense = read("20261214023000_require_latest_driver_identity_and_license.sql");
const currentVehicleDocs = read("20261214030000_require_latest_vehicle_documents_for_dispatch.sql");
const freshPresence = read("20261214133000_require_fresh_driver_presence_for_dispatch.sql");
const expiredDocs = read("20261215200000_disable_online_drivers_with_expired_documents.sql");
const offerSummary = read("20261216000100_distinguish_verified_drivers_from_dispatch_ready_offers.sql");
const pilotReadiness = read("20261223045056_tighten_launch_readiness_driver_fare_profile_gate.sql");
const cityCompliance = read("20261223050128_enforce_city_service_compliance_at_dispatch.sql");
const motorcycleQuota = read("20261223055500_require_approved_driver_for_motorcycle_route_quota.sql");

// Driver discovery is limited to approved, online, licensed drivers with a
// valid vehicle, active service area, matching operating city and arrangement.
assert.match(discovery, /d\.verification_status = 'approved'/);
assert.match(discovery, /d\.is_available = true/);
assert.match(discovery, /public\.driver_has_current_license\(d\.id\)/);
assert.match(discovery, /d\.vehicle_arrangement IN \('own_vehicle','partner_vehicle','rented_leased'\)/);
assert.match(discovery, /v\.verification_status = 'approved'/);
assert.match(discovery, /public\.vehicle_has_current_documents\(v\.id\)/);
assert.match(discovery, /s\.is_active = true/);

// Latest driver identity and licence submissions govern approval; licence
// validity is evaluated using Nigeria's local calendar date.
assert.match(currentLicense, /ORDER BY d\.submitted_at DESC, d\.id DESC/);
assert.match(currentLicense, /d\.document_type = 'drivers_license'/);
assert.match(currentLicense, /d\.review_status = 'approved'/);
assert.match(currentLicense, /valid_until >= \(\(now\(\) AT TIME ZONE 'Africa\/Lagos'\)::date\)/);
assert.match(currentLicense, /latest\.document_type = 'identity'/);
assert.match(currentLicense, /PERFORM public\.assert_admin_mfa\(\)/);

// Latest vehicle registration, insurance and roadworthiness records control
// dispatch. Insurance and roadworthiness require explicit unexpired dates.
assert.match(currentVehicleDocs, /DISTINCT ON \(d\.document_type\)/);
assert.match(currentVehicleDocs, /document_type = 'vehicle_registration'/);
assert.match(currentVehicleDocs, /document_type = 'insurance'/);
assert.match(currentVehicleDocs, /document_type = 'roadworthiness'/);
assert.match(currentVehicleDocs, /l\.valid_until IS NOT NULL/);
assert.match(currentVehicleDocs, /Only the latest document can be reviewed/);
assert.match(currentVehicleDocs, /PERFORM public\.assert_admin_mfa\(\)/);

// Passenger acceptance rechecks recent GPS presence (90 seconds), no active
// trip, matching city/state, current licence, approved matching vehicle and
// current vehicle documents at the actual assignment boundary.
assert.match(freshPresence, /updated_at >= pg_catalog\.now\(\) - interval '90 seconds'/);
assert.match(freshPresence, /latitude BETWEEN -90 AND 90/);
assert.match(freshPresence, /longitude BETWEEN -180 AND 180/);
assert.match(freshPresence, /status in \('accepted','arrived','in_progress'\)/);
assert.match(freshPresence, /v\.vehicle_type = case lower\(btrim\(v_booking\.vehicle_type\)\)/);
assert.match(freshPresence, /public\.driver_has_current_license\(v_driver_id\)/);
assert.match(freshPresence, /public\.vehicle_has_current_documents\(v\.id\)/);

// Trip start independently revalidates the assigned driver's approval and
// licence and the exact assigned vehicle's approval and current documents.
assert.match(tripRecheck, /v_booking\.driver_id IS DISTINCT FROM v_driver_id/);
assert.match(tripRecheck, /v_driver\.verification_status <> 'approved'/);
assert.match(tripRecheck, /public\.driver_has_current_license\(v_driver_id\)/);
assert.match(tripRecheck, /v\.id = v_booking\.vehicle_id/);
assert.match(tripRecheck, /public\.vehicle_has_current_documents\(v\.id\)/);

// A scheduled server task forces ineligible drivers offline without
// interfering with an already assigned active trip.
assert.match(expiredDocs, /d\.is_available is true/);
assert.match(expiredDocs, /not exists \([\s\S]*status in \('accepted','arrived','in_progress'\)/);
assert.match(expiredDocs, /cron\.schedule\([\s\S]*'\*\/5 \* \* \* \*'/);

// Product surfaces separate "verified" from truly dispatch-ready. The latter
// requires fresh presence, no active trip and an active matching city.
assert.match(offerSummary, /'verified_driver'/);
assert.match(offerSummary, /'dispatch_ready'/);
assert.match(offerSummary, /interval '90 seconds'/);
assert.match(offerSummary, /'rating_average'/);

// Pilot readiness requires the driver's own active confirmed NGN recipient,
// complete FairFare profile, current local fuel record and approved matching
// vehicle. Parcel mode additionally requires all parcel cost components.
assert.match(pilotReadiness, /join public\.driver_payout_recipients r/);
assert.match(pilotReadiness, /r\.status='active'/);
assert.match(pilotReadiness, /r\.confirmed_by_driver_at is not null/);
assert.match(pilotReadiness, /f\.observed_at>=now\(\)-interval '72 hours'/);
assert.match(pilotReadiness, /f\.verified_at>=now\(\)-interval '72 hours'/);
assert.match(pilotReadiness, /p\.target_driver_earnings is not null/);
assert.match(pilotReadiness, /p\.vehicle_access_type in \('owned','rented','financed','leased'\)/);
assert.match(pilotReadiness, /p\.parcel_handling_minutes between 1 and 120/);
assert.match(pilotReadiness, /p\.parcel_cost_per_kg is not null/);
assert.match(pilotReadiness, /p\.parcel_cost_per_litre_volume is not null/);
assert.match(pilotReadiness, /p\.fragile_parcel_surcharge is not null/);

// Dispatch and assignment both fail closed until the city/service-specific
// compliance snapshot reports ready. Car and motorcycle parcel modes are
// distinguished; neither a directory flag nor a UI can override this gate.
assert.match(cityCompliance, /private\.timovo_service_area_compliance_snapshot\(c\.id,p_service_mode\)/);
assert.match(cityCompliance, /before insert on public\.driver_offers/);
assert.match(cityCompliance, /before update of driver_id,vehicle_id,status on public\.bookings/);
assert.match(cityCompliance, /'car_ride'/);
assert.match(cityCompliance, /'motorcycle_parcel'/);
assert.match(cityCompliance, /all local legal, permit, insurance, safety and support evidence is verified/);

// Motorcycle FairFare route quota requires a real authenticated active
// session and an approved, available driver.
assert.match(motorcycleQuota, /private\.timovo_session_is_active\(\)/);
assert.match(motorcycleQuota, /d\.verification_status='approved' and d\.is_available=true/);
assert.match(html, /driver_has_current_license/);
assert.match(html, /vehicle_has_current_documents/);

console.log("TIMOVO driver identity, vehicle, presence, dispatch and pilot-readiness contract passed.");
