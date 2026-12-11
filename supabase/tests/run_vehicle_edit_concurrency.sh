#!/usr/bin/env bash
set -euo pipefail
export PGPASSWORD=postgres
DB_ARGS="-h localhost -U postgres -d timovo_test -v ON_ERROR_STOP=1"
psql $DB_ARGS -f supabase/tests/vehicle_edit_concurrency_setup.sql

edit_a="begin; set local role authenticated; select set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',true); select public.driver_update_vehicle_details('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','Black','Toyota','Corolla','AAA-111'); commit;"
edit_b="begin; set local role authenticated; select set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',true); select public.driver_update_vehicle_details('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','Silver','Honda','Accord','BBB-222'); commit;"

set +e
psql $DB_ARGS -c "$edit_a" >/tmp/timovo-vehicle-edit-a.log 2>&1 &
pid_a=$!
psql $DB_ARGS -c "$edit_b" >/tmp/timovo-vehicle-edit-b.log 2>&1 &
pid_b=$!
wait "$pid_a"; status_a=$?
wait "$pid_b"; status_b=$?
set -e

if [[ $status_a -ne 0 || $status_b -ne 0 ]]; then
  cat /tmp/timovo-vehicle-edit-a.log /tmp/timovo-vehicle-edit-b.log
  echo "Both concurrent, valid owner edits should complete sequentially."
  exit 1
fi

psql $DB_ARGS <<'SQL'
do $$
declare
  v public.vehicles%rowtype;
begin
  select * into v from public.vehicles
  where id='aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
  if not (
    (v.color='Black' and v.make='Toyota' and v.model='Corolla' and v.plate_number='AAA-111')
    or
    (v.color='Silver' and v.make='Honda' and v.model='Accord' and v.plate_number='BBB-222')
  ) then
    raise exception 'Concurrent vehicle edits produced a mixed/partial identity: %, %, %, %',
      v.color,v.make,v.model,v.plate_number;
  end if;
  if v.verification_status <> 'pending' then
    raise exception 'Vehicle identity edit did not reset verification to pending';
  end if;
  if (select is_available from public.drivers
      where id='11111111-1111-4111-8111-111111111111') is distinct from false then
    raise exception 'Driver was not taken offline after vehicle identity edit';
  end if;
end $$;
select 'two-session vehicle edit serialization passed' as result;
SQL
