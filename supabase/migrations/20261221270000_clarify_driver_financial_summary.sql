-- Keep the driver's financial summary aligned with the actual append-only ledger.
-- Trip earnings, adjustments, refunds and completed withdrawals are reported separately.
create or replace function public.timovo_get_my_driver_financials()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
 v_user uuid := auth.uid();
 v_trip_earnings numeric(14,2);
 v_adjustments numeric(14,2);
 v_refunds_reversed numeric(14,2);
 v_paid_out numeric(14,2);
 v_ledger_balance numeric(14,2);
 v_pending numeric(14,2);
 v_available numeric(14,2);
 v_recent jsonb;
 v_requests jsonb;
begin
 if v_user is null then raise exception 'Authentication required'; end if;
 if not exists(select 1 from public.drivers d where d.id=v_user) then
  return jsonb_build_object('driver_found',false,'currency','NGN');
 end if;

 select
  coalesce(sum(e.amount) filter(where e.entry_type='trip_earning'),0),
  coalesce(sum(e.amount) filter(where e.entry_type='adjustment'),0),
  coalesce(sum(abs(e.amount)) filter(where e.entry_type='refund_reversal'),0),
  coalesce(sum(abs(e.amount)) filter(where e.entry_type='payout_debit'),0),
  coalesce(sum(e.amount),0)
 into v_trip_earnings,v_adjustments,v_refunds_reversed,v_paid_out,v_ledger_balance
 from public.timovo_driver_earnings_ledger e
 where e.driver_id=v_user and e.currency='NGN';

 select coalesce(sum(p.amount),0)
 into v_pending
 from public.timovo_driver_payout_requests p
 where p.driver_id=v_user and p.status in ('requested','approved','processing');

 v_available:=greatest(v_ledger_balance-v_pending,0);

 select coalesce(jsonb_agg(jsonb_build_object(
  'entry_type',x.entry_type,'amount',x.amount,'description',x.description,'created_at',x.created_at
 ) order by x.created_at desc),'[]'::jsonb)
 into v_recent from (
  select e.entry_type,e.amount,e.description,e.created_at
  from public.timovo_driver_earnings_ledger e
  where e.driver_id=v_user
  order by e.created_at desc limit 10
 ) x;

 select coalesce(jsonb_agg(jsonb_build_object(
  'amount',x.amount,'status',x.status,'requested_at',x.requested_at
 ) order by x.requested_at desc),'[]'::jsonb)
 into v_requests from (
  select p.amount,p.status,p.requested_at
  from public.timovo_driver_payout_requests p
  where p.driver_id=v_user order by p.requested_at desc limit 5
 ) x;

 return jsonb_build_object(
  'driver_found',true,'currency','NGN',
  'available_balance',v_available,
  'trip_earnings',v_trip_earnings,
  'adjustments',v_adjustments,
  'refunds_reversed',v_refunds_reversed,
  'payouts_paid',v_paid_out,
  'pending_payouts',v_pending,
  -- Backward-compatible fields for any older client still reading these keys.
  'gross_earnings',v_trip_earnings,
  'paid_or_reversed',v_paid_out+v_refunds_reversed,
  'recent_entries',v_recent,
  'recent_payouts',v_requests
 );
end;
$$;
revoke all on function public.timovo_get_my_driver_financials() from public,anon;
grant execute on function public.timovo_get_my_driver_financials() to authenticated;
