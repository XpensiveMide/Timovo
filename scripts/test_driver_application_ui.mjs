import fs from "node:fs";
import assert from "node:assert/strict";

const html=fs.readFileSync(new URL("../index.html",import.meta.url),"utf8");

// Drivers may apply before owning a vehicle, but the application must never
// imply that an unverified or placeholder vehicle can receive live trips.
for(const phrase of [
  "No vehicle yet? You can still apply.",
  "Choose a partner, rental or lease arrangement",
  "You must register and get the vehicle approved before accepting trips.",
  "Your account will remain offline and cannot receive trips until a real vehicle is registered, checked and approved.",
  "driver_save_vehicle_access_details",
  "p_partner_vehicle_permission",
  "p_rental_provider",
  "driver_set_service_area"
]) assert.ok(html.includes(phrase),"Driver application UI is missing: "+phrase);

// The online decision must require all personal, vehicle and service-area
// prerequisites; no_vehicle is deliberately excluded from eligible arrangements.
assert.match(html,/\["own_vehicle",\s*"partner_vehicle",\s*"rented_leased"\]\.includes\(driver\.vehicle_arrangement\)/);
assert.match(html,/driver\.partner_vehicle_permission === true/);
assert.match(html,/driver\\.rental_provider\\s*\\|\\|\\s*""/);
assert.match(html,/approvedVehicleCount > 0/);
assert.match(html,/hasApprovedIdentity && hasCurrentLicense/);
assert.match(html,/nationalLocations\.some\(area=>area\.state===driver\.operating_state&&area\.city===driver\.operating_city&&area\.is_active\)/);
assert.match(html,/if\(driver\.is_available&&!canGoOnline\)/);
assert.match(html,/driver_set_availability/);
assert.match(html,/You have been taken offline because a required driver check, approved vehicle document or active operating area is not ready/);

// Application submission and account-context guards must remain explicit.
assert.match(html,/Submitting this application does not approve you or guarantee trips/);
assert.match(html,/currentUser\?\.id===actionUserId&&window\.timovoAccountRole==="driver"/);
assert.match(html,/dashboardIsCurrent\(\)/);

console.log("TIMOVO driver application UX, vehicle-access proof, offline and online-readiness contracts passed.");
