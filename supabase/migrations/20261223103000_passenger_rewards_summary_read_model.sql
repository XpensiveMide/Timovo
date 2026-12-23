create or replace function public.passenger_get_rewards_summary()
returns jsonb
language plpgsql
security definer
set search_path=''
as $function$
declare
 v_user uuid:=auth.uid();
 v_enabled boolean:=false;
 v_balance bigint:=0;
 v_earned bigint:=0;
 v_redeemed bigint:=0;
 v_recent jsonb:='[]'::jsonb;
begin
 if not private.timovo_session_is_active() then
  raise exception 'TIMOVO session is no longer active' using errcode='42501';
 end if;
 if v_user is null
  or not exists(select 1 from public.profiles p where p.id=v_user and p.role='customer')
  or exists(select 1 from public.drivers d where d.id=v_user)
  or exists(select 1 from public.admin_users a where a.user_id=v_user) then
  raise exception 'Sign in as a TIMOVO passenger to view passenger rewards' using errcode='42501';
 end if;

 select coalesce(r.enabled,false) into v_enabled
 from public.passenger_rewards_program r where r.id=1;

 if not v_enabled then
  return jsonb_build_object('enabled',false,'currency','POINTS','balance',null,'lifetime_earned',null,'lifetime_redeemed',null,'recent_activity','[]'::jsonb,'message','Passenger rewards are being prepared. No points or credits are currently issued or redeemable.');
 end if;

 select a.points_balance,a.lifetime_earned,a.lifetime_redeemed
 into v_balance,v_earned,v_redeemed
 from public.passenger_rewards_accounts a
 where a.passenger_id=v_user and a.account_status='active';

 select coalesce(jsonb_agg(jsonb_build_object(
  'entry_type',x.entry_type,'points_delta',x.points_delta,
  'description',x.description,'created_at',x.created_at
 ) order by x.created_at desc),'[]'::jsonb)
 into v_recent
 from (
  select entry_type,points_delta,description,created_at
  from public.passenger_rewards_ledger
  where passenger_id=v_user
  order by created_at desc
  limit 10
 ) x;

 return jsonb_build_object(
  'enabled',true,'currency','POINTS',
  'balance',coalesce(v_balance,0),
  'lifetime_earned',coalesce(v_earned,0),
  'lifetime_redeemed',coalesce(v_redeemed,0),
  'recent_activity',v_recent,
  'message','Points are subject to the published programme rules and cannot be exchanged for cash.'
 );
end;
$function$;
revoke all on function public.passenger_get_rewards_summary() from public,anon;
grant execute on function public.passenger_get_rewards_summary() to authenticated;
