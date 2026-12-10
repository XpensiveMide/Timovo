create or replace function public.customer_cancel_pending_booking(p_booking_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_customer_id uuid := auth.uid();
  v_booking public.bookings%rowtype;
begin
  if v_customer_id is null then raise exception 'Sign in to cancel this booking'; end if;
  select * into v_booking from public.bookings where id=p_booking_id for update;
  if not found or v_booking.customer_id is distinct from v_customer_id then
    raise exception 'This booking does not belong to your account';
  end if;
  if v_booking.status <> 'pending' or v_booking.driver_id is not null then
    raise exception 'Only bookings that have not been assigned to a driver can be cancelled here';
  end if;
  perform pg_catalog.set_config('timovo.accept_offer','on',true);
  update public.bookings set status='cancelled' where id=p_booking_id;
  update public.driver_offers set status='rejected'
    where booking_id=p_booking_id and status='pending';
  return jsonb_build_object('booking_id',p_booking_id,'status','cancelled');
end;
$function$;
revoke all on function public.customer_cancel_pending_booking(uuid) from public, anon;
grant execute on function public.customer_cancel_pending_booking(uuid) to authenticated;

