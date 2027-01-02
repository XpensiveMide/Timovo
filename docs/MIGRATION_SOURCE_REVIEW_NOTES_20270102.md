# TIMOVO Migration Source Review Notes — 2 January 2027

This is a review ledger for the 21 same-name migration pairs whose SQL tokens differ between the current branch source and the exact SQL preserved from the production migration registry. It supplements, and does not replace, `MIGRATION_FORWARD_REPLAY_MANIFEST_20270101.json`.

## Review 1 — scheduled trip participant reminders

**Migration:** `20261223141000_scheduled_trip_participant_reminders.sql`  
**Production source:** `docs/MIGRATION_PRODUCTION_SOURCE_ARCHIVE_20270101.txt`, archive entry `scheduled_trip_participant_reminders`  
**Review status:** SEMANTICALLY REVIEWED; DETERMINISM FOLLOW-UP OPEN  
**Production mutation:** none

### Findings

- The reminder function body is unchanged in substance: it selects assigned scheduled bookings in the 24-hour, 1-hour and 15-minute reminder windows, creates deduplicated passenger and driver notifications, and does not assign drivers or change trip state.
- The source difference is in the cron-job upsert block. The preserved production source selects the job ID using `ORDER BY jobid LIMIT 1`, stores it in a variable, then alters that job or schedules a new one when none exists.
- The branch source checks `EXISTS` and passes a scalar subquery with `LIMIT 1` to `cron.alter_job`, but has no `ORDER BY`. That makes the selected job nondeterministic if duplicate rows with the same job name ever exist.
- The reviewed production schema snapshot had exactly one job with this name. Therefore the missing ordering did not change which job was selected in that snapshot. This observation is not a guarantee that duplicates can never occur.
- Neither version cleans up duplicate jobs. The branch difference should not be described as a duplicate-job prevention mechanism.

### Decision

Do not rewrite the historical migration or copy the archived production SQL over the branch file. Keep the source pair in the manual-review record. If a forward-only corrective migration is later approved, it should deterministically select the canonical job, inspect/remove duplicate jobs safely, and be tested against zero, one and multiple existing rows in a disposable database before any release. No production migration is authorised by this note.

## Remaining source review

After documenting Reviews 1–3, 19 token-different pairs remain unreviewed for manual semantic/dependency review. Review 3 is documented but its product-intent decision remains open, so it is not counted as a resolved source pair. The 79 token-equivalent pairs are not thereby certified as semantically identical by PostgreSQL; the comparison is lexical normalization, not a PostgreSQL semantic parser. The 119 recovered historical SQL sources and 31 duplicate-version files remain baseline-present and excluded from individual forward replay.

## Current replay boundary

- The curated schema replay uses a read-only production schema/Storage snapshot restored into disposable local Supabase.
- It is not a from-zero replay of every historical migration.
- The latest run for the current PR head must pass before the current branch is considered replay-verified. Older successful runs recorded in the manifest apply only to their recorded commit SHAs.
- Production migration application remains unauthorized. Never replay the full branch migration directory or the historical source archive into production.


## Review 2 — Paystack refund aggregate reconciliation

**Production registry version:** `20261211045902_paystack_refund_reconciliation`  
**Branch migration:** `202612100014_paystack_refund_reconciliation.sql`  
**Follow-on branch migration:** `20261221131515_paystack_refund_observation_timestamp.sql`  
**Review status:** HISTORICAL SOURCE ORDER CONFIRMED; CURRENT-BASELINE REPLAY HAZARD DOCUMENTED  
**Production mutation:** none

### Findings

- The original production registry source and the corresponding historical branch migration define the fourth argument as `p_provider_updated_at`.
- The later migration `20261221131515_paystack_refund_observation_timestamp.sql` deliberately drops and recreates the same function signature with the renamed argument `p_observed_at`, while also changing the semantics from provider update time to TIMOVO's observation-start timestamp and inserting a reconciliation snapshot.
- Current production exposes the later `p_observed_at` function. The branch's older migration now correctly matches the original historical source, but that does **not** make it safe to replay by itself over a current-production schema baseline: PostgreSQL can reject `CREATE OR REPLACE FUNCTION` when the input parameter name differs for the same signature.
- The follow-on migration's explicit `DROP FUNCTION` then `CREATE FUNCTION` is the intentional historical transition. Do not remove it or rewrite either historical migration to collapse the two stages.
- The earlier note that the parameter-name correction alone made the migration safe against current production was too broad. It only restored fidelity to the original historical migration source.

### Decision

Preserve `p_provider_updated_at` in the original historical migration and preserve `p_observed_at` in the later forward migration. Keep both historical migrations excluded from independent replay against the current-production baseline unless the replay harness deliberately reconstructs the historical pre-transition state and applies the pair in order. If the migration is needed in a current-baseline replay, use a separately reviewed forward-only migration strategy; do not alter production history or drop/recreate the production function as a workaround.

## Review 3 — Osun selectable service-town source drift

**Production registry version:** `20261210124950_add_osun_towns`  
**Branch migration:** `202612100007_add_osun_towns.sql`  
**Review status:** DATA-VALUE DIFFERENCE IDENTIFIED; ADDITIVE RECONCILIATION REQUIRED  
**Production mutation:** none

### Findings

- The production registry source inserts `Ikire` and `Ile-Ife` as inactive Osun service-city rows.
- The branch source inserts `Ikirun` and `Ile-Ife` as inactive Osun service-city rows.
- The only data difference is `Ikire` versus `Ikirun`; both migrations use `ON CONFLICT (city, state, country) DO NOTHING`.
- This is not a harmless formatting difference. It changes which town is made selectable when the migration is applied to a clean schema.
- The archived production source is evidence that `Ikire` was the town in the production migration. It does not establish whether the later branch substitution to `Ikirun` was an intentional product decision or a correction to the original town list.

### Decision

Do not overwrite either historical migration and do not delete either town. Reconcile additively in a new forward-only migration after confirming the intended Osun service-town list: preserve the production `Ikire` row, add `Ikirun` as a separate inactive row if it is intended, and retain `Ile-Ife`. All remain inactive until service-area coverage, support and regulatory readiness are approved. This migration is not yet created because the exact product intent for the Ikire/Ikirun distinction has not been confirmed.
