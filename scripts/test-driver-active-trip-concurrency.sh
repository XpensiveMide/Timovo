#!/usr/bin/env bash
set -euo pipefail
export PGPASSWORD=postgres
DB=(psql -h localhost -U postgres -d timovo_active_trip_test -v ON_ERROR_STOP=1)
WORKDIR="$(mktemp -d)"
holder_pid=""
cleanup() {
  if [[ -n "$holder_pid" ]]; then kill "$holder_pid" 2>/dev/null || true; fi
  rm -rf "$WORKDIR"
}
trap cleanup EXIT

"${DB[@]}" -f supabase/tests/driver_active_trip_concurrency_setup.sql
"${DB[@]}" -f supabase/migrations/20261214140000_enforce_one_active_trip_per_driver.sql

# Session A claims the driver's active-trip slot but holds the transaction.
"${DB[@]}" >"$WORKDIR/holder.log" 2>&1 <<'SQL' &
BEGIN;
UPDATE public.bookings
SET driver_id='11111111-1111-4111-8111-111111111111', status='accepted'
WHERE id='20000000-0000-4000-8000-000000000001';
SELECT pg_sleep(3);
COMMIT;
SQL
holder_pid=$!

ready=0
for _ in $(seq 1 80); do
  active=$("${DB[@]}" -Atc "SELECT count(*) FROM pg_stat_activity WHERE datname='timovo_test' AND pid <> pg_backend_pid() AND state='active' AND query LIKE '%pg_sleep(3)%'")
  if [[ "$active" == "1" ]]; then ready=1; break; fi
  sleep 0.1
done
if [[ "$ready" != "1" ]]; then
  cat "$WORKDIR/holder.log"
  echo "First trip transaction did not enter its lock-holding phase." >&2
  exit 1
fi

# Session B tries to claim the same driver for another booking. It must wait
# for A, then fail on the actual partial unique index after A commits.
set +e
"${DB[@]}" >"$WORKDIR/contender.log" 2>&1 <<'SQL'
UPDATE public.bookings
SET driver_id='11111111-1111-4111-8111-111111111111', status='accepted'
WHERE id='20000000-0000-4000-8000-000000000002';
SQL
contender_status=$?
set -e
wait "$holder_pid"
holder_pid=""

if [[ "$contender_status" -eq 0 ]]; then
  cat "$WORKDIR/contender.log"
  echo "Two simultaneous bookings were accepted for one driver." >&2
  exit 1
fi
grep -q 'bookings_one_active_trip_per_driver_idx' "$WORKDIR/contender.log" || {
  cat "$WORKDIR/contender.log"
  echo "Second trip failed for a reason other than the active-trip unique index." >&2
  exit 1
}

"${DB[@]}" -Atc "SELECT CASE WHEN count(*)=1 THEN 'PASS' ELSE 'FAIL' END FROM public.bookings WHERE driver_id='11111111-1111-4111-8111-111111111111' AND status IN ('accepted','arrived','in_progress')" | grep -qx PASS
echo "PASS: concurrent trip claims serialize; the real partial unique index permits only one active trip per driver."
