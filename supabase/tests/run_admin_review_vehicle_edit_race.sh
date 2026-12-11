#!/usr/bin/env bash
set -euo pipefail
export PGPASSWORD=postgres
DB_ARGS="-h localhost -U postgres -d timovo_test -v ON_ERROR_STOP=1"
psql $DB_ARGS -f supabase/tests/admin_review_vehicle_edit_race_setup.sql

# The review RPC must reject an allow-listed admin without aal2 and an
# authenticated non-admin even when that user claims aal2.
aal1_sql="begin; set local role authenticated; select set_config('request.jwt.claim.sub','33333333-3333-4333-8333-333333333333',true); select set_config('request.jwt.claims','{\"aal\":\"aal1\"}',true); select public.admin_review_vehicle('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','approved','must not apply'); commit;"
nonadmin_sql="begin; set local role authenticated; select set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',true); select set_config('request.jwt.claims','{\"aal\":\"aal2\"}',true); select public.admin_review_vehicle('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','approved','must not apply'); commit;"
set +e
psql $DB_ARGS -c "$aal1_sql" >/tmp/timovo-admin-aal1-denied.log 2>&1
status_aal1=$?
psql $DB_ARGS -c "$nonadmin_sql" >/tmp/timovo-admin-nonadmin-denied.log 2>&1
status_nonadmin=$?
set -e
if [[ $status_aal1 -eq 0 || $status_nonadmin -eq 0 ]]; then
  cat /tmp/timovo-admin-aal1-denied.log /tmp/timovo-admin-nonadmin-denied.log
  echo "Admin vehicle review must reject aal1 and non-admin callers."
  exit 1
fi
psql $DB_ARGS <<'SQL'
do $$
begin
  if (select verification_status from public.vehicles
      where id='aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa') <> 'approved' then
    raise exception 'Rejected admin calls changed vehicle verification state';
  end if;
end $$;
SQL

admin_sql="begin; set local role authenticated; select set_config('request.jwt.claim.sub','33333333-3333-4333-8333-333333333333',true); select set_config('request.jwt.claims','{\"aal\":\"aal2\"}',true); select public.admin_review_vehicle('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','approved','Concurrent race review'); commit;"
edit_sql="begin; set local role authenticated; select set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',true); select public.driver_update_vehicle_details('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','Black','Toyota','Corolla','NEW-456'); commit;"

set +e
psql $DB_ARGS -c "$admin_sql" >/tmp/timovo-admin-review-race.log 2>&1 &
pid_admin=$!
psql $DB_ARGS -c "$edit_sql" >/tmp/timovo-admin-edit-race.log 2>&1 &
pid_edit=$!
wait "$pid_admin"; status_admin=$?
wait "$pid_edit"; status_edit=$?
set -e
if [[ $status_admin -ne 0 || $status_edit -ne 0 ]]; then
  cat /tmp/timovo-admin-review-race.log /tmp/timovo-admin-edit-race.log
  echo "Both valid admin review and driver edit should serialize and complete."
  exit 1
fi

psql $DB_ARGS <<'SQL'
do $$
declare v public.vehicles%rowtype; d public.drivers%rowtype;
begin
  select * into v from public.vehicles where id='aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
  select * into d from public.drivers where id='11111111-1111-4111-8111-111111111111';
  if v.color<>'Black' or v.make<>'Toyota' or v.model<>'Corolla' or v.plate_number<>'NEW-456' then
    raise exception 'Concurrent admin review/edit produced mixed vehicle identity: %, %, %, %',
      v.color,v.make,v.model,v.plate_number;
  end if;
  if v.verification_status not in ('approved','pending') then
    raise exception 'Unexpected final vehicle status: %',v.verification_status;
  end if;
  if d.is_available is distinct from false then
    raise exception 'Driver must remain offline after vehicle identity edit';
  end if;
  if v.verification_status='approved' and v.reviewed_by is distinct from '33333333-3333-4333-8333-333333333333'::uuid then
    raise exception 'Approved result lacks the expected admin review attribution';
  end if;
  if v.verification_status='pending' and v.reviewed_at is not null then
    raise exception 'Pending result retained stale admin review metadata';
  end if;
end $$;
select 'admin review versus vehicle edit race passed' as result;
SQL
