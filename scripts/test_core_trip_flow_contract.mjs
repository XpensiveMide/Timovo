import fs from "node:fs";
import assert from "node:assert/strict";

const root = new URL("../", import.meta.url);
const html = fs.readFileSync(new URL("index.html", root), "utf8");
const migrations = new URL("supabase/migrations/", root);
const names = fs.readdirSync(migrations);
const read = name => fs.readFileSync(new URL(name, migrations), "utf8");

// Passenger booking history and offer acceptance remain account-scoped and
// use the database RPC as the assignment authority.
assert.match(html, /\.eq\("customer_id",currentUser\.id\)/);
assert.match(html, /db\.rpc\("customer_accept_driver_offer",\{p_offer_id:offer\.id\}\)/);
assert.match(html, /isBookingActionCurrent\(\)/);
assert.match(html, /assignmentConfirmed=true/);
assert.match(html, /Refresh My bookings to load the latest trip details/);

// Drivers cannot go online unless approval, identity, licence, vehicle and
// active operating-area checks are all satisfied.
assert.match(html, /driver_set_availability/);
assert.match(html, /driver\.verification_status === "approved"/);
assert.match(html, /approvedVehicleCount > 0/);
assert.match(html, /hasApprovedIdentity/);
assert.match(html, /hasCurrentLicense/);
assert.match(html, /hasOperatingLocation/);

// Both trip participants use the same booking-scoped chat. Message sending
// reconciles uncertain network outcomes and realtime has a polling fallback.
assert.match(html, /db\.from\("trip_messages"\)\.select\("id,sender_id,body,created_at"\)/);
assert.match(html, /\.eq\("booking_id",bookingId\)/);
assert.match(html, /\.eq\("sender_id",chatUserId\)/);
assert.match(html, /db\.from\("trip_messages"\)\.insert\(\{booking_id:bookingId,sender_id:chatUserId,body\}\)/);
assert.match(html, /matchingMessageBaselineKnown/);
assert.match(html, /postgres_changes/);
assert.match(html, /},20000\)/);
assert.match(html, /isChatCurrent\(\)/);

// Keep the authenticated message insert privilege paired with RLS, and
// prevent clients from invoking the notification trigger helper directly.
const messageGrant = read("20261214210000_restore_authenticated_trip_message_insert_privilege.sql");
const notification = read("20261214220000_restrict_trip_message_notification_trigger_function.sql");
assert.match(messageGrant, /GRANT INSERT ON TABLE public\.trip_messages TO authenticated/i);
assert.match(notification, /REVOKE ALL ON FUNCTION public\.notify_trip_message\(\) FROM PUBLIC, anon, authenticated/i);

// FairFare is required at the driver offer boundary; the old untrusted
// client-supplied minimum-fare path remains closed.
const fareGate = read("20261223021500_require_fairfare_quote_for_driver_offers.sql");
assert.match(fareGate, /A server-issued FairFare quote is required/i);
assert.match(fareGate, /revoke all on function public\.driver_submit_fare_offer/i);

console.log("TIMOVO passenger booking, driver availability, FairFare and two-way trip chat contracts passed.");
