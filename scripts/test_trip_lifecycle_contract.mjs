import fs from "node:fs";
import assert from "node:assert/strict";

const root = new URL("../", import.meta.url);
const html = fs.readFileSync(new URL("index.html", root), "utf8");
const migration = fs.readFileSync(
  new URL("supabase/migrations/20261214060000_trip_pickup_verification_pin.sql", root),
  "utf8"
);

// Passenger-side PIN release is limited to the assigned, approved driver and
// exact approved vehicle after the driver marks arrival.
assert.match(html, /const assignedActiveBookings=data\.filter\(item=>item\.driver_id&&\["accepted","arrived","in_progress"\]\.includes\(item\.status\)\)/);
assert.match(html, /item\.status==="arrived"&&!identity\.error&&identity\.data\?\.verified===true&&identity\.data\?\.vehicle_verified===true/);
assert.match(html, /db\.rpc\("customer_get_pickup_code",\{p_booking_id:item\.id\}\)/);
assert.match(html, /YOUR TIMOVO PICKUP CODE/);
assert.match(html, /Pickup code temporarily withheld/);

// Driver UI requires an explicit arrival action, verifies the six-digit code
// before starting, and requires a deliberate completion confirmation.
assert.match(html, /Only mark yourself as arrived when you are physically at the passenger's agreed pickup point/);
assert.match(html, /Ask the passenger for the six-digit TIMOVO pickup code/);
assert.match(html, /if\(!\/\^\\d\{6\}\$\//);
assert.match(html, /type COMPLETE only if the passenger has safely reached the agreed destination/);
assert.match(html, /p_booking_id: trip\.id, p_next_status: next, p_pickup_code: pickupCode/);
assert.match(html, /if \(!updateError && updateData\?\.ok === false\)/);

// Both passenger and driver workspaces reload the authoritative booking state
// after actions rather than treating a local UI change as a completed trip.
assert.match(html, /await loadDriverActiveTrips\(\)/);
assert.match(html, /await loadBookings\(\)/);

// Database implementation must enforce the state machine and PIN security.
assert.match(migration, /status in \('completed','cancelled'\).*?delete from private\.timovo_booking_pickup_codes/is);
assert.match(migration, /p_next_status = 'arrived' and v_booking\.status <> 'accepted'/);
assert.match(migration, /p_next_status = 'in_progress' and v_booking\.status <> 'arrived'/);
assert.match(migration, /p_next_status = 'completed' and v_booking\.status <> 'in_progress'/);
assert.match(migration, /when v_attempts >= 5 then pg_catalog\.now\(\) \+ interval '15 minutes'/);
assert.match(migration, /v_pickup\.verified_at is not null/);
assert.match(migration, /public\.driver_has_current_license\(v_driver_id\)/);
assert.match(migration, /public\.vehicle_has_current_documents\(v\.id\)/);

console.log("TIMOVO passenger PIN release, driver pickup verification, completion confirmation, state transitions and refresh contracts passed.");

// Passenger acceptance must call the transactional RPC with the selected offer;
// the UI must not assign a driver merely by changing local booking state.
assert.match(html, /Accept this driver and fare/);
assert.match(html, /db\.rpc\("customer_accept_driver_offer",\{p_offer_id:offer\.id\}\)/);
assert.match(html, /assignmentConfirmed=true/);
assert.match(html, /Driver assigned successfully\. Your booking is now confirmed with this driver\./);

// Drivers submit their own quoted fare through the quote-enforced RPC.
// Passenger acceptance remains the only path that selects and assigns a driver.
assert.match(html, /db\.rpc\("driver_submit_fare_offer_with_quote",\s*\{/);
assert.match(html, /p_offered_fare:\s*amount/);
assert.match(html, /Sending this offer does not assign the trip/);
assert.match(html, /Assignment happens only after passenger acceptance/);

// Dispatch remains fail-closed until each city/service combination has
// verified compliance evidence. Do not weaken this gate to make demo trips work.
const offerMigration = fs.readFileSync(
  new URL("supabase/migrations/20261223015100_fairfare_quote_enforced_offer_rpc.sql", root),
  "utf8"
);
const complianceMigration = fs.readFileSync(
  new URL("supabase/migrations/20261223050128_enforce_city_service_compliance_at_dispatch.sql", root),
  "utf8"
);
assert.match(offerMigration, /private\.fairfare_quotes/);
assert.match(offerMigration, /v_quote\.consumed_at is not null or v_quote\.expires_at <= pg_catalog\.now\(\)/);
assert.match(offerMigration, /public\.vehicle_has_current_documents\(v\.id\)/);
assert.match(complianceMigration, /private\.timovo_service_area_dispatch_approved/);
assert.match(complianceMigration, /verified evidence/);
assert.match(complianceMigration, /before insert on public\.driver_offers/);
assert.match(complianceMigration, /before update of driver_id,vehicle_id,status on public\.bookings/);


// Passenger booking submission must fail closed on role, area and input checks.
// The form is not allowed to create a booking for a driver/admin or inactive city.
const bookingStart = html.indexOf('document.getElementById("bookingForm").addEventListener("submit"');
assert.notEqual(bookingStart, -1, "Passenger booking form submit handler exists");
const bookingEnd = html.indexOf('let latestNotificationsLoad', bookingStart);
assert.ok(bookingEnd > bookingStart, "Passenger booking handler has a bounded source section");
const bookingHandler = html.slice(bookingStart, bookingEnd);
assert.match(bookingHandler, /if\(bookingSubmissionInProgress\)return/);
assert.match(bookingHandler, /window\.timovoAccountRole!=="passenger"/);
assert.match(bookingHandler, /if\(!currentUser\)/);
assert.match(bookingHandler, /!selectedArea\|\|!selectedArea\.is_active/);
assert.match(bookingHandler, /normalizedPickup===normalizedDestination/);
assert.match(bookingHandler, /\^\(\?:\\\+\?234\|0\)\[789\]\\d\{9\}\$/);
assert.match(bookingHandler, /const isBookingSessionCurrent=\(\)=>currentUser\?\.id===bookingUserId&&window\.timovoAccountRole===bookingRole&&bookingRole==="passenger"/);
assert.match(bookingHandler, /if\(!isBookingSessionCurrent\(\)\)return/);
assert.match(bookingHandler, /Your request will not dispatch a driver automatically/);
assert.match(bookingHandler, /if\(profileError\)[\s\S]*?return;[\s\S]*?db\.from\("bookings"\)\.insert\(booking\)/);
assert.match(bookingHandler, /db\.rpc\("customer_create_motorcycle_parcel_booking"/);
assert.match(bookingHandler, /For a protected motorcycle parcel request, add both pickup and destination map pins/);
assert.match(bookingHandler, /refresh My bookings before trying again to avoid creating a duplicate request/i);

// Passenger acceptance is serialized at the booking and driver rows. The
// selected offer, current driver/vehicle eligibility and quote are rechecked
// inside the RPC; acceptance must not rely on stale UI state.
const acceptanceMigration = fs.readFileSync(
  new URL("supabase/migrations/20261216043026_strict_driver_quote_acceptance_and_notifications.sql", root),
  "utf8"
);
const acceptanceStart = acceptanceMigration.indexOf("create or replace function public.customer_accept_driver_offer");
const acceptanceEnd = acceptanceMigration.indexOf("$function$;", acceptanceStart);
assert.ok(acceptanceStart >= 0 && acceptanceEnd > acceptanceStart, "Passenger acceptance RPC exists");
const acceptanceRpc = acceptanceMigration.slice(acceptanceStart, acceptanceEnd);
const bookingLock = acceptanceRpc.indexOf("where id = v_booking_id for update");
const driverLock = acceptanceRpc.indexOf("from public.drivers where id = v_driver_id for update");
const offerLock = acceptanceRpc.indexOf("where id = p_offer_id and booking_id = v_booking_id and driver_id = v_driver_id");
const vehicleLock = acceptanceRpc.indexOf("for share;");
assert.ok(bookingLock >= 0 && driverLock > bookingLock && offerLock > driverLock && vehicleLock > offerLock,
  "Acceptance locks booking, then driver, then selected offer, then approved vehicle");
assert.match(acceptanceRpc, /v_booking\.status <> 'pending' or v_booking\.driver_id is not null/);
assert.match(acceptanceRpc, /v_driver\.is_available is distinct from true/);
assert.match(acceptanceRpc, /p\.updated_at >= pg_catalog\.now\(\) - interval '90 seconds'/);
assert.match(acceptanceRpc, /active_trip\.status in \('accepted','arrived','in_progress'\)/);
assert.match(acceptanceRpc, /public\.driver_has_current_license\(v_driver_id\)/);
assert.match(acceptanceRpc, /public\.vehicle_has_current_documents\(v\.id\)/);
assert.match(acceptanceRpc, /v_offer\.status <> 'pending'/);
assert.match(acceptanceRpc, /v_fare := v_offer\.offered_fare/);
assert.match(acceptanceRpc, /where booking_id = v_booking_id and status = 'pending'/);
assert.match(acceptanceRpc, /where driver_id = v_driver_id and id <> p_offer_id and status = 'pending'/);
assert.match(acceptanceRpc, /update public\.drivers set is_available = false where id = v_driver_id/);

// Offer submission takes the same booking -> driver lock order. This prevents
// a quote from being inserted against a booking while passenger acceptance
// is committing, and serializes simultaneous bookings competing for one driver.
const offerRpcStart = offerMigration.indexOf("create or replace function public.driver_submit_fare_offer_with_quote");
const offerRpcEnd = offerMigration.indexOf("$function$;", offerRpcStart);
const offerRpc = offerMigration.slice(offerRpcStart, offerRpcEnd);
const submitBookingLock = offerRpc.indexOf("where id = p_booking_id for update");
const submitDriverLock = offerRpc.indexOf("from public.drivers d where d.id = v_driver_id for update");
assert.ok(submitBookingLock >= 0 && submitDriverLock > submitBookingLock,
  "Driver offer submission locks booking before driver");
assert.match(offerRpc, /v_booking\.status <> 'pending' or v_booking\.driver_id is not null/);
assert.match(offerRpc, /v_driver\.is_available is distinct from true/);
assert.match(offerRpc, /v_quote\.consumed_at is not null or v_quote\.expires_at <= pg_catalog\.now\(\)/);
assert.match(offerRpc, /public\.vehicle_has_current_documents\(v\.id\)/);
assert.match(offerRpc, /where id = p_quote_id and consumed_at is null/);

// The database assignment trigger is the final dispatch compliance gate even
// if a client calls the acceptance RPC directly or its UI has stale data.
assert.match(complianceMigration, /create trigger timovo_guard_booking_assignment_service_area/);
assert.match(complianceMigration, /before update of driver_id,vehicle_id,status on public\.bookings/);
assert.match(complianceMigration, /old\.driver_id is null and new\.driver_id is not null/);

console.log("TIMOVO competing-offer serialization, stale-offer rejection, driver reservation and assignment compliance contracts passed.");
