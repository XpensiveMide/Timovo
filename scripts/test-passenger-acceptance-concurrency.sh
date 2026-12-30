#!/usr/bin/env bash
set -euo pipefail
: "${TEST_DATABASE_URL:?TEST_DATABASE_URL is required}"
psql "$TEST_DATABASE_URL" -X -v ON_ERROR_STOP=1 -f supabase/tests/acceptance_rpc_concurrency_setup.sql
run_accept() {
  local offer_id="$1" customer_id="$2" output_file="$3"
  psql "$TEST_DATABASE_URL" -X -v ON_ERROR_STOP=1 -c \
    "SELECT set_config('request.jwt.claim.sub','${customer_id}',false); SELECT set_config('request.jwt.claim.session_id',CASE WHEN '${customer_id}'='90000000-0000-4000-8000-000000000002' THEN '88888888-8888-4888-8888-888888888888' ELSE '99999999-9999-4999-8999-999999999999' END,false); SELECT public.customer_accept_driver_offer('${offer_id}');" \
    >"$output_file" 2>&1
}
tmpdir="$(mktemp -d)"
trap 'rm -rf "$tmpdir"' EXIT
set +e
run_accept 20000000-0000-4000-8000-000000000007 90000000-0000-4000-8000-000000000001 "$tmpdir/first.log" &
first_pid=$!
sleep 0.2
run_accept 20000000-0000-4000-8000-000000000008 90000000-0000-4000-8000-000000000001 "$tmpdir/second.log" &
second_pid=$!
wait "$first_pid"; first_status=$?
wait "$second_pid"; second_status=$?
set -e
if { [ "$first_status" -eq 0 ] && [ "$second_status" -eq 0 ]; } || { [ "$first_status" -ne 0 ] && [ "$second_status" -ne 0 ]; }; then
  cat "$tmpdir/first.log" "$tmpdir/second.log"
  echo "Expected exactly one concurrent passenger acceptance to succeed" >&2
  exit 1
fi
psql "$TEST_DATABASE_URL" -X -v ON_ERROR_STOP=1 <<'SQL'
DO $$
BEGIN
 IF (SELECT status FROM public.bookings WHERE id='10000000-0000-4000-8000-000000000006') <> 'accepted' THEN
   RAISE EXCEPTION 'Concurrent acceptance did not leave the booking accepted';
 END IF;
 IF (SELECT count(*) FROM public.driver_offers WHERE booking_id='10000000-0000-4000-8000-000000000006' AND status='accepted') <> 1 THEN
   RAISE EXCEPTION 'Concurrent acceptance allowed more than one accepted offer';
 END IF;
 IF (SELECT count(*) FROM public.driver_offers WHERE booking_id='10000000-0000-4000-8000-000000000006' AND status='rejected') <> 1 THEN
   RAISE EXCEPTION 'Losing offer was not rejected';
 END IF;
 IF (SELECT count(*) FROM public.drivers WHERE id IN (
   '55555555-5555-4555-8555-555555555555','66666666-6666-4666-8666-666666666666'
 ) AND is_available=false) <> 1 THEN
   RAISE EXCEPTION 'Concurrent acceptance reserved zero or two drivers';
 END IF;
END
$$;
SQL
echo "PASS: concurrent calls to the real passenger acceptance RPC assigned exactly one driver."

# Also race two different bookings against the same driver. The driver row lock
# must allow only one booking to reserve that driver.
set +e
run_accept 20000000-0000-4000-8000-000000000009 90000000-0000-4000-8000-000000000001 "$tmpdir/same-driver-first.log" &
first_pid=$!
sleep 0.2
run_accept 20000000-0000-4000-8000-000000000010 90000000-0000-4000-8000-000000000002 "$tmpdir/same-driver-second.log" &
second_pid=$!
wait "$first_pid"; first_status=$?
wait "$second_pid"; second_status=$?
set -e
if { [ "$first_status" -eq 0 ] && [ "$second_status" -eq 0 ]; } || { [ "$first_status" -ne 0 ] && [ "$second_status" -ne 0 ]; }; then
  cat "$tmpdir/same-driver-first.log" "$tmpdir/same-driver-second.log"
  echo "Expected exactly one booking to reserve the concurrently offered driver" >&2
  exit 1
fi
psql "$TEST_DATABASE_URL" -X -v ON_ERROR_STOP=1 <<'SQL'
DO $$
BEGIN
 IF (SELECT count(*) FROM public.bookings WHERE id IN (
   '10000000-0000-4000-8000-000000000007','10000000-0000-4000-8000-000000000008'
 ) AND status='accepted' AND driver_id='77777777-7777-4777-8777-777777777777') <> 1 THEN
   RAISE EXCEPTION 'Concurrent bookings both reserved the same driver, or neither did';
 END IF;
 IF (SELECT is_available FROM public.drivers WHERE id='77777777-7777-4777-8777-777777777777') IS DISTINCT FROM false THEN
   RAISE EXCEPTION 'Driver was not marked unavailable after acceptance';
 END IF;
END
$$;
SQL
echo "PASS: concurrent bookings cannot reserve the same driver."
