create or replace function public.get_trip_counterpart_profile(p_booking_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path=''
as $function$
declare
 v_user uuid:=auth.uid();
 v_booking public.bookings%rowtype;
 v_other uuid;
 v_profile public.profiles%rowtype;
 v_verified boolean:=false;
 v_average numeric;
 v_count bigint;
begin
 if v_user is null then raise exception 'Sign in required.'; end if;
 select * into v_booking from public.bookings where id=p_booking_id;
 if not found or v_booking.status not in ('accepted','arrived','in_progress','completed') then
  raise exception 'Profile is available only for an assigned or completed trip.';
 end if;
 if v_booking.customer_id=v_user then v_other:=v_booking.driver_id;
 elsif v_booking.driver_id=v_user then v_other:=v_booking.customer_id;
 else raise exception 'Only trip participants can view each other’s profile.'; end if;
 if v_other is null then raise exception 'Trip partner is unavailable.'; end if;
 select * into v_profile from public.profiles where id=v_other;
 if not found then raise exception 'Trip partner profile is unavailable.'; end if;
 if v_booking.customer_id=v_user then
  select coalesce(d.verification_status='approved',false) into v_verified
  from public.drivers d where d.id=v_other;
 end if;
 select round(avg(r.rating)::numeric,2),count(*) into v_average,v_count
 from public.trip_reviews r where r.reviewee_id=v_other;
 return jsonb_build_object(
  'full_name',coalesce(nullif(v_profile.full_name,''),'TIMOVO user'),
  'avatar_url',v_profile.avatar_url,
  'role',v_profile.role,
  'verified_driver',coalesce(v_verified,false),
  'rating_average',v_average,
  'rating_count',v_count
 );
end;
$function$;
revoke all on function public.get_trip_counterpart_profile(uuid) from public,anon;
grant execute on function public.get_trip_counterpart_profile(uuid) to authenticated;

