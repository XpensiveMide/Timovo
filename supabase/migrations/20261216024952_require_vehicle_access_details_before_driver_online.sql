CREATE OR REPLACE FUNCTION public.driver_set_availability(p_available boolean)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog'
AS $function$
declare
  v_user_id uuid := auth.uid();
  v_available boolean;
  v_driver public.drivers%rowtype;
begin
  if v_user_id is null then raise exception 'You must be signed in.'; end if;
  if exists (select 1 from public.admin_users a where a.user_id=v_user_id) then
    raise exception 'Administrator accounts cannot use driver availability controls';
  end if;
  select * into v_driver from public.drivers where id=v_user_id for update;
  if not found or v_driver.verification_status <> 'approved' then
    raise exception 'Only approved drivers can change availability.';
  end if;
  if p_available and v_driver.vehicle_arrangement = 'partner_vehicle'
    and (
      v_driver.partner_vehicle_permission is distinct from true
      or nullif(btrim(v_driver.partner_vehicle_owner_name),'') is null
      or nullif(btrim(v_driver.partner_vehicle_owner_phone),'') is null
    ) then
    raise exception 'Partner vehicle owner details and permission must be saved before going online.';
  end if;
  if p_available and v_driver.vehicle_arrangement = 'rented_leased'
    and nullif(btrim(v_driver.rental_provider),'') is null then
    raise exception 'Your rental or leasing provider must be saved before going online.';
  end if;
  if p_available and not public.driver_has_current_license(v_user_id) then
    raise exception 'Your latest identity document and current driver licence must both be approved before going online.';
  end if;
  if p_available and exists (
    select 1 from public.bookings b
    where b.driver_id=v_user_id and b.status in ('accepted','arrived','in_progress')
  ) then
    raise exception 'Complete or cancel your active trip before going online for new requests.';
  end if;
  if p_available and not exists (
    select 1 from public.vehicles v
    join public.service_cities s
      on lower(s.state)=lower(v_driver.operating_state)
     and lower(s.city)=lower(v_driver.operating_city)
     and s.country='Nigeria' and s.is_active=true
    where v.driver_id=v_user_id
      and v.verification_status='approved'
      and public.vehicle_has_current_documents(v.id)
      and v_driver.vehicle_arrangement in ('own_vehicle','partner_vehicle','rented_leased')
  ) then
    raise exception 'Your service area and at least one approved vehicle with current documents must be verified before going online.';
  end if;
  perform pg_catalog.set_config('timovo.driver_availability','on',true);
  update public.drivers set is_available=p_available where id=v_user_id
  returning is_available into v_available;
  if not v_available then
    delete from public.driver_presence where driver_id=v_user_id;
  end if;
  return jsonb_build_object('is_available',v_available);
end;
$function$;