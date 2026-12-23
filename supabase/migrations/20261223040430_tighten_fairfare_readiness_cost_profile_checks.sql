create or replace function public.admin_get_fairfare_readiness()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_approved_drivers integer;
  v_pending_drivers integer;
  v_cost_profiles integer;
  v_fresh_fuel_prices integer;
  v_active_payout_recipients integer;
  v_active_service_cities integer;
begin
  if not private.timovo_session_is_active() then
    raise exception 'TIMOVO session is no longer active. Sign in again.' using errcode='42501';
  end if;
  if auth.uid() is null
     or not exists (select 1 from public.admin_users a where a.user_id = auth.uid())
     or coalesce(auth.jwt()->>'aal','aal1') <> 'aal2' then
    raise exception 'Administrator MFA required' using errcode='42501';
  end if;

  select count(*)::integer into v_approved_drivers
  from public.drivers d where lower(coalesce(d.verification_status,'')) = 'approved';

  select count(*)::integer into v_pending_drivers
  from public.drivers d where lower(coalesce(d.verification_status,'')) in ('pending','submitted','under_review');

  select count(*)::integer into v_cost_profiles
  from public.vehicle_cost_profiles p
  join public.drivers d on d.id = p.driver_id
  join public.vehicles v on v.id = p.vehicle_id and v.driver_id = p.driver_id
  where lower(coalesce(d.verification_status,'')) = 'approved'
    and p.litres_per_100km is not null and p.litres_per_100km > 0
    and p.maintenance_per_km is not null and p.maintenance_per_km >= 0
    and p.depreciation_per_km is not null and p.depreciation_per_km >= 0
    and p.driver_time_value_per_hour is not null and p.driver_time_value_per_hour > 0
    and p.trip_overhead is not null and p.trip_overhead >= 0
    and p.target_driver_earnings is not null and p.target_driver_earnings > 0
    and p.vehicle_access_type in ('owned','rented','financed','leased')
    and (p.vehicle_access_type = 'owned' or coalesce(p.vehicle_access_cost_per_trip,0) > 0)
    and p.fuel_type in ('petrol','diesel')
    and (lower(coalesce(v.vehicle_type,'')) not in ('motorcycle','bike') or (
      p.parcel_handling_minutes is not null and p.parcel_handling_minutes >= 0
      and p.parcel_cost_per_kg is not null and p.parcel_cost_per_kg >= 0
      and p.parcel_cost_per_litre_volume is not null and p.parcel_cost_per_litre_volume >= 0
      and p.fragile_parcel_surcharge is not null and p.fragile_parcel_surcharge >= 0
    ));

  select count(*)::integer into v_fresh_fuel_prices
  from public.fairfare_fuel_prices f
  where f.country = 'Nigeria' and f.currency = 'NGN'
    and f.price_per_litre > 0
    and f.source_name is not null and length(trim(f.source_name)) > 0
    and f.observed_at >= now() - interval '72 hours'
    and f.verified_at >= now() - interval '72 hours';

  select count(*)::integer into v_active_payout_recipients
  from public.driver_payout_recipients r
  where r.status = 'active' and r.currency = 'NGN'
    and r.recipient_code is not null and r.confirmed_by_driver_at is not null;

  select count(*)::integer into v_active_service_cities
  from public.service_cities c
  where c.country = 'Nigeria' and c.is_active = true;

  return jsonb_build_object(
    'approved_drivers', v_approved_drivers,
    'pending_drivers', v_pending_drivers,
    'complete_approved_driver_cost_profiles', v_cost_profiles,
    'fresh_verified_fuel_price_records', v_fresh_fuel_prices,
    'active_confirmed_ngn_payout_recipients', v_active_payout_recipients,
    'active_nigerian_service_cities', v_active_service_cities,
    'fuel_freshness_hours', 72,
    'checked_at', now()
  );
end;
$function$;

revoke all on function public.admin_get_fairfare_readiness() from public, anon;
grant execute on function public.admin_get_fairfare_readiness() to authenticated;
