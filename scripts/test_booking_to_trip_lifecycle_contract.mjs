import fs from "node:fs";
import assert from "node:assert/strict";

const root = new URL("../", import.meta.url);
const html = fs.readFileSync(new URL("index.html", root), "utf8");
const migrations = new URL("supabase/migrations/", root);
const read = name => fs.readFileSync(new URL(name, migrations), "utf8");

const approval = read("20261223150000_passenger_vehicle_approval_gate.sql");
const cancellation = read("20261214014500_harden_passenger_booking_cancellation_authorization.sql");
const expiry = read("20261214180000_add_automatic_expiry_for_unassigned_bookings.sql");
const expirySchedule = read("20261214190000_schedule_automatic_pending_booking_expiry.sql");
const oneActive = read("20261214140000_enforce_one_active_trip_per_driver.sql");
const assignmentLock = read("20261216061000_lock_accepted_booking_driver_vehicle_and_fare.sql");
const pickup = read("20261214060000_trip_pickup_verification_pin.sql");
const reminders = read("20261223141000_scheduled_trip_participant_reminders.sql");
const reminderLock = read("20261223142000_lock_scheduled_trip_reminder_runs.sql");

// Existing exact-vehicle passenger approval gate remains fail-closed.
assert.match(approval, /values\s*\('passenger_vehicle_approval',false\)/i);
assert.match(approval, /old\.status = 'arrived' and new\.status = 'in_progress'/i);
assert.match(approval, /a\.booking_id = new\.id[\s\S]*a\.decision = 'approved'/i);

// Cancellation is passenger-only, reasoned, owner-scoped and status-limited.
for (const fn of ["customer_cancel_pending_booking", "customer_cancel_assigned_booking"]) {
  const start = cancellation.indexOf(`FUNCTION public.${fn}`);
  assert.notEqual(start, -1, `${fn} exists`);
  const body = cancellation.slice(start, cancellation.indexOf("$function$;", start));
  assert.match(body, /auth\.uid\(\)/);
  assert.match(body, /p\.role='customer'/);
  assert.match(body, /v_booking\.customer_id IS DISTINCT FROM v_customer_id/);
  assert.match(body, /char_length\(v_reason\)<5/);
  assert.match(body, /char_length\(v_reason\)>300/);
  assert.match(body, /FOR UPDATE/);
}
assert.match(cancellation, /v_booking\.status<>'pending' OR v_booking\.driver_id IS NOT NULL/);
assert.match(cancellation, /v_booking\.driver_id IS NULL OR v_booking\.status NOT IN \('accepted','arrived'\)/);

// Expiry only touches unassigned pending bookings, with distinct immediate
// and scheduled deadlines, bounded batches and SKIP LOCKED concurrency.
assert.match(expiry, /b\.status = 'pending'/);
assert.match(expiry, /b\.driver_id is null/);
assert.match(expiry, /b\.created_at <= pg_catalog\.now\(\) - interval '30 minutes'/);
assert.match(expiry, /b\.scheduled_at <= pg_catalog\.now\(\)/);
assert.match(expiry, /for update skip locked/i);
assert.match(expiry, /limit 200/i);
assert.match(expiry, /status = 'rejected'[\s\S]*status = 'pending'/i);
assert.match(expirySchedule, /timovo-expire-unassigned-pending-bookings/);
assert.match(expirySchedule, /'\* \* \* \* \*'/);

// One active trip per driver is a database uniqueness rule, not a UI promise.
assert.match(oneActive, /create unique index/i);
assert.match(oneActive, /where driver_id is not null[\s\S]*status in \('accepted','arrived','in_progress'\)/i);

// Accepted driver, vehicle and agreed fare cannot be silently swapped.
assert.match(assignmentLock, /new\.driver_id is distinct from old\.driver_id/);
assert.match(assignmentLock, /new\.vehicle_id is distinct from old\.vehicle_id/);
assert.match(assignmentLock, /new\.agreed_fare is distinct from old\.agreed_fare/);

// Pickup PIN is booking/participant scoped, one-use, rate limited and expires
// from private storage when the booking is completed or cancelled.
assert.match(pickup, /private\.timovo_booking_pickup_codes/);
assert.match(pickup, /b\.customer_id = v_user/);
assert.match(pickup, /c\.driver_id = b\.driver_id/);
assert.match(pickup, /v_attempts := least\(5, v_pickup\.attempt_count \+ 1\)/);
assert.match(pickup, /v_attempts >= 5 then pg_catalog\.now\(\) \+ interval '15 minutes'/);
assert.match(pickup, /verified_at is not null/);
assert.match(pickup, /delete from private\.timovo_booking_pickup_codes where booking_id = new\.id/);

// Scheduled reminders go to both assigned participants and overlapping
// invocations are serialized; they never dispatch or mutate trip status.
assert.match(reminders, /scheduled_passenger_reminder_/);
assert.match(reminders, /scheduled_driver_reminder_/);
assert.match(reminders, /b\.status IN \('accepted','arrived'\)/);
assert.match(reminderLock, /pg_try_advisory_xact_lock/);
assert.match(reminderLock, /timovo-scheduled-booking-participant-reminders/);
assert.match(html, /driver_update_trip_status/);

console.log("TIMOVO booking-to-trip lifecycle safety contract passed.");
