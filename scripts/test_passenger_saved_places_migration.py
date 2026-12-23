from pathlib import Path
import re

sql = Path("supabase/migrations/20261223190000_passenger_saved_places.sql").read_text()
checks = {
    "owner foreign key": r"user_id uuid not null references auth\.users\(id\) on delete cascade",
    "row level security": r"alter table public\.passenger_saved_places enable row level security",
    "owner-scoped select": r"for select to authenticated using \(user_id = \(select auth\.uid\(\)\)\)",
    "owner-scoped insert": r"for insert to authenticated with check \(user_id = \(select auth\.uid\(\)\)\)",
    "owner-scoped update": r"for update to authenticated using \(user_id = \(select auth\.uid\(\)\)\)",
    "owner-scoped delete": r"for delete to authenticated using \(user_id = \(select auth\.uid\(\)\)\)",
    "anonymous access revoked": r"revoke all on public\.passenger_saved_places from anon",
    "passenger role required": r"p\.role = 'customer'",
    "serialized per-user cap": r"pg_advisory_xact_lock\(hashtextextended\(new\.user_id::text, 0\)\)",
    "ten-place limit": r"if place_count >= 10 then",
    "trigger on insert/update": r"before insert or update on public\.passenger_saved_places",
    "trigger function execute revoked": r"revoke all on function public\.timovo_limit_saved_places\(\) from public, anon, authenticated",
    "transactional migration": r"\bbegin;[\s\S]*\bcommit;",
}
for label, pattern in checks.items():
    assert re.search(pattern, sql, re.I), f"Missing migration safeguard: {label}"
assert sql.count("create policy passenger_saved_places_") == 4
print("Passenger saved places migration security contract passed.")
