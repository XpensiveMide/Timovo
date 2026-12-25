import fs from "node:fs";
import assert from "node:assert/strict";

const root=new URL("../",import.meta.url);
const html=fs.readFileSync(new URL("index.html",root),"utf8");
const versionMigration=fs.readFileSync(new URL("supabase/migrations/20261225210000_version_motorcycle_parcel_acceptance_policy.sql",root),"utf8");
const bookingMigration=fs.readFileSync(new URL("supabase/migrations/20261225220000_require_parcel_policy_version_at_booking.sql",root),"utf8");
const version="TIMOVO-EXPRESS-PARCEL-2026-12-25-v1";

// Existing records are labelled honestly; they are not backdated as having
// accepted the newly published policy.
assert.match(versionMigration,/restricted_items_policy_version text/);
assert.match(versionMigration,/restricted_items_acknowledged_at timestamptz/);
assert.match(versionMigration,/'legacy-unversioned'/);
assert.match(versionMigration,/alter column restricted_items_policy_version set not null/i);
assert.match(versionMigration,/alter column restricted_items_acknowledged_at set not null/i);

// The client must submit the exact version that the server enforces.
assert.ok(html.includes(version),"Passenger UI must display/use the current parcel policy version.");
assert.match(html,/p_policy_version\s*:\s*["']TIMOVO-EXPRESS-PARCEL-2026-12-25-v1["']/);
assert.match(html,/p_restricted_items_acknowledged\s*:/);

// Server rejects stale or missing versions and an absent restricted-items acknowledgement.
assert.match(bookingMigration,/p_policy_version is distinct from 'TIMOVO-EXPRESS-PARCEL-2026-12-25-v1'/);
assert.match(bookingMigration,/coalesce\(p_restricted_items_acknowledged,false\) is not true/);
assert.match(bookingMigration,/private\.timovo_session_is_active\(\)/);
assert.match(bookingMigration,/v_user is null/);

// Acknowledgement is recorded against the booking and authenticated customer.
assert.match(bookingMigration,/restricted_items_policy_version=p_policy_version/);
assert.match(bookingMigration,/restricted_items_acknowledged_at=now\(\)/);
assert.match(bookingMigration,/where booking_id=v_booking_id and customer_id=v_user/);
assert.match(bookingMigration,/if not found then[\s\S]*raise exception 'Parcel acceptance acknowledgement could not be recorded'/);

// The unversioned overload is closed; only authenticated users may call the
// versioned overload. The wrapper delegates to the legacy implementation only
// from inside this guarded transaction.
assert.match(bookingMigration,/revoke all on function public\.customer_create_motorcycle_parcel_booking\([\s\S]*?\) from public,anon,authenticated/i);
assert.match(bookingMigration,/revoke all on function public\.customer_create_motorcycle_parcel_booking\([\s\S]*?\) from public,anon/i);
assert.match(bookingMigration,/grant execute on function public\.customer_create_motorcycle_parcel_booking\([\s\S]*?\) to authenticated/i);

console.log("Motorcycle parcel policy version, explicit acknowledgement, legacy-RPC closure and booking audit checks passed.");
