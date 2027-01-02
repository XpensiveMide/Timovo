import fs from "node:fs";
import assert from "node:assert/strict";
const root=new URL("../",import.meta.url);
const html=fs.readFileSync(new URL("index.html",root),"utf8");
const migration=fs.readFileSync(new URL("supabase/migrations/20261223044810_timovo_launch_readiness_snapshot.sql",root),"utf8");
const pilotGate=fs.readFileSync(new URL("supabase/migrations/20261223045056_tighten_launch_readiness_driver_fare_profile_gate.sql",root),"utf8");
const marketReadiness=fs.readFileSync(new URL("supabase/migrations/20261228190000_per_market_operational_readiness_detail.sql",root),"utf8");
const report=fs.readFileSync(new URL("docs/market-research-launch-readiness-2026-12-23.md",root),"utf8");
assert.match(migration,/create or replace function public\.admin_get_launch_readiness\(\)/i);
assert.match(migration,/private\.timovo_session_is_active\(\)/);
assert.match(migration,/auth\.jwt\(\)->>'aal','aal1'\) <> 'aal2'/);
assert.match(migration,/public\.admin_users/);
assert.match(migration,/revoke all on function public\.admin_get_launch_readiness\(\) from public,anon/i);
assert.match(migration,/grant execute on function public\.admin_get_launch_readiness\(\) to authenticated/i);
for(const key of ["legal_authority","local_permits","insurance_liability","driver_verification","vehicle_roadworthiness","safety_plan","emergency_response","customer_support"]) assert.ok(migration.includes("'"+key+"'"),"missing compliance key "+key);
for(const city of ["Ado-Ekiti","Akure","Abuja","Lagos"]) assert.ok(migration.includes("'"+city+"'"),"missing pilot city "+city);
for(const metric of ["approved_drivers","approved_vehicles","active_confirmed_ngn_payout_recipients","fresh_verified_fuel_prices_in_target_markets","completed_trips","service_area_compliance_reviews"]) assert.ok(migration.includes("'"+metric+"'"),"missing live metric "+metric);
assert.match(html,/<div id="adminLaunchReadiness"><\/div>/);
assert.match(html,/db\.rpc\("admin_get_launch_readiness"\)/);
assert.match(html,/loadAdminLaunchReadiness\(messageBox\)/);
assert.match(html,/seven first-wave markets/);
assert.match(html,/Seven first-wave markets · separate city\/service approvals/);
assert.match(html,/state_transport_operator_approval/);
assert.match(html,/nipost_courier_license/);
assert.match(html,/Every market requires explicit state transport operator approval/);
assert.match(html,/current NIPOST CLRD courier\/logistics licence/);
assert.match(html,/state_transport_operator_approval","nipost_courier_license/);
assert.match(html,/31 active service-town entries are a location directory/);
assert.match(html,/data checks complete · external approval still required/);
assert.match(report,/\*\*NO-GO for public launch today\.\*\*/);
assert.match(report,/Special SME licence[\s\S]*does not authorise paid third-party courier services/);
assert.match(report,/Ado-Ekiti[\s\S]*Akure[\s\S]*Abuja[\s\S]*Lagos/);
assert.match(report,/https:\/\/clrd\.nipost\.gov\.ng\/license-categories/);
assert.match(report,/No compliance evidence has yet been recorded/);
assert.match(pilotGate,/private\.timovo_pilot_driver_vehicle_setup_ready/);
assert.match(pilotGate,/public\.vehicle_cost_profiles/);
assert.match(pilotGate,/public\.driver_payout_recipients/);
assert.match(pilotGate,/public\.fairfare_fuel_prices/);
assert.match(pilotGate,/public\.driver_has_current_license/);
assert.match(pilotGate,/public\.vehicle_has_current_documents/);
assert.match(pilotGate,/revoke all on function private\.timovo_pilot_driver_vehicle_setup_ready\(text,text,text\) from public,anon,authenticated/i);
assert.match(marketReadiness,/pg_get_functiondef/);
assert.match(marketReadiness,/car_ride_operational_data_ready/);
assert.match(marketReadiness,/motorcycle_parcel_operational_data_ready/);
assert.match(marketReadiness,/private\.timovo_pilot_driver_vehicle_setup_ready/);
assert.match(marketReadiness,/coalesce\(c\.is_active,false\)/);
assert.match(html,/market\.car_ride_operational_data_ready/);
assert.match(html,/market\.motorcycle_parcel_operational_data_ready/);
assert.match(html,/Driver, vehicle, FairFare and payout setup:/);
assert.match(html,/Combined city data gate:/);
// The public ride CTA must enter the passenger booking/authentication path,
// not the early-access interest flow (which explicitly does not book a ride).
assert.match(html, /id="publicBookRide" onclick="openPublicBooking\(\)">Book a ride/);
assert.match(html, /function openPublicBooking\(\)[\s\S]*?function openPassengerBooking\(\)/);
assert.match(html, /Please sign in or create a passenger account to continue booking/);
// The passenger CTA must reveal the real booking controls only for a signed-in
// passenger, and the submit handler must enforce role, coverage and confirmation.
assert.match(html,/function openPassengerBooking\(\)[\s\S]*?if\(!currentUser\|\|window\.timovoAccountRole!=="passenger"\)return;[\s\S]*?bookingSection\.classList\.remove\("hidden"\)/);
assert.match(html,/document\.getElementById\("bookingForm"\)\?\.addEventListener\("submit",async event=>\{/);
const bookingHandler=html.slice(html.indexOf('document.getElementById("bookingForm")?.addEventListener("submit"'));
assert.match(bookingHandler,/if\(!selectedArea\|\|!selectedArea\.is_active\)/);
assert.match(bookingHandler,/if\(window\.timovoAccountRole!=="passenger"\)/);
assert.match(bookingHandler,/if\(!window\.confirm\(reviewLines\.join\(/);
assert.match(bookingHandler,/const bookingUserId=currentUser\.id/);
assert.match(bookingHandler,/const isBookingSessionCurrent=\(\)=>currentUser\?\.id===bookingUserId&&window\.timovoAccountRole===bookingRole&&bookingRole==="passenger"/);
assert.match(bookingHandler,/Your request will not dispatch a driver automatically/);
assert.match(bookingHandler,/customer_create_motorcycle_parcel_booking/);
assert.match(bookingHandler,/Refresh My bookings before trying again to avoid creating a duplicate request/);
// Booking history is passenger-only and must not fetch or render after a role switch.
const bookingHistoryLoader=html.slice(html.indexOf("async function loadBookingsInternal(loadId){"),html.indexOf("async function loadBookings(){",html.indexOf("async function loadBookingsInternal(loadId){")));
assert.match(bookingHistoryLoader,/if\(!currentUser\|\|window\.timovoAccountRole!==\"passenger\"\)return;/);
assert.match(bookingHistoryLoader,/\.eq\("customer_id",currentUser\.id\)/);
assert.match(bookingHistoryLoader,/loadId!==latestPassengerBookingsLoad\|\|currentUser\?\.id!==userId\|\|window\.timovoAccountRole!==userRole/);
assert.match(bookingHistoryLoader,/window\.timovoAccountRole!==\"passenger\"\)return;/);
assert.match(html,/async function loadBookings\(\)[\s\S]*?await syncDispatchRealtime\(\)/);
// Account switches invalidate in-flight passenger booking reads and clear the prior history.
const accountCleanup=html.slice(html.indexOf("function clearAccountScopedWorkspace()"),html.indexOf("async function loadAdminPassengerSupport"));
assert.match(accountCleanup,/latestPassengerBookingsLoad\+\+/);
assert.match(accountCleanup,/"bookingHistory"[\s\S]*?element\.replaceChildren\(\)/);
// Admin compliance must be able to create the first record when the register is empty.
const complianceAdmin=html.slice(html.indexOf("async function loadAdminAreaCompliance(messageBox){"),html.indexOf("async function loadAdminServiceAreas(messageBox)"));
assert.match(complianceAdmin,/db\.rpc\("admin_list_service_area_compliance"\)/);
assert.match(complianceAdmin,/from\("service_cities"\)[\s\S]*?select\("id,city,state,is_active"\)/);
assert.match(complianceAdmin,/directory\.forEach\(city=>/);
assert.match(complianceAdmin,/rows\.push\(row\)/);
assert.doesNotMatch(complianceAdmin,/new Map\(rows\.map\(x=>\[x\.city_id/);

// Protected motorcycle parcel booking creation must enforce current session,
// passenger-only identity, enabled city and exact service-area compliance.
// Validate real map pins, handling limits, restricted-item acknowledgement,
// recipient contact, and all related booking/parcel/contact records.
// Driver online status must fail closed unless the matching city/service mode
// has a complete, approved compliance snapshot. A directory-active city alone
// is not regulatory clearance.
const driverOnlineComplianceMigration=fs.readFileSync(new URL("supabase/migrations/20261230160000_gate_driver_online_status_on_service_compliance.sql",root),"utf8");
assert.match(driverOnlineComplianceMigration,/create or replace function private\.guard_driver_availability_service_compliance\(\)/i);
assert.match(driverOnlineComplianceMigration,/new\.is_available is true and old\.is_available is distinct from true/i);
assert.match(driverOnlineComplianceMigration,/private\.timovo_service_area_dispatch_approved\(\s*new\.operating_city,\s*new\.operating_state,\s*'car_ride'\s*\)/i);
assert.match(driverOnlineComplianceMigration,/private\.timovo_service_area_dispatch_approved\(\s*new\.operating_city,\s*new\.operating_state,\s*'motorcycle_parcel'\s*\)/i);
assert.match(driverOnlineComplianceMigration,/before update of is_available on public\.drivers/i);
assert.match(driverOnlineComplianceMigration,/raise exception[\s\S]*until your operating city and at least one approved vehicle are cleared/i);

const motorcycleParcelMigration=fs.readFileSync(new URL("supabase/migrations/20261230150000_require_compliance_before_motorcycle_parcel_booking.sql",root),"utf8");
assert.match(motorcycleParcelMigration,/create or replace function public\.customer_create_motorcycle_parcel_booking\(/i);
assert.match(motorcycleParcelMigration,/private\.timovo_session_is_active\(\)/);
assert.match(motorcycleParcelMigration,/Only passenger accounts can create parcel requests/);
assert.match(motorcycleParcelMigration,/public\.drivers/);
assert.match(motorcycleParcelMigration,/public\.admin_users/);
assert.match(motorcycleParcelMigration,/public\.service_cities/);
assert.match(motorcycleParcelMigration,/private\.timovo_service_area_dispatch_approved\(p_city,p_state,'motorcycle_parcel'\)/);
assert.match(motorcycleParcelMigration,/Valid pickup and destination map pins are required/);
assert.match(motorcycleParcelMigration,/p_weight_kg>20/);
assert.match(motorcycleParcelMigration,/p_length_cm>60/);
assert.match(motorcycleParcelMigration,/p_declared_value_ngn>10000000/);
assert.match(motorcycleParcelMigration,/p_restricted_items_acknowledged,false\) is not true/);
assert.match(motorcycleParcelMigration,/p_recipient_phone !~/);
assert.match(motorcycleParcelMigration,/insert into public\.bookings/);
assert.match(motorcycleParcelMigration,/insert into public\.booking_parcel_specs/);
assert.match(motorcycleParcelMigration,/insert into public\.booking_parcel_recipient_contacts/);

const expandedMarkets=fs.readFileSync(new URL("supabase/migrations/20270102000400_expand_first_wave_to_six_yoruba_states_and_fct.sql",root),"utf8");
const expandedCities=fs.readFileSync(new URL("supabase/migrations/20270102000500_add_yoruba_first_wave_city_directory_entries.sql",root),"utf8");
const licenceEvidence=fs.readFileSync(new URL("supabase/migrations/20270102000600_require_state_and_courier_licence_evidence_in_readiness.sql",root),"utf8");
const tenChecks=fs.readFileSync(new URL("supabase/migrations/20270102000700_require_all_ten_service_area_compliance_checks.sql",root),"utf8");
const firstWave=fs.readFileSync(new URL("docs/FIRST_WAVE_MARKET_ACTIVATION_CHECKLIST.md",root),"utf8");
const regulatorySql=fs.readFileSync(new URL("supabase/tests/first_wave_regulatory_gates_test.sql",root),"utf8");
for(const [state,city] of [["Ekiti","Ado-Ekiti"],["Lagos","Lagos"],["Ogun","Abeokuta"],["Ondo","Akure"],["Osun","Osogbo"],["Oyo","Ibadan"],["Federal Capital Territory","Abuja"]]) {
  assert.ok(expandedMarkets.includes("('"+state+"'::text,'"+city+"'::text)"),"missing first-wave market "+state);
}
for(const [state,city] of [["Oyo","Ibadan"],["Ogun","Abeokuta"],["Osun","Osogbo"]]) {
  assert.ok(expandedCities.includes("('"+city+"','"+state+"')"),"missing directory city "+city);
}
assert.match(expandedCities,/SELECT v\.city,v\.state,'Nigeria',false/);
assert.match(expandedMarkets,/refusing unsafe text patch/);
assert.match(licenceEvidence,/state_transport_operator_approval/);
assert.match(licenceEvidence,/nipost_courier_license/);
assert.match(licenceEvidence,/p_service_mode='motorcycle_parcel'/);
assert.match(licenceEvidence,/REVOKE ALL ON FUNCTION private\.timovo_service_area_compliance_snapshot/);
assert.match(regulatorySql,/Car ride must require state transport approval but not a NIPOST courier licence/);
assert.match(regulatorySql,/Motorcycle parcel must require both state transport approval and NIPOST courier licence/);
assert.match(regulatorySql,/Expired NIPOST courier licence must fail closed/);
assert.match(regulatorySql,/ROLLBACK/);
assert.match(licenceEvidence,/private\.timovo_service_area_evidence_current/);
assert.match(licenceEvidence,/e\.review_status='verified'/);
assert.match(licenceEvidence,/e\.service_city_id=p_city_id/);
assert.match(licenceEvidence,/e\.service_mode=p_service_mode/);
assert.match(licenceEvidence,/state_transport_operator_approval/);
assert.match(licenceEvidence,/nipost_courier_license/);
assert.match(tenChecks,/All ten compliance checks are required/);
assert.match(tenChecks,/state_transport_operator_approval/);
assert.match(tenChecks,/nipost_courier_license/);
assert.match(tenChecks,/v_key='nipost_courier_license' AND p_service_mode='car_ride' AND v_status='not_required'/);
assert.match(tenChecks,/This compliance category cannot be waived for this service/);
assert.match(tenChecks,/Verified documentary evidence is required/);
assert.match(tenChecks,/review_status='verified'/);
assert.match(tenChecks,/v_status IN \('approved','not_required'\)/);
assert.match(tenChecks,/Evidence for % must be verified, current and linked to this city and service/);
assert.match(tenChecks,/v_key IN \\(\\s*'insurance_liability','vehicle_roadworthiness',\\s*'state_transport_operator_approval','nipost_courier_license'\\s*\\)/);
assert.match(tenChecks,/Compliance expiry cannot extend beyond the uploaded evidence expiry/);
assert.match(tenChecks,/e\.service_city_id=p_city_id AND e\.service_mode=p_service_mode/);
assert.match(html,/NIPOST is not applicable to car rides/);
assert.match(licenceEvidence,/private\.timovo_compliance_evidence_current\(r\.key,c\.checks->r\.key\)/);
assert.match(licenceEvidence,/private\.timovo_service_area_evidence_current\(/);
assert.match(licenceEvidence,/p_service_mode<>'motorcycle_parcel'/);
assert.match(licenceEvidence,/review_status='verified'/);
assert.match(licenceEvidence,/p_entry->>'status'='approved' AND p_key IN/);
assert.match(licenceEvidence,/ARRAY\['nipost_courier_license'\]/);
assert.match(html,/key==="nipost_courier_license"&&modeSelect\.value==="car_ride"/);
assert.match(html,/const syncWaiver=\(\)=>/);
assert.match(html,/Not required · permitted service-specific exemption/);
assert.match(tenChecks,/admin_register_service_area_compliance_evidence/);
assert.match(tenChecks,/service_area_compliance_evidence_check_key_check/);
assert.match(tenChecks,/p_check_key not in/);
assert.match(tenChecks,/Verified documentary evidence is required/);
assert.match(tenChecks,/review_status='verified'/);
assert.match(tenChecks,/valid_until/);
assert.match(html,/evidenceExpiryRequired/);
assert.match(html,/A current expiry date is required for this licence or insurance evidence/);
assert.match(html,/Enter a valid expiry date for approved insurance, roadworthiness, state transport approval and NIPOST licence evidence/);
assert.match(html,/State transport operator \/ e-hailing approval/);
assert.match(html,/NIPOST CLRD courier \/ logistics operator licence/);
for(const state of ["Ekiti","Lagos","Ogun","Ondo","Osun","Oyo","Abuja FCT"]) assert.ok(firstWave.includes(state),"first-wave checklist missing "+state);
assert.match(firstWave,/No city or service mode is activated by inclusion in the first-wave scope/);
assert.match(firstWave,/Regional licence as permission to operate within one geopolitical zone/);
assert.match(firstWave,/State\/Special SME licence[\\s\\S]*does not authorise a third-party courier platform/);
assert.match(firstWave,/Osun State Integrated Transport, Traffic and Park Management System Law, 2026/);
assert.match(firstWave,/Ondo State Government services portal lists a Public Transport Permit/);
assert.match(firstWave,/published Lagos e-hailing guidelines distinguish an app\/service entity from the taxi\/app operator/);
assert.match(firstWave,/Ogun Ministry of Transportation stated in January 2026/);
assert.match(firstWave,/Oyo State has publicly supported a ride-hailing service launch in Ibadan/);
assert.match(firstWave,/Ekiti.*biometric registration and obtain a valid riding permit/s);
assert.match(firstWave,/FCTA's official AIITIS portal lists a dedicated E-Hailing Passenger Operator licence/);
assert.match(firstWave,/separate Goods and Services Transport Operator licence/);
assert.match(firstWave,/permits are issued through the six Area Councils/);
assert.match(firstWave,/Courier\/Logistics Services category/);
assert.match(firstWave,/application, trip and annual fees/);
assert.match(firstWave,/November 2026 reporting quotes the FCTA Transportation Secretariat/);
assert.match(firstWave,/2020 guideline and are not treated as current fees/);
assert.match(firstWave,/CAC incorporation is approved/);
console.log("TIMOVO seven-market coverage, protected motorcycle parcel booking, regulatory research and authenticated passenger journey checks passed.");
