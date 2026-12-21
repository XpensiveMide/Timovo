from pathlib import Path
import re

sql = Path("supabase/migrations/20261221000400_passenger_rewards_disabled_foundation.sql").read_text()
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
for label, ok in checks.items():
    print(("PASS" if ok else "FAIL") + ": " + label)
if not all(checks.values()):
    raise SystemExit(1)
