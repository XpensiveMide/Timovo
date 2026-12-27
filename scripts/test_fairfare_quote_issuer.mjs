import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
const source = readFileSync("supabase/functions/fairfare-quote/index.ts","utf8");
const app=readFileSync("index.html","utf8");
for (const part of [
  "ORS_USER_COORDINATES_APPROVED",
  "ORS_LICENSE_APPROVED",
  "ORS_PRIVACY_NOTICE_PUBLISHED",
  "FAIRFARE_COMMISSION_RATE",
  "SUPABASE_SERVICE_ROLE_KEY",
  "fairfare_consume_route_quota",
  "timovo_validate_active_session",
  "booking.pickup_latitude",
  "booking.destination_latitude",
  "vehicle_cost_profiles",
  "validVehicleAccessType",
  "profile.vehicle_access_type !== \"owned\"",
  "trip_time_buffer_minutes === null",
  "fuel_buffer_percent === null",
  "trip_time_buffer_minutes",
  "fuel_buffer_percent",
  "estimatedDurationWithBuffer",
  "bufferedFuelConsumption",
  "fairfare_fuel_prices",
  "fairfare_store_quote",
  "expires_at:expiresAt",
  "service_type !== \"ride\"",
  "vehicle_type",
  "No protected fare was issued"
]) assert.ok(source.includes(part), `Missing quote issuer safeguard: ${part}`);
assert.ok(!source.includes("admin.schema(\"private\")"), "Private schema must not be accessed through exposed PostgREST schema.");
console.log("FairFare quote issuer contract tests passed.");

const quoteOfferMigration=readFileSync("supabase/migrations/20261223070000_bind_fairfare_quote_to_booking_service.sql","utf8").toLowerCase();
assert.ok(quoteOfferMigration.includes("v_booking.service_type = 'ride' and v_quote.service_type <> 'car_ride'"),"Car quotes must only authorize car ride bookings.");
assert.ok(quoteOfferMigration.includes("v_booking.service_type = 'express' and v_quote.service_type <> 'motorcycle_delivery'"),"Motorcycle quotes must only authorize express parcel bookings.");
assert.ok(quoteOfferMigration.includes("v_booking.service_type not in ('ride', 'express')"),"Unknown service types must fail closed.");

const accessMigration=readFileSync("supabase/migrations/20261223071000_vehicle_access_type_fairfare.sql","utf8").toLowerCase();
for(const part of ["vehicle_access_type","owned","rented","financed","leased","check (vehicle_access_type in"]) assert.ok(accessMigration.includes(part),"Missing vehicle access classification: "+part);
for(const part of ["How you access this vehicle","Owned (including fully paid-off)","Rented / daily or weekly hire","Financed / loan repayment","Leased","values.vehicle_access_type=costControls.vehicle_access_type.value"]) assert.ok(app.includes(part),"Missing driver vehicle access profile control: "+part);
assert.ok(app.includes("These operating costs and target earnings are declared by you; TIMOVO does not treat them as independently verified."),"Driver cost profiles must be clearly identified as self-declared.");
assert.ok(app.includes('accessPlaceholder.value="";accessPlaceholder.textContent="Choose vehicle access type"'),"New vehicle profiles must explicitly select owned, rented, financed or leased access.");
assert.ok(app.includes('fuelPlaceholder.value="";fuelPlaceholder.textContent="Choose fuel type"'),"New vehicle profiles must explicitly select petrol or diesel.");
assert.ok(app.includes('costControls.vehicle_access_type.value=profile?.vehicle_access_type||""'),"Missing vehicle access must not silently default to owned.");
assert.ok(app.includes('costControls.fuel_type.value=profile?.fuel_type||""'),"Missing fuel type must not silently default to petrol.");
assert.ok(app.includes("FairFare separately requires a fresh, administrator-verified local fuel price and an approved route estimate"),"Driver UI must distinguish declared costs from verified fuel and routing inputs.");
for(const part of ["Avoid double-counting","if that charge already covers wear or depreciation","Keep your time value separate from your additional target earnings"]) assert.ok(app.includes(part),"Missing FairFare cost-entry guidance: "+part);

const motorcycleSource=readFileSync("supabase/functions/fairfare-motorcycle-quote/index.ts","utf8");
for(const part of ["GOOGLE_ROUTES_COORDINATES_APPROVED","GOOGLE_ROUTES_BILLING_APPROVED","GOOGLE_ROUTES_NOTICE_PUBLISHED","GOOGLE_MAPS_ROUTES_API_KEY","fairfare_consume_route_quota","fairfare_consume_motorcycle_route_monthly_quota","travelMode:\"TWO_WHEELER\"","booking.service_type!==\"express\"","booking.journey_type!==\"local\"","booking_parcel_specs","parcel_handling_minutes","fairfare_fuel_prices","fairfare_store_quote","motorcycle_delivery","betaWarning","No fare was issued"])
 assert.ok(motorcycleSource.includes(part),"Missing motorcycle quote safeguard: "+part);
assert.ok(!motorcycleSource.includes("driving-car"),"Motorcycle pricing must not use car routing.");

for(const part of ["parcel_cost_per_kg","parcel_cost_per_litre_volume","fragile_parcel_surcharge","parcelVolumeLitres","weightBasedParcelCost","volumeBasedParcelCost","Math.max(weightBasedParcelCost,volumeBasedParcelCost)","fragileParcelCost","parcelCostBreakdown"])
 assert.ok(motorcycleSource.includes(part),"Missing parcel-size/weight cost protection: "+part);
for(const part of ["requiredCostValues","profile.parcel_cost_per_kg","profile.parcel_cost_per_litre_volume","profile.fragile_parcel_surcharge","v===null","v===undefined","validAccessType","vehicle_access_type!==\"owned\"","typeof parcel.is_fragile!==\"boolean\"",'parcel_category!=="string"'])
 assert.ok(motorcycleSource.includes(part),"Motorcycle quote must reject incomplete cost and parcel data: "+part);
for(const part of ["parcel_cost_per_kg","parcel_cost_per_litre_volume","fragile_parcel_surcharge"])
 assert.ok(app.includes(part),"Driver cost profile is missing parcel cost control: "+part);

const parcelMigration=readFileSync("supabase/migrations/20261223053000_motorcycle_parcel_booking_protection.sql","utf8").toLowerCase();
for(const part of ["booking_parcel_specs","booking_parcel_recipient_contacts","customer_create_motorcycle_parcel_booking","restricted_items_acknowledged","20","60","private.timovo_session_is_active()","grant execute"])
 assert.ok(parcelMigration.includes(part),"Missing parcel booking safeguard: "+part);
const handlingMigration=readFileSync("supabase/migrations/20261223053500_motorcycle_parcel_handling_cost.sql","utf8").toLowerCase();
assert.ok(handlingMigration.includes("parcel_handling_minutes"),"Driver-declared parcel handling time must be stored.");
for(const part of ["parcelDetails","customer_create_motorcycle_parcel_booking","fairfare-motorcycle-quote","booking_parcel_specs","parcelRecipientPhone","parcelRestrictedAck","parcel_handling_minutes"])
 assert.ok(app.includes(part),"Missing motorcycle parcel UI integration: "+part);

const recipientPhoneMigration=readFileSync("supabase/migrations/20261223054000_validate_nigerian_parcel_recipient_phone.sql","utf8");
assert.ok(recipientPhoneMigration.includes("booking_parcel_recipient_phone_ng"),"Recipient phone must be validated as a Nigerian mobile number.");

assert.ok(app.includes("booking_parcel_recipient_contacts"),"Assigned delivery rider must receive recipient contact details.");
assert.ok(app.includes("expressTripIds"),"Recipient contact reads must be limited to assigned Express trips.");
assert.ok(parcelMigration.toLowerCase().includes("parcel_recipient_visible_to_customer_or_assigned_driver"),"Recipient contact RLS must restrict access to the customer and assigned driver.");

const motorcycleQuotaMigration=readFileSync("supabase/migrations/20261223055000_fairfare_motorcycle_monthly_quota.sql","utf8").toLowerCase();
for(const part of ["fairfare_motorcycle_route_monthly_usage","request_count <= 700","fairfare_consume_motorcycle_route_monthly_quota","request_count<700","grant execute","to authenticated"])
 assert.ok(motorcycleQuotaMigration.includes(part),"Missing motorcycle monthly cost-control safeguard: "+part);

const driverQuotaMigration=readFileSync("supabase/migrations/20261223055500_require_approved_driver_for_motorcycle_route_quota.sql","utf8").toLowerCase();
assert.ok(driverQuotaMigration.includes("d.verification_status='approved'")&&driverQuotaMigration.includes("d.is_available=true"),"Only approved available drivers may consume motorcycle routing quota.");

const offerUi=app.slice(app.indexOf('const commissionRate=Number(quote.commissionRate)'),app.indexOf('const fareReview=',app.indexOf('const commissionRate=Number(quote.commissionRate)')));
for(const part of ['quote.commissionRate','quote.requiredDriverNet','actualPlatformFee=Math.round(amount*commissionRate*100)/100','actualDriverNet=Math.round((amount-actualPlatformFee)*100)/100', 'Your estimated driver net'])
 assert.ok(app.includes(part),"Driver must see the actual fare commission and estimated net: "+part);
assert.ok(offerUi.includes('actualDriverNet+0.001<requiredDriverNet'),"Fare offer must fail closed if the net amount is below required driver earnings.");

const readinessMigration=readFileSync("supabase/migrations/20261223040430_tighten_fairfare_readiness_cost_profile_checks.sql","utf8").toLowerCase();
for(const part of ["private.timovo_session_is_active()","public.admin_users","aal2","join public.vehicles","vehicle_access_type in ('owned','rented','financed','leased')","p.parcel_cost_per_kg","interval '72 hours'","revoke all on function public.admin_get_fairfare_readiness() from public, anon","grant execute on function public.admin_get_fairfare_readiness() to authenticated"])
 assert.ok(readinessMigration.includes(part),"FairFare readiness RPC must preserve admin MFA and accurate operating-cost checks: "+part);
for(const part of ['id="ffReadinessPanel"','id="ffReadinessRefresh"','db.rpc("admin_get_fairfare_readiness")','complete_approved_driver_cost_profiles','fresh_verified_fuel_price_records','car routing requires the ORS privacy'])
 assert.ok(app.includes(part),"Admin FairFare readiness panel is missing: "+part);

const fuelCoverageMigration=readFileSync("supabase/migrations/20261223040500_fairfare_readiness_fuel_coverage_gaps.sql","utf8").toLowerCase();
for(const part of ["fuel_coverage_gaps","cross join (values ('petrol'::text),('diesel'::text))","p.observed_at>=now()-interval '72 hours'","p.verified_at>=now()-interval '72 hours'","public.service_cities","aal2"])
 assert.ok(fuelCoverageMigration.includes(part),"FairFare readiness must identify city-level stale or missing fuel data: "+part);
for(const part of ["data.fuel_coverage_gaps","active-city fuel coverage gaps","missing fresh:","google routes coordinate/privacy"])
 assert.ok(app.toLowerCase().includes(part.toLowerCase()),"Admin readiness must expose actionable city fuel gaps and provider gates: "+part);

const fuelWritePolicyMigration=readFileSync("supabase/migrations/20261223040600_remove_legacy_non_mfa_fairfare_fuel_write_policies.sql","utf8").toLowerCase();
for(const weakPolicy of ['timovo admins can insert fairfare fuel prices','timovo admins can update fairfare fuel prices','timovo admins can delete fairfare fuel prices'])
 assert.ok(fuelWritePolicyMigration.includes('drop policy if exists "'+weakPolicy+'"'),"Legacy non-MFA FairFare fuel write policy must be removed: "+weakPolicy);
const restrictiveSessionMigration=readFileSync("supabase/migrations/20261223040700_make_fairfare_session_policies_restrictive.sql","utf8").toLowerCase();
for(const part of ["on public.fairfare_fuel_prices as restrictive for all to authenticated","on public.vehicle_cost_profiles as restrictive for all to authenticated","private.timovo_session_is_active()"])
 assert.ok(restrictiveSessionMigration.includes(part),"FairFare session protection must be restrictive rather than permissive: "+part);
const mfaFuelWriteMigration=readFileSync("supabase/migrations/20261223040800_restore_mfa_gated_fairfare_fuel_admin_writes.sql","utf8").toLowerCase();
for(const part of ["as permissive for insert to authenticated","as permissive for update to authenticated","as permissive for delete to authenticated","auth.jwt()->>'aal','aal1')='aal2'","verified_by=auth.uid()","public.admin_users","private.timovo_session_is_active()"])
 assert.ok(mfaFuelWriteMigration.includes(part),"FairFare fuel writes must require an active MFA admin session: "+part);

const motorcycleQuoteSource=readFileSync("supabase/functions/fairfare-motorcycle-quote/index.ts","utf8");
assert.ok(motorcycleQuoteSource.includes('typeof fuel.source_name!=="string"||fuel.source_name.trim().length<2'),"Motorcycle FairFare must reject missing or uncredible fuel source names");
assert.ok(motorcycleQuoteSource.includes('!/^https:\\/\\//i.test(fuel.source_url)'),"Motorcycle FairFare must reject non-HTTPS fuel source URLs");

const vehicleCostUi=app.slice(app.indexOf('const costFields='),app.indexOf('const vendors=document.createElement("section")'));
for(const part of ['const isMotorcycle=["motorcycle","bike"]','const requiredCostKeys=','const parcelCostKeys=','if(!isMotorcycle&&parcelCostKeys.includes(key)){values[key]=0;continue;}','key==="parcel_handling_minutes"&&(value<=0||value>120)','costControls.vehicle_access_type.value!=="owned"&&value<=0','values[key]=raw===""?null:value']) assert.ok(vehicleCostUi.includes(part),"Missing service-specific FairFare driver cost validation: "+part);

const readinessTightening=readFileSync("supabase/migrations/20261223072000_tighten_motorcycle_fairfare_readiness.sql","utf8").toLowerCase();
assert.ok(readinessTightening.includes("p.parcel_handling_minutes > 0")&&readinessTightening.includes("p.parcel_handling_minutes <= 120"),"Readiness must not count motorcycle profiles without valid positive parcel-handling time");

const bufferReadiness=readFileSync("supabase/migrations/20261223073000_require_fare_buffers_in_readiness.sql","utf8").toLowerCase();
assert.ok(bufferReadiness.includes("p.trip_time_buffer_minutes is not null")&&bufferReadiness.includes("p.trip_time_buffer_minutes between 0 and 180"),"Readiness must require the same valid driver time buffer as the quote issuer");
assert.ok(bufferReadiness.includes("p.fuel_buffer_percent is not null")&&bufferReadiness.includes("p.fuel_buffer_percent between 0 and 100"),"Readiness must require the same valid fuel buffer as the quote issuer");
assert.ok(bufferReadiness.includes("p.vehicle_access_cost_per_trip is not null"),"Readiness must require a stored per-trip vehicle access cost");
