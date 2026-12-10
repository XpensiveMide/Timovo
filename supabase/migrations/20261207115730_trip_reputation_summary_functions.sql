create or replace function public.get_trip_counterpart_reputation(p_booking_id uuid)
returns jsonb language plpgsql stable security definer set search_path=''
as $function$
declare v_user uuid:=auth.uid(); v_booking public.bookings%rowtype; v_other uuid; v_avg numeric; v_count bigint;
begin
 if v_user is null then raise exception 'Sign in required.'; end if;
 select * into v_booking from public.bookings where id=p_booking_id;
 if not found or v_booking.status not in ('accepted','arrived','in_progress','completed') then raise exception 'Reputation is available only for an assigned trip.'; end if;
 if v_booking.customer_id=v_user then v_other:=v_booking.driver_id;
 elsif v_booking.driver_id=v_user then v_other:=v_booking.customer_id;
 else raise exception 'Only trip participants can view each other’s reputation.'; end if;
 if v_other is null then raise exception 'No assigned trip participant.'; end if;
 select round(avg(rating)::numeric,2),count(*) into v_avg,v_count from public.trip_reviews where reviewee_id=v_other;
 return jsonb_build_object('average',v_avg,'count',v_count,'label',case when v_count=0 then 'New to TIMOVO' else 'Based on completed-trip ratings' end);
end;
$function$;
revoke all on function public.get_trip_counterpart_reputation(uuid) from public,anon;
grant execute on function public.get_trip_counterpart_reputation(uuid) to authenticated;

