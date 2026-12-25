from pathlib import Path
import re

sql = Path("supabase/migrations/20261221120729_passenger_rewards_disabled_foundation.sql").read_text()
checks = {
    "program is constrained off": "enabled boolean not null default false check (enabled = false)" in sql,
    "program seed is disabled": "values (1, false, 'POINTS')" in sql,
    "passenger account references auth users": "passenger_id uuid primary key references auth.users(id) on delete restrict" in sql,
    "ledger idempotency is unique": "idempotency_key text not null unique" in sql,
    "ledger references bookings": "booking_id uuid references public.bookings(id) on delete restrict" in sql,
    "ledger is append only": "before update or delete on public.passenger_rewards_ledger" in sql,
    "RLS enabled on all three tables": sql.count("enable row level security") == 3,
    "browser roles receive no writes": "grant select on public.passenger_rewards_accounts to authenticated" in sql and "grant select on public.passenger_rewards_ledger to authenticated" in sql,
    "own-row policies require active session": sql.count("private.timovo_session_is_active()") == 2,
    "no award RPC or trigger is introduced": not re.search(r"create\s+(?:or replace\s+)?function\s+public\.", sql, re.I) and "after update" not in sql.lower(),
}

refund = Path("supabase/migrations/20261221122148_paystack_refund_reconciliation_snapshot_history.sql").read_text()
refund_baseline = Path("supabase/migrations/202612100014_paystack_refund_reconciliation.sql").read_text()
ledger_hardening = Path("supabase/migrations/20261221121055_passenger_rewards_ledger_service_role_append_only.sql").read_text()
trip_award_index = Path("supabase/migrations/20261221121523_passenger_rewards_one_trip_award_per_booking.sql").read_text()
smoke = Path("supabase/tests/passenger_rewards_migration_smoke.sql").read_text()
observation_migration = Path("supabase/migrations/20261221131515_paystack_refund_observation_timestamp.sql").read_text()
checks.update({
    "refund snapshot history is private": "create table private.paystack_refund_reconciliation_snapshots" in refund,
    "refund snapshots are unique per observation timestamp": "unique (payment_attempt_id, provider_updated_at)" in refund and "rename column provider_updated_at to observed_at" in observation_migration and "rename constraint paystack_refund_snapshot_payment_timestamp_unique" in observation_migration and "paystack_refund_snapshot_payment_observation_unique" in observation_migration,
    "refund snapshot RLS and browser access are locked down": "enable row level security" in refund and "from public, anon, authenticated, service_role" in refund,
    "trusted reconciliation appends snapshots": "insert into private.paystack_refund_reconciliation_snapshots" in refund,
    "reconciliation RPC remains service-role-only": "revoke all on function public.reconcile_paystack_refund_totals" in refund_baseline and "to service_role" in refund_baseline,
    "service role cannot rewrite rewards ledger": "revoke update, delete, truncate" in ledger_hardening,
    "one trip-earned award per booking is enforced": "where entry_type = 'trip_earned'" in trip_award_index,
    "refund retry and stale/conflict cases are covered": all(term in smoke for term in ["Identical refund retry", "Stale refund snapshot", "Conflicting same-timestamp"]),
})

refund_retry = Path("supabase/migrations/20261221130027_allow_processed_refund_reconciliation_only.sql").read_text()
webhook = Path("supabase/functions/paystack-webhook/index.ts").read_text()
refund_edge = Path("supabase/functions/admin-submit-trip-refund/index.ts").read_text()
refund_helper = Path("supabase/functions/admin-submit-trip-refund/refund_submission_helpers.ts").read_text()
checks.update({
    "processed refunds can only be reclaimed for reconciliation": "v_request.status in ('processing','needs_attention','processed')" in refund_retry and "v_action := 'reconcile'" in refund_retry and "request_status" in refund_retry,
    "processed admin retries require Paystack to confirm processed status": 'claim.request_status === "processed"' in refund_edge and '!== "processed"' in refund_edge,
    "duplicate processed webhooks retry authoritative reconciliation": "processed: []," in webhook and '.neq("status", "processed")' in webhook and webhook.index("if (refundStatus === \"processed\") {") < webhook.index("reconcile_paystack_refund_totals") and "p_observed_at: providerTotals.observedAt" in webhook,
    "refund claim records original request status": 'request_status:"approved"|"processing"|"needs_attention"|"processed"' in refund_helper,
})

webhook_helpers = Path("supabase/functions/paystack-webhook/helpers.ts").read_text()
admin_helpers = Path("supabase/functions/admin-submit-trip-refund/refund_submission_helpers.ts").read_text()
webhook_index = Path("supabase/functions/paystack-webhook/index.ts").read_text()
admin_index = Path("supabase/functions/admin-submit-trip-refund/index.ts").read_text()
checks.update({
    "refund snapshot timestamps are observation-start times": "rename column provider_updated_at to observed_at" in observation_migration and "p_observed_at" in observation_migration,
    "refund reconciliation performs two identical complete scans": webhook_helpers.count("const first = await scan();") == 1 and "const second = await scan();" in webhook_helpers and "const first = await scan();" in admin_helpers and "const second = await scan();" in admin_helpers,
    "both Paystack callers pass observation timestamps": "p_observed_at: providerTotals.observedAt" in webhook_index and "p_observed_at: providerTotals.observedAt" in admin_index,
})

for label, ok in checks.items():
    print(("PASS" if ok else "FAIL") + ": " + label)
if not all(checks.values()):
    raise SystemExit(1)
