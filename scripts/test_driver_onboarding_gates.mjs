import fs from "node:fs";
import assert from "node:assert/strict";

const read = (path) => fs.readFileSync(new URL("../" + path, import.meta.url), "utf8");
const arrangement = read("supabase/migrations/20261220103000_reject_blank_driver_vehicle_arrangement.sql");
const tripStart = read("supabase/migrations/20261214005000_recheck_driver_and_vehicle_eligibility_before_trip_start.sql");
const serviceArea = read("supabase/migrations/20261225200000_require_independent_service_area_compliance_verification.sql");
const availability = read("supabase/migrations/20261225260000_require_verified_service_area_before_driver_online.sql");
const readinessRpc = read("supabase/migrations/20261225270000_driver_service_area_readiness_rpc.sql");
const expiry = read("supabase/migrations/20261215200000_disable_online_drivers_with_expired_documents.sql");
const vehicleAccess = read("supabase/migrations/20261213231500_driver_vehicle_access_details.sql");
const runbook = read("docs/driver-onboarding-controlled-pilot-runbook.md");

for (const term of [
  "auth.uid()", "v_arrangement IS NULL",
  "'own_vehicle','partner_vehicle','rented_leased','no_vehicle'",
  "p_partner_vehicle_permission IS DISTINCT FROM true",
  "v_rental_provider IS NULL", "is_available=false",
  "REVOKE ALL ON FUNCTION public.driver_save_vehicle_access_details",
  "TO authenticated"
]) assert.ok(arrangement.includes(term), "vehicle arrangement safeguard missing: " + term);

for (const term of [
  "v_booking.driver_id IS DISTINCT FROM v_driver_id",
  "v_driver.verification_status <> 'approved'",
  "public.driver_has_current_license(v_driver_id)",
  "v_booking.vehicle_id IS NULL",
  "v.id = v_booking.vehicle_id",
  "v.driver_id = v_driver_id",
  "v.verification_status = 'approved'",
  "public.vehicle_has_current_documents(v.id)"
]) assert.ok(tripStart.includes(term), "trip-start eligibility recheck missing: " + term);

for (const term of [
  "auth.jwt()->>'aal','aal1')<>'aal2'",
  "review_updated_by<>verified_by",
  "A different administrator must independently verify",
  "'legal_authority','local_permits','insurance_liability','driver_verification'",
  "'vehicle_roadworthiness','safety_plan','emergency_response','customer_support'",
  "verified_at>=updated_at",
  "timovo_clear_service_area_verification_on_change"
]) assert.ok(serviceArea.includes(term), "independent city compliance safeguard missing: " + term);

for (const term of [
  "driver_has_current_license",
  "vehicle_has_current_documents",
  "is_available = false",
  "b.status in ('accepted','arrived','in_progress')",
  "pg_catalog.lower(pg_catalog.btrim(sc.state)) =",
  "pg_catalog.lower(pg_catalog.btrim(d.operating_state))",
  "pg_catalog.lower(pg_catalog.btrim(sc.city)) =",
  "pg_catalog.lower(pg_catalog.btrim(d.operating_city))",
  "sc.is_active = true",
  "where v.driver_id = d.id",
  "v.verification_status = 'approved'",
  "*/5 * * * *"
]) assert.ok(expiry.includes(term), "expired-document offline safeguard missing: " + term);

for (const term of [
  "private.timovo_guard_driver_online_service_area()",
  "before update of is_available on public.drivers",
  "private.timovo_service_area_compliance_snapshot(sc.id,'car_ride')",
  "private.timovo_service_area_compliance_snapshot(sc.id,'motorcycle_parcel')",
  "vehicle_has_current_documents(v.id)",
  "timovo-disable-drivers-without-verified-service-area",
  "private.disable_online_drivers_without_verified_service_area()",
  "b.status in ('accepted','arrived','in_progress')",
  "delete from public.driver_presence",
  "'driver_service_area_not_approved'"
]) assert.ok(availability.includes(term), "independent service-area online/offline gate missing: " + term);

for (const term of [
  "public.driver_service_area_readiness()",
  "auth.uid() is null or not private.timovo_session_is_active()",
  "where id = auth.uid()",
  "private.timovo_service_area_compliance_snapshot(v_city_id,'car_ride')",
  "private.timovo_service_area_compliance_snapshot(v_city_id,'motorcycle_parcel')",
  "'car_ride'",
  "'motorcycle_parcel'",
  "vehicle_has_current_documents(v.id)",
  "revoke all on function public.driver_service_area_readiness() from public,anon",
  "grant execute on function public.driver_service_area_readiness() to authenticated"
]) assert.ok(readinessRpc.includes(term), "driver-scoped service readiness RPC safeguard missing: " + term);

for (const term of [
  "v_user_id uuid := auth.uid()",
  "v_arrangement NOT IN ('own_vehicle','partner_vehicle','rented_leased','no_vehicle')",
  "p_partner_vehicle_permission IS DISTINCT FROM true",
  "v_rental_provider IS NULL",
  "is_available = false",
  "WHERE id = v_user_id",
  "REVOKE ALL ON FUNCTION public.driver_save_vehicle_access_details",
  "TO authenticated"
]) assert.ok(vehicleAccess.includes(term), "driver-owned vehicle access safeguard missing: " + term);

for (const term of [
  "No vehicle", "Partner", "Rented/leased",
  "Motorcycle parcels", "controlled pilot", "NO-GO",
  "Immediately pause new offers", "serious safety incident",
  "No real driver document review", "public bookings",
  "CAC incorporation certificate", "registered business objects",
  "insurance and liability cover explicitly covering",
  "Ekiti — Ado-Ekiti", "Ondo — Akure", "Lagos — bounded pilot area only",
  "Abuja FCT — bounded pilot area only", "Common hard gates",
  "NIPOST CLRD", "FCTA Goods & Services", "business-premises permit",
  "vehicle-inspection certificate", "home/shared/virtual addresses"
]) assert.ok(runbook.toLowerCase().includes(term.toLowerCase()), "runbook coverage missing: " + term);

console.log("TIMOVO driver onboarding, trip eligibility, expiry, independent market compliance, driver-scoped service readiness and online availability contract checks passed.");
