-- TIMOVO Item 11: consolidated, MFA-protected launch readiness snapshot.
-- This is a read-only decision aid. It does not grant regulatory approval or activate services.
create or replace function private.timovo_service_area_compliance_snapshot(
  p_city_id uuid,
  p_service_mode text
) returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  with required(key) as (
    select unnest(array[
      'legal_authority','local_permits','insurance_liability','driver_verification',
      'vehicle_roadworthiness','safety_plan','emergency_response','customer_support'
    ]::text[])
  ), current_row as (
    select s.checks, s.updated_at
    from public.service_area_compliance s
    where s.service_city_id = p_city_id
      and s.service_mode = p_service_mode
  ), evaluated as (
    select r.key,
      coalesce(
        (c.checks->r.key->>'status') in ('approved','not_required')
        and char_length(btrim(coalesce(c.checks->r.key->>'note',''))) >= 10,
        false
      ) as complete
    from required r
    left join current_row c on true
  )
  select jsonb_build_object(
    'ready', coalesce(bool_and(e.complete),false),
    'missing_checks', coalesce(jsonb_agg(e.key order by e.key) filter(where not e.complete),'[]'::jsonb),
    'updated_at', (select updated_at from current_row)
  )
  from evaluated e;
$$;
revoke all on function private.timovo_service_area_compliance_snapshot(uuid,text) from public,anon,authenticated;

create or replace function public.admin_get_launch_readiness()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_approved_drivers integer;
  v_approved_licensed_drivers integer;
  v_approved_vehicles integer;
  v_ready_vehicles integer;
  v_active_payout_recipients integer;
  v_fresh_pilot_fuel_prices integer;
  v_pilot_fuel_gaps integer;
  v_completed_trips integer;
  v_total_bookings integer;
  v_compliance_reviews integer;
  v_compliance_audit_events integer;
  v_active_directory_cities integer;
  v_markets jsonb;
  v_car_pilot_ready boolean;
  v_parcel_pilot_ready boolean;
begin
  if not private.timovo_session_is_active()
     or coalesce(auth.jwt()->>'aal','aal1') <> 'aal2'
     or not exists(select 1 from public.admin_users a where a.user_id=auth.uid()) then
    raise exception 'Active administrator session with MFA is required' using errcode='42501';
  end if;

  select count(*)::integer into v_approved_drivers from public.drivers d where d.verification_status='approved';
  select count(*)::integer into v_approved_licensed_drivers
  from public.drivers d where d.verification_status='approved' and public.driver_has_current_license(d.id);
  select count(*)::integer into v_approved_vehicles from public.vehicles v where v.verification_status='approved';
  select count(*)::integer into v_ready_vehicles
  from public.vehicles v
  join public.drivers d on d.id=v.driver_id and d.verification_status='approved'
  where v.verification_status='approved'
    and public.vehicle_has_current_documents(v.id)
    and public.driver_has_current_license(d.id);

  select count(*)::integer into v_active_payout_recipients
  from public.driver_payout_recipients r
  where r.status='active' and r.currency='NGN'
    and r.recipient_code is not null and r.confirmed_by_driver_at is not null;

  with target(state,city) as (
    values ('Ekiti'::text,'Ado-Ekiti'::text),('Ondo'::text,'Akure'::text),
      ('Federal Capital Territory'::text,'Abuja'::text),('Lagos'::text,'Lagos'::text)
  )
  select count(*)::integer into v_fresh_pilot_fuel_prices
  from public.fairfare_fuel_prices f
  join target t on lower(f.state)=lower(t.state) and lower(f.city)=lower(t.city)
  where f.country='Nigeria' and f.currency='NGN' and f.price_per_litre>0
    and nullif(btrim(f.source_name),'') is not null
    and f.observed_at>=now()-interval '72 hours' and f.observed_at<=now()
    and f.verified_at>=now()-interval '72 hours' and f.verified_at<=now();

  with target(state,city) as (
    values ('Ekiti'::text,'Ado-Ekiti'::text),('Ondo'::text,'Akure'::text),
      ('Federal Capital Territory'::text,'Abuja'::text),('Lagos'::text,'Lagos'::text)
  ), fuels(fuel_type) as (values ('petrol'::text),('diesel'::text))
  select count(*)::integer into v_pilot_fuel_gaps
  from target t cross join fuels f
  where not exists(
    select 1 from public.fairfare_fuel_prices p
    where lower(p.state)=lower(t.state) and lower(p.city)=lower(t.city)
      and p.country='Nigeria' and p.fuel_type=f.fuel_type
      and p.currency='NGN' and p.price_per_litre>0
      and nullif(btrim(p.source_name),'') is not null
      and p.observed_at>=now()-interval '72 hours' and p.observed_at<=now()
      and p.verified_at>=now()-interval '72 hours' and p.verified_at<=now()
  );

  select count(*)::integer into v_completed_trips from public.bookings b where b.status='completed';
  select count(*)::integer into v_total_bookings from public.bookings;
  select count(*)::integer into v_compliance_reviews from public.service_area_compliance;
  select count(*)::integer into v_compliance_audit_events from public.service_area_compliance_audit;
  select count(*)::integer into v_active_directory_cities
  from public.service_cities c where c.country='Nigeria' and c.is_active=true;

  with target(city,state) as (
    values ('Ado-Ekiti'::text,'Ekiti'::text),('Akure'::text,'Ondo'::text),
      ('Abuja'::text,'Federal Capital Territory'::text),('Lagos'::text,'Lagos'::text)
  ), city_rows as (
    select t.city,t.state,c.id,c.is_active
    from target t
    left join public.service_cities c
      on lower(c.city)=lower(t.city) and lower(c.state)=lower(t.state) and c.country='Nigeria'
  )
  select coalesce(jsonb_agg(
    jsonb_build_object(
      'city',c.city,'state',c.state,'is_active',coalesce(c.is_active,false),
      'car_ride_ready',coalesce((private.timovo_service_area_compliance_snapshot(c.id,'car_ride')->>'ready')::boolean,false),
      'car_ride_missing_checks',coalesce(private.timovo_service_area_compliance_snapshot(c.id,'car_ride')->'missing_checks','[]'::jsonb),
      'car_ride_updated_at',private.timovo_service_area_compliance_snapshot(c.id,'car_ride')->'updated_at',
      'motorcycle_parcel_ready',coalesce((private.timovo_service_area_compliance_snapshot(c.id,'motorcycle_parcel')->>'ready')::boolean,false),
      'motorcycle_parcel_missing_checks',coalesce(private.timovo_service_area_compliance_snapshot(c.id,'motorcycle_parcel')->'missing_checks','[]'::jsonb),
      'motorcycle_parcel_updated_at',private.timovo_service_area_compliance_snapshot(c.id,'motorcycle_parcel')->'updated_at'
    ) order by case c.city when 'Ado-Ekiti' then 1 when 'Akure' then 2 when 'Abuja' then 3 else 4 end
  ),'[]'::jsonb)
  into v_markets from city_rows c;

  v_car_pilot_ready := coalesce((
    select (private.timovo_service_area_compliance_snapshot(c.id,'car_ride')->>'ready')::boolean
    from public.service_cities c
    where c.country='Nigeria' and lower(c.city)='ado-ekiti' and lower(c.state)='ekiti' and c.is_active=true
  ),false) and v_approved_licensed_drivers>0 and v_ready_vehicles>0
    and v_fresh_pilot_fuel_prices>0 and v_active_payout_recipients>0;

  v_parcel_pilot_ready := coalesce((
    select (private.timovo_service_area_compliance_snapshot(c.id,'motorcycle_parcel')->>'ready')::boolean
    from public.service_cities c
    where c.country='Nigeria' and lower(c.city)='ado-ekiti' and lower(c.state)='ekiti' and c.is_active=true
  ),false)
  and exists(
    select 1 from public.drivers d join public.vehicles v on v.driver_id=d.id
    where d.verification_status='approved' and public.driver_has_current_license(d.id)
      and v.vehicle_type='motorcycle' and v.verification_status='approved'
      and public.vehicle_has_current_documents(v.id)
  ) and v_active_payout_recipients>0;

  return jsonb_build_object(
    'snapshot_at',now(),
    'overall_status',case when v_car_pilot_ready then 'PILOT_REVIEW_REQUIRED' else 'NO_GO' end,
    'pilot_car_ride_ready',v_car_pilot_ready,
    'pilot_motorcycle_parcel_ready',v_parcel_pilot_ready,
    'metrics',jsonb_build_object(
      'approved_drivers',v_approved_drivers,
      'approved_drivers_with_current_licence',v_approved_licensed_drivers,
      'approved_vehicles',v_approved_vehicles,
      'fully_documented_approved_vehicles',v_ready_vehicles,
      'active_confirmed_ngn_payout_recipients',v_active_payout_recipients,
      'fresh_verified_fuel_prices_in_target_markets',v_fresh_pilot_fuel_prices,
      'missing_target_market_fuel_price_slots',v_pilot_fuel_gaps,
      'completed_trips',v_completed_trips,'bookings_total',v_total_bookings,
      'service_area_compliance_reviews',v_compliance_reviews,
      'service_area_compliance_audit_events',v_compliance_audit_events,
      'active_service_directory_cities',v_active_directory_cities
    ),
    'markets',v_markets,
    'external_gates',jsonb_build_array(
      'Confirm NIPOST CLRD licence category and obtain the appropriate third-party courier/logistics licence before motorcycle parcel delivery.',
      'Confirm and publish route-provider coordinate, licence and privacy approvals before enabling car or motorcycle routing.',
      'Complete Paystack business activation, webhook verification and a controlled sandbox payment and payout test.',
      'Enable Supabase leaked-password protection before public launch.'
    ),
    'notice','This snapshot is a decision aid, not a government permit, insurance certificate, independent audit or permission to activate services.'
  );
end;
$$;
revoke all on function public.admin_get_launch_readiness() from public,anon;
grant execute on function public.admin_get_launch_readiness() to authenticated;
