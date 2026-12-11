#!/usr/bin/env bash
set -euo pipefail
export PGPASSWORD=postgres
DB_ARGS="-h localhost -U postgres -d timovo_test -v ON_ERROR_STOP=1"
psql $DB_ARGS -f supabase/tests/scheduled_booking_concurrency_setup.sql

accept_sql_a="begin; set local role authenticated; select set_config('request.jwt.claim.sub','99999999-9999-4999-8999-999999999999',true); select public.customer_accept_driver_offer('70000000-0000-4000-8000-000000000001'); commit;"
accept_sql_b="begin; set local role authenticated; select set_config('request.jwt.claim.sub','99999999-9999-4999-8999-999999999999',true); select public.customer_accept_driver_offer('70000000-0000-4000-8000-000000000002'); commit;"

set +e
psql $DB_ARGS -c "$accept_sql_a" >/tmp/timovo-accept-a.log 2>&1 &
pid_a=$!
psql $DB_ARGS -c "$accept_sql_b" >/tmp/timovo-accept-b.log 2>&1 &
pid_b=$!
wait "$pid_a"; status_a=$?
wait "$pid_b"; status_b=$?
set -e

if [[ ! ( ( $status_a -eq 0 && $status_b -ne 0 ) || ( $status_a -ne 0 && $status_b -eq 0 ) ) ]]; then
  cat /tmp/timovo-accept-a.log /tmp/timovo-accept-b.log
  echo "Expected exactly one concurrent passenger acceptance to succeed."
  exit 1
fi

psql $DB_ARGS <<'SQL'
do $$
declare
  v_driver uuid;
  v_accepted integer;
  v_rejected integer;
begin
  select driver_id into v_driver from public.bookings
  where id='60000000-0000-4000-8000-000000000001'
    and status='accepted';
  if v_driver not in ('11111111-1111-4111-8111-111111111111',
                      '22222222-2222-4222-8222-222222222222') then
    raise exception 'Booking was not assigned to exactly one eligible competing driver';
  end if;
  select count(*) into v_accepted from public.driver_offers
  where booking_id='60000000-0000-4000-8000-000000000001' and status='accepted';
  select count(*) into v_rejected from public.driver_offers
  where booking_id='60000000-0000-4000-8000-000000000001' and status='rejected';
  if v_accepted<>1 or v_rejected<>1 then
    raise exception 'Expected one accepted and one rejected offer; got %, %',v_accepted,v_rejected;
  end if;
end $$;
select 'two-session booking acceptance race passed' as result;
SQL
