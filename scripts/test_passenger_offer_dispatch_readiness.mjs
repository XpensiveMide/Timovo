import fs from "node:fs";
import assert from "node:assert/strict";

const root = new URL("../", import.meta.url);
const migration = fs.readFileSync(new URL("supabase/migrations/20261230210000_require_dispatch_readiness_for_passenger_offer_summary.sql", root), "utf8");
const app = fs.readFileSync(new URL("index.html", root), "utf8");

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
