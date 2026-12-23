import fs from 'node:fs';
import assert from 'node:assert/strict';
const sql=fs.readFileSync('supabase/migrations/20261223170000_advanced_platform_foundations.sql','utf8');
for (const key of ['trip_anomaly_detection','demand_heatmap','driver_incentives','women_for_women_matching','parcel_multi_stop','intercity_fares']) assert(sql.includes(`('${key}',false)`),`missing safe-off gate ${key}`);
for (const table of ['trip_anomaly_signals','driver_demand_cells','driver_incentive_campaigns','driver_incentive_entries','women_driver_matching_optins','passenger_matching_preferences','parcel_delivery_stops','intercity_fare_quotes']) {
 assert(sql.includes(`alter table private.${table} enable row level security`),`RLS missing: ${table}`);
 const revokeStatements=[...sql.matchAll(/revoke\\s+all\\s+on\\s+([^;]+);/gi)].map(m=>m[1].split(',').map(x=>x.trim()));
 assert(revokeStatements.some(group=>group.includes(`private.${table}`)),`browser privileges not revoked: ${table}`);
}
assert(sql.includes('request_count integer not null check(request_count >= 5)'),'demand heatmap k-anonymity threshold missing');
assert(sql.includes('self_attested_eligible boolean not null default false'),'women matching must require self-attestation');
assert(sql.includes('consented_at timestamptz not null'),'women matching must require consent');
assert(sql.includes('funded_kobo bigint not null default 0'),'incentives must track funding');
assert(sql.includes('total_fare_kobo bigint generated always as'),'intercity quote must total disclosed components');
assert(sql.includes('no automatic emergency dispatch'),'safety comments must forbid automatic emergency dispatch');
console.log('Advanced platform foundations: all safety, privacy, and safe-off assertions passed.');
