import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import path from 'node:path';

const migrationDir = path.resolve('supabase/migrations');
const files = [
  '20261223043500_reconcile_reversed_driver_transfers.sql',
  '20261223045500_driver_payout_transfer_initiation_claim.sql',
];
const sql = await Promise.all(files.map((file) => readFile(path.join(migrationDir, file), 'utf8')));
const [reconciliation, initiation] = sql;

for (const [name, source] of [['reconciliation', reconciliation], ['initiation', initiation]]) {
  assert.match(source, /create\s+or\s+replace\s+function\s+public\.record_paystack_driver_transfer_event/i,
    `${name} migration must define the shared Paystack transfer webhook RPC`);
  assert.match(source, /p_status\s+not\s+in\s*\([^)]*'rejected'/i,
    `${name} migration must preserve the rejected provider status`);
  assert.match(source, /p_status\s+in\s*\([^)]*'failed'\s*,\s*'rejected'/i,
    `${name} migration must retain rejection failure reasons`);
  assert.match(source, /p_status\s+in\s*\([^)]*'reversed'\s*,\s*'rejected'/i,
    `${name} migration must timestamp rejected terminal states`);
}

console.log('Shared payout webhook definitions preserve the rejected transfer state in either migration order.');

const cancellationFiles = [
  '20261223031000_capture_assigned_driver_cancellation_when_assignment_cleared.sql',
  '20261223031000_classify_assigned_trip_cancellation_actor.sql',
];
const cancellationSql = await Promise.all(cancellationFiles.map((file) => readFile(path.join(migrationDir, file), 'utf8')));
const [capture, classify] = cancellationSql;
for (const [name, source] of [['capture', capture], ['classify', classify]]) {
  assert.match(source, /add column if not exists cancelled_by_role/i,
    `${name} migration must establish the actor-role column before defining its trigger`);
  assert.match(source, /old\.driver_id is not null then/i,
    `${name} migration must retain the assigned driver when cancellation clears the current assignment`);
  assert.match(source, /new\.cancelled_by=old\.customer_id then 'passenger'/i,
    `${name} migration must classify passenger cancellations`);
  assert.match(source, /new\.cancelled_by=old\.driver_id then 'driver'/i,
    `${name} migration must classify driver cancellations`);
  assert.match(source, /else 'unknown'/i,
    `${name} migration must safely classify unknown cancellation actors`);
}
assert.equal(
  capture.slice(capture.indexOf('create or replace function'), capture.indexOf('revoke all on function')),
  classify.slice(classify.indexOf('create or replace function'), classify.indexOf('revoke all on function')),
  'Both same-version migrations must install the same cancellation review trigger definition',
);


const legacyNotification = await readFile(path.join(migrationDir, '20261215170000_notify_driver_offer_negotiation_changes.sql'), 'utf8');
const transactionalNotification = await readFile(path.join(migrationDir, '20261215170000_add_transactional_dispatch_offer_notifications.sql'), 'utf8');
assert.match(legacyNotification, /drop trigger if exists trg_notify_driver_offer_changes on public\.driver_offers/i,
  'The legacy offer notification trigger must be removed');
assert.doesNotMatch(legacyNotification, /create\s+trigger\s+trg_notify_driver_offer_changes/i,
  'The later legacy migration must not recreate duplicate notifications after cleanup');
assert.match(transactionalNotification, /create trigger trg_notify_dispatch_offer_events/i,
  'The transactional dispatch notification trigger must remain enabled as the single source of truth');
