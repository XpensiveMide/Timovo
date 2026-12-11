#!/usr/bin/env bash
set -euo pipefail
export PGPASSWORD=postgres
DB_ARGS="-h localhost -U postgres -d timovo_test -v ON_ERROR_STOP=1"
psql $DB_ARGS -f supabase/tests/acceptance_vehicle_edit_race_setup.sql

accept_sql="begin; set local role authenticated; select set_config('request.jwt.claim.sub','99999999-9999-4999-8999-999999999999',true); select public.customer_accept_driver_offer('71000000-0000-4000-8000-000000000001'); commit;"
edit_sql="begin; set local role authenticated; select set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',true); select public.driver_update_vehicle_details('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','Black','Toyota','Corolla','NEW-456'); commit;"

set +e
psql $DB_ARGS -c "$accept_sql" >/tmp/timovo-accept-vs-edit-accept.log 2>&1 &
pid_accept=$!
psql $DB_ARGS -c "$edit_sql" >/tmp/timovo-accept-vs-edit-edit.log 2>&1 &
pid_edit=$!
wait "$pid_accept"; status_accept=$?
wait "$pid_edit"; status_edit=$?
set -e

if [[ ! ( ( $status_accept -eq 0 && $status_edit -ne 0 ) || ( $status_accept -ne 0 && $status_edit -eq 0 ) ) ]]; then
  cat /tmp/timovo-accept-vs-edit-accept.log /tmp/timovo-accept-vs-edit-edit.log
  echo "Expected exactly one of passenger acceptance or vehicle edit to succeed."
  exit 1
fi

psql $DB_ARGS <<'SQL'
do $$
declare
  b public.bookings%rowtype;
  v public.vehicles%rowtype;
  d public.drivers%rowtype;
begin
  select * into b from public.bookings
  where id='61000000-0000-4000-8000-000000000001';
  select * into v from public.vehicles
  where id='aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
  select * into d from public.drivers
  where id='11111111-1111-4111-8111-111111111111';

  if b.status='accepted' then
    if b.driver_id is distinct from d.id
      or b.vehicle_id is distinct from v.id
      or v.verification_status <> 'approved'
      or v.plate_number <> 'OLD-123'
      or d.is_available is distinct from false then
      raise exception 'Acceptance-wins outcome is inconsistent: booking %, vehicle %, driver %',b,v,d;
    end if;
  elsif b.status='pending' then
    if b.driver_id is not null or b.vehicle_id is not null
      or v.verification_status <> 'pending'
      or v.plate_number <> 'NEW-456'
      or d.is_available is distinct from false then
      raise exception 'Edit-wins outcome is inconsistent: booking %, vehicle %, driver %',b,v,d;
    end if;
  else
    raise exception 'Unexpected booking state after race: %',b.status;
  end if;
end $$;
select 'acceptance-versus-vehicle-edit race passed' as result;
SQL
