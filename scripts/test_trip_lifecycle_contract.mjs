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
