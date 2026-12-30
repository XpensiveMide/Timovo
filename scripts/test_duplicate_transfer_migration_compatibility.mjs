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
