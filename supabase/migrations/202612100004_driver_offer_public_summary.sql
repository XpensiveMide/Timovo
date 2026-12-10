-- Safely expose limited driver identity and verified rating summary to a passenger
-- only when that driver has made a pending offer on the passenger's own pending booking.
-- Do not expose phone numbers, comments, or other private profile data.

begin;

create or replace function public.customer_get_driver_offer_summary(
  p_booking_id uuid,
  p_driver_id uuid
)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $function$
declare
  v_result jsonb;
begin
  if auth.uid() is null then
    raise exception 'Authentication required';
  end if;

  if not exists (
    select 1
    from public.bookings b
    join public.driver_offers o on o.booking_id = b.id
    join public.drivers d on d.id = o.driver_id
    where b.id = p_booking_id
      and b.customer_id = (select auth.uid())
      and b.status = 'pending'
      and o.driver_id = p_driver_id
      and o.status = 'pending'
      and d.verification_status = 'approved'
  ) then
    raise exception 'Driver offer is not available for this booking';
  end if;

  select jsonb_build_object(
    'full_name', coalesce(nullif(trim(p.full_name), ''), 'TIMOVO driver'),
    'avatar_url', p.avatar_url,
    'verified_driver', (d.verification_status = 'approved'),
    'rating_average', coalesce(r.rating_average, 0),
    'rating_count', coalesce(r.rating_count, 0)
  )
  into v_result
  from public.drivers d
  left join public.profiles p on p.id = d.id
  left join lateral (
    select
      round(avg(tr.rating)::numeric, 2) as rating_average,
      count(*)::integer as rating_count
    from public.trip_reviews tr
    where tr.reviewee_id = d.id
  ) r on true
  where d.id = p_driver_id;

  return v_result;
end;
$function$;

revoke all on function public.customer_get_driver_offer_summary(uuid, uuid) from public;
revoke all on function public.customer_get_driver_offer_summary(uuid, uuid) from anon;
grant execute on function public.customer_get_driver_offer_summary(uuid, uuid) to authenticated;

commit;
