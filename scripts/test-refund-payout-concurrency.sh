#!/usr/bin/env bash
set -euo pipefail

DB=(psql -h localhost -U postgres -d timovo_test -v ON_ERROR_STOP=1)
WORKDIR="$(mktemp -d)"
holder_pid=""
contender_pid=""
cleanup() {
  if [[ -n "$contender_pid" ]]; then kill "$contender_pid" 2>/dev/null || true; fi
  if [[ -n "$holder_pid" ]]; then kill "$holder_pid" 2>/dev/null || true; fi
  rm -rf "$WORKDIR"
}
trap cleanup EXIT

"${DB[@]}" -f supabase/tests/refund_payout_concurrency_test.sql

# Session A owns the booking lock while it creates the refund request.
"${DB[@]}" >"$WORKDIR/holder.log" 2>&1 <<'SQL' &
BEGIN;
SELECT id FROM public.timovo_refund_payout_race_booking WHERE id=1 FOR UPDATE;
SELECT pg_sleep(3);
INSERT INTO public.timovo_refund_payout_race_request VALUES(1,'requested');
COMMIT;
SQL
holder_pid=$!

# Do not start the contender until Session A is demonstrably holding the lock.
ready=0
for _ in $(seq 1 80); do
  active=$("${DB[@]}" -Atc "SELECT count(*) FROM pg_stat_activity WHERE datname='timovo_test' AND pid <> pg_backend_pid() AND state='active' AND query LIKE '%pg_sleep(3)%'")
  if [[ "$active" == "1" ]]; then ready=1; break; fi
  sleep 0.1
done
if [[ "$ready" != "1" ]]; then
  cat "$WORKDIR/holder.log"
  echo "Refund transaction did not enter its lock-holding phase." >&2
  exit 1
fi

# Session B requests the same booking lock and must block until Session A commits.
"${DB[@]}" >"$WORKDIR/contender.log" 2>&1 <<'SQL' &
BEGIN;
SELECT id FROM public.timovo_refund_payout_race_booking WHERE id=1 FOR UPDATE;
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM public.timovo_refund_payout_race_request
    WHERE booking_id=1 AND status='requested'
  ) THEN
    RAISE EXCEPTION 'Payout eligibility read did not observe the committed refund request';
  END IF;
END;
$$;
COMMIT;
SQL
contender_pid=$!

blocked=0
for _ in $(seq 1 80); do
  waiting=$("${DB[@]}" -Atc "SELECT count(*) FROM pg_stat_activity WHERE datname='timovo_test' AND pid <> pg_backend_pid() AND wait_event_type='Lock' AND query LIKE '%timovo_refund_payout_race_booking%'")
  if [[ "$waiting" == "1" ]]; then blocked=1; break; fi
  sleep 0.1
done
if [[ "$blocked" != "1" ]]; then
  cat "$WORKDIR/holder.log" "$WORKDIR/contender.log"
  echo "Contending transaction did not visibly wait on the booking lock." >&2
  exit 1
fi

wait "$holder_pid"
holder_pid=""
wait "$contender_pid"
contender_pid=""
grep -q 'DO' "$WORKDIR/contender.log" || {
  cat "$WORKDIR/contender.log"
  echo "Payout eligibility read did not observe the committed refund request." >&2
  exit 1
}
echo "PASS: concurrent booking lock serialized the refund insert before the subsequent eligibility read."
