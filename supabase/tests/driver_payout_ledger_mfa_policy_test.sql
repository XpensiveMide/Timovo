do $test$
declare
  v_qual text;
begin
  select qual into v_qual
  from pg_policies
  where schemaname='public'
    and tablename='driver_payout_ledger'
    and policyname='admin_reads_payout_ledger'
    and cmd='SELECT'
    and 'authenticated'=any(roles);

  if v_qual is null then
    raise exception 'Admin payout ledger SELECT policy is missing';
  end if;

  if position('timovo_session_is_active' in v_qual)=0
     or position('aal' in v_qual)=0
     or position('admin_users' in v_qual)=0 then
    raise exception 'Admin payout ledger policy must require active session, MFA and admin membership';
  end if;

  if not exists (
    select 1 from pg_policies
    where schemaname='public'
      and tablename='driver_payout_ledger'
      and policyname='driver_reads_own_payout_ledger'
      and cmd='SELECT'
      and qual like '%driver_id%'
      and qual like '%auth.uid%'
  ) then
    raise exception 'Driver self-read policy must remain intact';
  end if;
end
$test$;
