import fs from "node:fs";
import assert from "node:assert/strict";

const root = new URL("../", import.meta.url);
const migration = fs.readFileSync(new URL("supabase/migrations/20261230210000_require_dispatch_readiness_for_passenger_offer_summary.sql", root), "utf8");
const finalMigration = fs.readFileSync(new URL("supabase/migrations/20270101000700_gate_passenger_offer_summary_on_service_compliance.sql", root), "utf8");
const app = fs.readFileSync(new URL("index.html", root), "utf8");
const availabilityMigration = fs.readFileSync(new URL("supabase/migrations/20261230160000_gate_driver_online_status_on_service_compliance.sql", root), "utf8");
const operatingAreaGate = fs.readFileSync(new URL("supabase/migrations/20270101001100_revalidate_online_driver_when_operating_area_changes.sql", root), "utf8");
const dispatchNotificationMigration = fs.readFileSync(new URL("supabase/migrations/20261230170000_gate_driver_discovery_and_notifications_on_service_compliance.sql", root), "utf8");
const carQuote = fs.readFileSync(new URL("supabase/functions/fairfare-quote/index.ts", root), "utf8");
const motorcycleQuote = fs.readFileSync(new URL("supabase/functions/fairfare-motorcycle-quote/index.ts", root), "utf8");

assert.match(migration, /create or replace function public\.customer_get_driver_offer_summary\(\s*p_booking_id uuid,\s*p_driver_id uuid\s*\)/i);
assert.match(migration, /private\.timovo_session_is_active\(\)/);
assert.match(migration, /b\.customer_id = \(select auth\.uid\(\)\)/);
assert.match(migration, /o\.status = 'pending'/);
assert.match(migration, /b\.status = 'pending'/);
assert.match(migration, /public\.driver_has_current_license\(d\.id\)/);
assert.match(migration, /public\.vehicle_has_current_documents\(v\.id\)/);
assert.match(migration, /presence\.updated_at >= pg_catalog\.now\(\) - interval '90 seconds'/);
assert.match(migration, /private\.timovo_service_area_dispatch_approved\(/);
assert.match(migration, /'car_ride'/);
assert.match(migration, /'motorcycle_parcel'/);
assert.match(migration, /'verified_driver'/);
assert.match(migration, /'dispatch_ready'/);

 // The final compliance-aware replacement must preserve the original live
 // booking window and unassigned-booking constraints; no stale scheduled offer
 // may be exposed after the booking is moved outside the 30-minute dispatch window.
 assert.ok(finalMigration.includes("b.status='pending' AND b.driver_id IS NULL"));
 assert.ok(finalMigration.includes("b.scheduled_at IS NULL OR b.scheduled_at>pg_catalog.now()"));
 assert.ok(finalMigration.includes("b.scheduled_at IS NULL OR b.scheduled_at<=pg_catalog.now()+interval '30 minutes'"));
 assert.ok(finalMigration.includes("private.timovo_service_area_dispatch_approved(b.city,b.state,'car_ride')"));
 assert.ok(finalMigration.includes("private.timovo_service_area_dispatch_approved(b.city,b.state,'motorcycle_parcel')"));

const offerRender = app.slice(app.indexOf("const allBookingOffers="), app.indexOf("const allBookingOffers=") + 10000);
assert.match(offerRender, /item\.status==="pending" \? offer\.status==="pending"/);
assert.match(offerRender, /offerSummaries\.get\(offer\.id\)\?\.verified_driver===true/);
assert.match(offerRender, /offerSummaries\.get\(offer\.id\)\?\.dispatch_ready===true/);
assert.match(app, /db\.rpc\("customer_accept_driver_offer",\{p_offer_id:offer\.id\}\)/);
assert.match(app, /This booking or offer has changed and can no longer be accepted from this screen/);
assert.match(app, /let acceptanceMustStayLocked=false/);
assert.match(app, /acceptanceMustStayLocked=true/);
assert.match(app, /accept\.textContent="Refresh bookings"/);
assert.match(app, /!acceptanceMustStayLocked/);

console.log("TIMOVO passenger offer dispatch-readiness contract passed.");


// Cancellation requests are not blindly re-enabled after an uncertain response.
// A fresh booking/trip load must determine whether the cancellation committed.
assert.match(app, /This action is locked until My bookings is refreshed and the trip status is checked/);
assert.match(app, /This action is locked until My bookings is refreshed and the booking status is checked/);
assert.match(app, /cancelAssigned\.disabled=true;cancelAssigned\.textContent="Refresh bookings"/);
assert.match(app, /cancel\.disabled=true;cancel\.textContent="Refresh bookings"/);
assert.match(app, /Cancellation could not be confirmed\. This action is locked until active trips are refreshed/);
assert.match(app, /cancelTrip\.disabled=true/);
assert.match(app, /customer_cancel_assigned_booking/);
assert.match(app, /customer_cancel_pending_booking/);
assert.match(app, /driver_cancel_assigned_booking/);


// Driver fare-offer submission must not be retried from a stale card when the
// network outcome is uncertain; a fresh request list is required first.
assert.match(app, /let offerOutcomeUncertain=false/);
assert.match(app, /This action is locked until your requests are refreshed and the offer status is checked/);
assert.match(app, /send\.disabled=true;\s*send\.textContent="Refresh requests"/);
assert.match(app, /if\(isCurrent\(\)&&!offerOutcomeUncertain\)/);
assert.match(app, /driver_submit_fare_offer_with_quote/);
assert.match(app, /p_quote_id: quote\.quoteId/);


// Online availability requires a currently approved vehicle in a cleared
// matching service mode and city. Going offline remains unrestricted.
assert.match(availabilityMigration, /new\.is_available is true and old\.is_available is distinct from true/);
assert.match(availabilityMigration, /public\.vehicle_has_current_documents\(v\.id\)/);
assert.match(availabilityMigration, /'car_ride'/);
assert.match(availabilityMigration, /'motorcycle_parcel'/);
assert.match(availabilityMigration, /private\.timovo_service_area_dispatch_approved\(/);
assert.match(availabilityMigration, /before update of is_available on public\.drivers/i);
assert.match(operatingAreaGate, /new\.is_available is true/);
assert.match(operatingAreaGate, /new\.operating_city is distinct from old\.operating_city/);
assert.match(operatingAreaGate, /new\.operating_state is distinct from old\.operating_state/);
assert.match(operatingAreaGate, /before update of is_available, operating_city, operating_state on public\.drivers/i);
assert.match(operatingAreaGate, /private\.timovo_service_area_dispatch_approved\([\s\S]*?\x27car_ride\x27[\s\S]*?\x27motorcycle_parcel\x27/);

// Driver-facing booking notifications must preserve TIMOVO's driver-set-fare model.
assert.match(dispatchNotificationMigration, /review the journey and set your fare/i);
assert.doesNotMatch(dispatchNotificationMigration, /send a fare offer/i);

// Quote issuance is short-lived and bound to the authenticated driver,
// pending booking, approved vehicle, current documents and fresh presence.
// Final offer submission rechecks these conditions in its database RPC.
assert.match(carQuote, /timovo_validate_active_session/);
assert.match(carQuote, /booking\.status !== "pending" \|\| booking\.driver_id !== null/);
assert.match(carQuote, /vehicle_has_current_documents/);
assert.match(carQuote, /driver_has_current_license/);
assert.match(carQuote, /Date\.now\(\) - Date\.parse\(presence\.updated_at\) > 90000/);
assert.match(carQuote, /now\.getTime\(\) \+ 5 \* 60 \* 1000/);
assert.match(carQuote, /fairfare_store_quote/);
assert.match(motorcycleQuote, /timovo_validate_active_session/);
assert.match(motorcycleQuote, /booking\.status!=="pending"\|\|booking\.driver_id!==null/);
assert.match(motorcycleQuote, /vehicle_has_current_documents/);
assert.match(motorcycleQuote, /driver_has_current_license/);
assert.match(motorcycleQuote, /Date\.now\(\)-Date\.parse\(presence\.updated_at\)>90000/);
assert.match(motorcycleQuote, /fairfare_store_quote/);


// Driver presence must not refresh server-side presence using an old, invalid,
// out-of-range or low-accuracy browser GPS fix.
assert.match(app, /const fixTimestamp=Number\(position\.timestamp\)/);
assert.match(app, /fixAgeMs>90000\|\|fixAgeMs< -30000/);
assert.match(app, /accuracyMeters>250/);
assert.match(app, /coordinatesValid/);
assert.match(app, /GPS fix is too old or imprecise to share safely/);

 
// Availability must remain locked after an uncertain RPC/network outcome.
// A fresh dashboard load is required before another online/offline transition.
assert.match(app, /let availabilityOutcomeUncertain=false/);
assert.match(app, /availabilityOutcomeUncertain=true/);
assert.match(app, /This control is locked until your driver dashboard is refreshed/);
assert.match(app, /button\.disabled=true;button\.textContent="Refresh driver dashboard"/);
assert.match(app, /!availabilityOutcomeUncertain/);


// Stale online-presence rows are retained only briefly after they cease to be dispatch-eligible.

const stalePresenceCleanup = fs.readFileSync(new URL("supabase/migrations/20261230220000_cleanup_stale_driver_presence.sql", root), "utf8");
assert.match(stalePresenceCleanup, /create or replace function private\.cleanup_stale_driver_presence\(\)/i);
assert.match(stalePresenceCleanup, /updated_at < pg_catalog\.clock_timestamp\(\) - interval '10 minutes'/);
assert.match(stalePresenceCleanup, /revoke all on function private\.cleanup_stale_driver_presence\(\) from authenticated/i);
assert.match(stalePresenceCleanup, /timovo-clean-stale-driver-presence/);
assert.match(stalePresenceCleanup, /'\*\/5 \* \* \* \*'/);


// Cross-device session takeover and client-side revoked-session detection.

const sessionMigration = fs.readFileSync(new URL("supabase/migrations/20261230140000_require_active_session_for_route_quota.sql", root), "utf8");
// Login takeover revokes other sessions; the newly authenticated driver is
// forced offline so a recently-written old-device GPS row cannot stay dispatchable.
assert.match(app, /db\.auth\.signOut\(\{scope:"others"\}\)/);
assert.match(app, /await refreshAccount\(data\.user,true\)/);
assert.match(app, /newLogin&&role==="driver"&&driver\?\.verification_status==="approved"/);
assert.match(app, /db\.rpc\("driver_set_availability",\{p_available:false\}\)/);
assert.match(app, /timovoCheckCurrentSession/);
assert.match(app, /db\.rpc\("timovo_validate_active_session"\)/);
assert.match(app, /active!==false/);
assert.match(app, /afterToken!==beforeToken/);
assert.match(sessionMigration, /private\.timovo_session_is_active\(\)/);
