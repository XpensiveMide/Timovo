from pathlib import Path
from pglast import parse_sql

migration = Path("supabase/migrations/20261212000200_secure_trip_settlement_ledger.sql")
statements = parse_sql(migration.read_text(encoding="utf-8"))
if not statements:
    raise SystemExit("Financial ledger migration contains no SQL statements")
print(f"Parsed {len(statements)} top-level SQL statements from {migration}")
