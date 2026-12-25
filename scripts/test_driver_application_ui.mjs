import fs from "node:fs";
import assert from "node:assert/strict";

const html=fs.readFileSync(new URL("../index.html",import.meta.url),"utf8");

// Drivers may apply before owning a vehicle, but the application must never
// imply that an unverified or placeholder vehicle can receive live trips.
for(const phrase of [
  "No vehicle yet? You can still apply.",
  "Choose a partner, rental or lease arrangement",
  "You must register and get the vehicle approved before accepting trips.",
  "Your account will remain offline and cannot receive trips until a vehicle is registered, checked and approved.",
  "driver_save_vehicle_access_details",
  "p_partner_vehicle_permission",
  "p_rental_provider",
  "driver_set_service_area"
]) assert.ok(html.includes(phrase),"Driver application UI is missing: "+phrase);

// The online decision must require all personal, vehicle and service-area
// prerequisites; no_vehicle is deliberately excluded from eligible arrangements.
assert.match(html,/\["own_vehicle",\s*"partner_vehicle",\s*"rented_leased"\]\.includes\(driver\.vehicle_arrangement\)/);
assert.match(html,/driver\.partner_vehicle_permission === true/);
assert.match(html,/driver\.rental_provider\s*\|\|\s*""/);
assert.match(html,/approvedVehicleCount > 0/);
assert.match(html,/hasApprovedIdentity && hasCurrentLicense/);
assert.match(html,/nationalLocations\.some\(area=>area\.state===driver\.operating_state&&area\.city===driver\.operating_city&&area\.is_active\)/);
assert.match(html,/if\(driver\.is_available&&!canGoOnline\)/);
assert.match(html,/driver_set_availability/);
assert.match(html,/You have been taken offline because a required driver check, approved vehicle document or active operating area is not ready/);

// Driver dashboard must display and enforce separate server-derived approval
// for car ride-hailing and motorcycle parcel delivery. Unknown RPC state fails closed.
assert.match(html,/db\.rpc\("driver_service_area_readiness"\)/);
assert.match(html,/serviceAreaReadinessError/);
assert.match(html,/serviceAreaReadiness\?\.car_ride\?\.ready===true/);
assert.match(html,/serviceAreaReadiness\?\.motorcycle_parcel\?\.ready===true/);
assert.match(html,/!serviceAreaReadinessError && hasIndependentlyApprovedService/);
assert.match(html,/Car ride service approval/);
assert.match(html,/Motorcycle parcel service approval/);
assert.match(html,/Car rides and motorcycle parcels are approved separately/);

// Application submission and account-context guards must remain explicit.
assert.match(html,/Submitting this application does not approve you or guarantee trips/);
assert.match(html,/currentUser\?\.id===actionUserId&&window\.timovoAccountRole==="driver"/);
assert.match(html,/dashboardIsCurrent\(\)/);


// Passenger pickup safety: the assigned-driver card must expose the exact
// approved vehicle identity before boarding, including its registration plate.
const assignedVehicleCard=html.slice(html.indexOf('data.verified?"Verified TIMOVO driver"'),html.indexOf('let savedVehicleDecision=null'));
assert.ok(assignedVehicleCard.length>0,"Assigned driver vehicle identity card must exist");
for(const field of ["data.vehicle_color","data.vehicle_make","data.vehicle_model","data.vehicle_type","data.plate_number"])
  assert.ok(assignedVehicleCard.includes(field),"Passenger pickup card is missing "+field);
assert.ok(assignedVehicleCard.includes("data.vehicle_verified?"),"Passenger must see vehicle verification status");
assert.ok(assignedVehicleCard.includes("Before boarding:"),"Passenger must receive the vehicle-match safety instruction");
assert.ok(assignedVehicleCard.includes("Do not enter a different vehicle"),"Passenger must be warned against an unverified vehicle substitution");

console.log("TIMOVO driver application UX, vehicle-access proof, passenger pickup vehicle identity, offline and online-readiness contracts passed.");


// Market readiness: a live service city is not enough. Each city and service
// mode needs a traceable compliance review and a different MFA administrator's
// independent verification before its compliance snapshot can be ready.
const complianceMigration=fs.readFileSync(new URL("../supabase/migrations/20261225200000_require_independent_service_area_compliance_verification.sql",import.meta.url),"utf8");
for(const phrase of [
  "admin_list_service_area_compliance",
  "admin_upsert_service_area_compliance",
  "admin_verify_service_area_compliance",
  "Independent verification requires a different administrator with an active MFA session.",
  "Independently verified:",
  "Car ride-hailing",
  "Motorcycle parcel delivery"
]) assert.ok(html.includes(phrase),"Admin market-compliance interface is missing: "+phrase);
assert.match(complianceMigration,/coalesce\(auth\.jwt\(\)->>'aal','aal1'\)<>'aal2'/);
assert.match(complianceMigration,/private\.timovo_session_is_active\(\)/);
assert.match(complianceMigration,/review_updated_by<>verified_by/);
assert.match(complianceMigration,/new\.verified_by:=null;[\s\S]*?new\.verified_at:=null;/);
assert.match(complianceMigration,/legal_authority[\s\S]*local_permits[\s\S]*insurance_liability[\s\S]*driver_verification[\s\S]*vehicle_roadworthiness[\s\S]*safety_plan[\s\S]*emergency_response[\s\S]*customer_support/);
assert.match(complianceMigration,/'ready',coalesce\(bool_and\(e\.complete\),false\)[\s\S]*independent_verification/);
assert.match(complianceMigration,/char_length\(btrim\(coalesce\(v_value->>'note',''\)\)\)<10/);

console.log("TIMOVO independent city/service-mode compliance review and MFA second-verifier contracts passed.");
