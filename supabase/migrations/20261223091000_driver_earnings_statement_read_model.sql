-- Driver-owned earnings statement: show only verified payouts and clearly
-- separate prepared/in-flight/failed transfers from money actually paid.
create or replace function public.driver_get_my_earnings_statement(
  p_limit integer default 50
) returns jsonb
language plpgsql
security definer
set search_path=''
as $function$
declare
  v_driver uuid:=auth.uid();
  v_result jsonb;
begin
  if not private.timovo_session_is_active() then
    raise exception 'TIMOVO session is no longer active' using errcode='42501';
  end if;
  if v_driver is null
     or not exists(select 1 from public.drivers d where d.id=v_driver) then
    raise exception 'Sign in as a registered TIMOVO driver' using errcode='42501';
  end if;
  if exists(select 1 from public.admin_users a where a.user_id=v_driver) then
    raise exception 'Administrator accounts cannot use the driver earnings view' using errcode='42501';
  end if;
  if p_limit is null or p_limit<1 or p_limit>100 then
    raise exception 'Earnings statement limit must be between 1 and 100';
  end if;

  select jsonb_build_object(
    'currency','NGN',
    'verified_payouts',coalesce((
      select jsonb_agg(jsonb_build_object(
        'booking_id',l.booking_id,
        'gross_fare',l.gross_fare,
        'platform_fee',l.platform_fee,
        'driver_net',l.driver_net,
        'provider_status',l.provider_status,
        'verified_at',l.verified_at,
        'service_type',b.service_type,
        'city',b.city
      ) order by l.verified_at desc)
      from (
        select *
        from public.driver_payout_ledger
        where driver_id=v_driver
        order by verified_at desc
        limit p_limit
      ) l
      join public.bookings b on b.id=l.booking_id
    ),'[]'::jsonb),
    'transfer_activity',coalesce((
      select jsonb_agg(jsonb_build_object(
        'booking_id',t.booking_id,
        'status',t.status,
        'amount',round(t.amount_kobo::numeric/100,2),
        'currency',t.currency,
        'prepared_at',t.prepared_at,
        'initiated_at',t.initiated_at,
        'verified_at',t.verified_at,
        'failure_reason',case when t.status in ('failed','rejected') then t.failure_reason else null end
      ) order by t.prepared_at desc)
      from (
        select *
        from public.driver_payout_transfers
        where driver_id=v_driver and purpose='trip_earnings'
        order by prepared_at desc
        limit p_limit
      ) t
    ),'[]'::jsonb),
    'totals',coalesce((
      select jsonb_build_object(
        'verified_gross',coalesce(sum(gross_fare) filter(where provider_status='success'),0),
        'verified_fees',coalesce(sum(platform_fee) filter(where provider_status='success'),0),
        'verified_net_paid',coalesce(sum(driver_net) filter(where provider_status='success'),0),
        'reversed_net',coalesce(sum(driver_net) filter(where provider_status='reversed'),0),
        'verified_count',count(*) filter(where provider_status='success'),
        'reversed_count',count(*) filter(where provider_status='reversed')
      )
      from public.driver_payout_ledger
      where driver_id=v_driver
    ),'{}'::jsonb)
  ) into v_result;

  return v_result;
end;
$function$;

revoke all on function public.driver_get_my_earnings_statement(integer) from public,anon;
grant execute on function public.driver_get_my_earnings_statement(integer) to authenticated;
