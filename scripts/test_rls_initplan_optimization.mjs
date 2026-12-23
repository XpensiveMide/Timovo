import fs from "node:fs";
import assert from "node:assert/strict";

const root = new URL("../", import.meta.url);
const migration = fs.readdirSync(new URL("supabase/migrations/", root))
  .find(name => name.endsWith("_optimize_auth_rls_initplans.sql"));
assert.ok(migration, "Missing RLS initplan optimization migration");
const sql = fs.readFileSync(new URL(`supabase/migrations/${migration}`, root), "utf8");

const expected = [
  "driver_reads_own_cancellation_compensation",
  "admin_reads_payout_ledger",
  "driver_reads_own_payout_ledger",
  "driver_reads_own_payout_recipient",
  "driver_reads_own_payout_transfers",
  "TIMOVO admins with MFA can read FairFare fuel history",
  "TIMOVO MFA admins can delete FairFare fuel prices",
  "TIMOVO MFA admins can insert FairFare fuel prices",
  "TIMOVO MFA admins can update FairFare fuel prices",
  "parcel_delivery_claims_admin_mfa_read",
  "parcel_delivery_claims_participant_read",
  "parcel_evidence_assigned_driver_insert",
  "parcel_evidence_participants_read"
];
for (const name of expected) {
  assert.ok(sql.includes(name), `Missing recreated policy: ${name}`);
}
assert.equal((sql.match(/create policy /gi) || []).length, 13, "Expected exactly 13 policy recreations");
assert.equal((sql.match(/drop policy if exists/gi) || []).length, 13, "Every recreated policy must be replaced transactionally");
assert.match(sql, /coalesce\(\(select auth\.jwt\(\) ->> 'aal'\), 'aal1'\) = 'aal2'/i);
assert.match(sql, /private\.timovo_session_is_active\(\)/);
assert.match(sql, /verified_by = \(select auth\.uid\(\)\)/);
assert.match(sql, /b\.service_type = 'express'/);
assert.match(sql, /b\.status = any \(array\['accepted','arrived','in_progress'\]::text\[\]\)/);
assert.match(sql, /not exists \(\s*select 1 from public\.admin_users/i);
assert.doesNotMatch(sql, /\bauth\.uid\(\)(?!\s*\))/i, "Use scalar subqueries for auth.uid calls");
assert.match(sql, /begin;[\s\S]*commit;/i);
console.log("TIMOVO RLS auth initplan optimization migration contract passed.");
