import fs from "node:fs";
import assert from "node:assert/strict";

const root=new URL("../",import.meta.url);
const migration=fs.readFileSync(new URL("supabase/migrations/20261226010000_evidence_backed_service_area_compliance.sql",root),"utf8");
const storageMigration=fs.readFileSync(new URL("supabase/migrations/20261226020000_private_compliance_evidence_storage.sql",root),"utf8");
const dispatchMigration=fs.readFileSync(new URL("supabase/migrations/20261226030000_recheck_compliance_at_online_and_trip_start.sql",root),"utf8");
const parcelPinMigration=fs.readFileSync(new URL("supabase/migrations/20261226040000_qualify_parcel_pin_random_bytes.sql",root),"utf8");
const parcelPhoneMigration=fs.readFileSync(new URL("supabase/migrations/20261226050000_fix_nigerian_parcel_recipient_phone_regex.sql",root),"utf8");
const html=fs.readFileSync(new URL("index.html",root),"utf8");
const snapshot=fs.readFileSync(new URL("supabase/migrations/20261223044810_timovo_launch_readiness_snapshot.sql",root),"utf8");

assert.match(migration,/service_area_compliance_events/);
assert.match(migration,/before update or delete on public\.service_area_compliance_events/);
assert.match(migration,/issuer/);
assert.match(migration,/evidence_object_key/);
assert.match(migration,/effective_at/);
assert.match(migration,/expires_at/);
assert.match(migration,/v_expires>now\(\)/);
assert.match(migration,/pg_advisory_xact_lock/);
assert.match(migration,/aal2/);
assert.match(migration,/admin_users/);
assert.match(migration,/events_appended/);
assert.match(migration,/create or replace function private\.timovo_service_area_compliance_snapshot/);
assert.match(migration,/private\.timovo_compliance_check_is_current/);
assert.match(snapshot,/private\.timovo_service_area_compliance_snapshot/);

assert.match(storageMigration,/public=false/);
assert.match(storageMigration,/image\/heic/);
assert.match(storageMigration,/image\/heif/);
assert.match(storageMigration,/file_size_limit=10485760/);
assert.match(storageMigration,/TIMOVO compliance evidence restrict all access/);
assert.match(storageMigration,/bucket_id <> 'service-area-compliance-evidence'/);
assert.match(storageMigration,/TIMOVO compliance evidence immutable updates[\s\S]*bucket_id <> 'service-area-compliance-evidence'/);
assert.match(storageMigration,/timovo_compliance_evidence_admin_access/);
assert.match(storageMigration,/storage\.objects/);
assert.match(storageMigration,/private\.timovo_compliance_check_is_current\(v_check,p_city_id,p_service_mode,v_key\)/);

assert.match(dispatchMigration,/timovo_driver_has_compliant_online_service/);
assert.match(dispatchMigration,/lower\(btrim\(v\.vehicle_type\)\)='motorcycle'/);
assert.match(dispatchMigration,/timovo_guard_driver_online_compliance/);
assert.match(dispatchMigration,/timovo_guard_trip_start_service_area/);
assert.match(dispatchMigration,/old\.status='arrived' and new\.status='in_progress'/);

assert.match(parcelPinMigration,/extensions\.gen_random_bytes\(4\)/);
assert.match(parcelPinMigration,/set search_path=''/);
assert.ok(parcelPhoneMigration.includes("check (recipient_phone ~ '^(\\+234|0)[789][0-9]{9}$');"));

assert.match(html,/service-area-compliance-evidence/);
assert.match(html,/createSignedUrl\(objectKey,300\)/);
assert.match(html,/Open uploaded evidence for review/);
assert.match(html,/db\.storage\.from\("service-area-compliance-evidence"\)\.upload/);
assert.match(html,/file\.size>10485760/);
assert.match(html,/image\/heic/);
assert.match(html,/image\/heif/);

console.log("TIMOVO evidence-backed compliance and dispatch contract checks passed.");
