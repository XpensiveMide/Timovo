CREATE OR REPLACE FUNCTION public.driver_get_my_completed_trip_payment_statuses(p_booking_ids uuid[])
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_driver uuid := auth.uid();
  v_result jsonb;
begin
  if v_driver is null then
    raise exception 'Sign in as the assigned driver to view trip payment status' using errcode = '42501';
  end if;
  if exists (select 1 from public.admin_users a where a.user_id=v_driver) then
    raise exception 'Administrator accounts cannot use the driver payment view'; 
  end if;
  if p_booking_ids is null or pg_catalog.cardinality(p_booking_ids)>100 then
    raise exception 'Provide no more than 100 completed trip IDs';
  end if;

  select coalesce(
    pg_catalog.jsonb_agg(
      pg_catalog.jsonb_build_object(
        'booking_id',b.id,
        'gross_agreed_fare',b.agreed_fare,
        'currency',b.currency,
        'online_payment_status',coalesce(p.status,'not_recorded'),
        'online_payment_amount',p.amount,
        'amount_refunded',coalesce(p.amount_refunded,0),
        'paid_at',p.paid_at
      ) order by b.trip_completed_at desc
    ),
    '[]'::jsonb
  )
  into v_result
  from public.bookings b
  left join lateral (
    select a.status,a.amount,a.amount_refunded,a.paid_at
    from public.trip_payment_attempts a
    where a.booking_id=b.id and a.payer_id=b.customer_id
    order by
      case when a.status in ('succeeded','partially_refunded','refunded') then 0 else 1 end,
      a.created_at desc
    limit 1
  ) p on true
  where b.id=any(p_booking_ids)
    and b.driver_id=v_driver
    and b.status='completed';

  return v_result;
end;
$function$;

REVOKE ALL ON FUNCTION public.driver_get_my_completed_trip_payment_statuses(uuid[]) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.driver_get_my_completed_trip_payment_statuses(uuid[]) TO authenticated;