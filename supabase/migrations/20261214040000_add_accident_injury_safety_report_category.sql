-- Add a dedicated category for crashes, collisions and injuries in trip safety reports.
alter table public.trip_safety_reports
  drop constraint if exists trip_safety_reports_category_check;

alter table public.trip_safety_reports
  add constraint trip_safety_reports_category_check
  check (category = any (array[
    'unsafe_driving',
    'harassment',
    'identity_mismatch',
    'vehicle_condition',
    'payment_dispute',
    'property_damage',
    'accident_or_injury',
    'other'
  ]::text[]));

create or replace function public.submit_trip_safety_report(
  p_booking_id uuid,
  p_category text,
  p_description text
)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_user uuid := auth.uid();
  v_booking public.bookings%rowtype;
  v_reported uuid;
  v_report_id uuid;
begin
  if exists (select 1 from public.admin_users a where a.user_id = (select auth.uid())) then
    raise exception 'Administrator accounts cannot use passenger or driver trip actions' using errcode = '42501';
  end if;

  if v_user is null then raise exception 'Sign in to submit a safety report.'; end if;
  if p_category not in ('unsafe_driving','harassment','identity_mismatch','vehicle_condition','payment_dispute','property_damage','accident_or_injury','other') then
    raise exception 'Choose a valid report category.';
  end if;
  if p_description is null or char_length(btrim(p_description)) < 10 or char_length(btrim(p_description)) > 2000 then
    raise exception 'Please provide 10 to 2,000 characters describing the issue.';
  end if;

  select * into v_booking from public.bookings where id = p_booking_id for share;
  if not found then raise exception 'Booking not found.'; end if;

  if v_booking.customer_id = v_user then
    v_reported := v_booking.driver_id;
  elsif v_booking.driver_id = v_user then
    v_reported := v_booking.customer_id;
  else
    raise exception 'Only passengers and assigned drivers on this booking can report an incident.';
  end if;

  if v_reported is null then raise exception 'There is no assigned trip participant to report.'; end if;

  insert into public.trip_safety_reports(booking_id,reporter_id,reported_user_id,category,description)
  values(p_booking_id,v_user,v_reported,p_category,btrim(p_description))
  returning id into v_report_id;

  return jsonb_build_object('report_id',v_report_id,'status','open');
end;
$function$;

revoke all on function public.submit_trip_safety_report(uuid,text,text) from public, anon;
grant execute on function public.submit_trip_safety_report(uuid,text,text) to authenticated;
