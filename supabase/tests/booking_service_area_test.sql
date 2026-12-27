insert into public.service_cities(city,state,is_active) values
 ('Akure','Ondo',true),('Ado-Ekiti','Ekiti',true),('Ikere-Ekiti','Ekiti',false);

create trigger validate_new_booking_trigger
before insert on public.bookings
for each row execute function public.validate_new_booking();

do $test$
declare
  v_user uuid := '10000000-0000-4000-8000-000000000001';
  v_akure uuid;
  v_ado uuid;
  v_checks jsonb := jsonb_build_object(
    'legal_authority',jsonb_build_object('status','approved','note','Reviewed legal authority evidence'),
    'local_permits',jsonb_build_object('status','approved','note','Reviewed local permit evidence'),
    'insurance_liability',jsonb_build_object('status','approved','note','Reviewed insurance liability evidence'),
    'driver_verification',jsonb_build_object('status','approved','note','Reviewed driver verification evidence'),
    'vehicle_roadworthiness',jsonb_build_object('status','approved','note','Reviewed vehicle roadworthiness evidence'),
    'safety_plan',jsonb_build_object('status','approved','note','Reviewed operational safety plan'),
    'emergency_response',jsonb_build_object('status','approved','note','Reviewed emergency response plan'),
    'customer_support',jsonb_build_object('status','approved','note','Reviewed customer support coverage')
  );
  v_result jsonb;
  v_rejected boolean;
  v_booking_id uuid;
  v_status text;
  v_driver uuid;
begin
  perform set_config('request.jwt.claim.sub',v_user::text,true);
  select id into v_akure from public.service_cities where city='Akure';
  select id into v_ado from public.service_cities where city='Ado-Ekiti';

  v_result:=public.customer_get_service_area_availability('Akure','Ondo','car_ride');
  if coalesce((v_result->>'ready')::boolean,true) then raise exception 'Car rides must be blocked before local approvals exist'; end if;
  if jsonb_array_length(v_result->'missing_checks')<>8 then raise exception 'All eight missing local checks must be reported'; end if;

  v_rejected:=false;
  begin
    insert into public.bookings(customer_id,service_type,pickup,destination,city,state,vehicle_type)
    values(v_user,'ride','Akure market','Akure airport','Akure','Ondo','Economy car');
  exception when others then
    if sqlerrm like '%has not opened this service in this city yet%' then v_rejected:=true; else raise; end if;
  end;
  if not v_rejected then raise exception 'Unapproved car ride booking must be rejected'; end if;

  v_rejected:=false;
  begin
    insert into public.bookings(customer_id,service_type,pickup,destination,city,state,vehicle_type)
    values(v_user,'express','Akure market','Akure airport','Akure','Ondo','Motorcycle');
  exception when others then
    if sqlerrm like '%has not opened this service in this city yet%' then v_rejected:=true; else raise; end if;
  end;
  if not v_rejected then raise exception 'Unapproved motorcycle parcel booking must be rejected'; end if;

  insert into public.service_area_compliance(service_city_id,service_mode,checks)
  values(v_akure,'car_ride',v_checks),(v_akure,'motorcycle_parcel',v_checks),(v_ado,'car_ride',v_checks);

  v_result:=public.customer_get_service_area_availability('Akure','Ondo','car_ride');
  if coalesce((v_result->>'ready')::boolean,false) is not true then raise exception 'Approved car ride area should be ready'; end if;

  insert into public.bookings(customer_id,service_type,pickup,destination,city,state,vehicle_type,status,driver_id)
  values(v_user,'ride','Akure market','Akure airport','Akure','Ondo','Economy car','completed','20000000-0000-4000-8000-000000000001')
  returning id,status,driver_id into v_booking_id,v_status,v_driver;
  if v_status<>'pending' or v_driver is not null then raise exception 'New booking must always begin pending and unassigned'; end if;

  insert into public.bookings(customer_id,service_type,pickup,destination,city,state,vehicle_type)
  values(v_user,'express','Akure market','Akure airport','Akure','Ondo','Motorcycle');

  v_rejected:=false;
  begin
    insert into public.bookings(customer_id,service_type,pickup,destination,city,state,vehicle_type)
    values(v_user,'ride','Akure market','Akure airport','Akure','Ondo','Motorcycle');
  exception when others then
    if sqlerrm like '%service and vehicle combination is not currently supported%' then v_rejected:=true; else raise; end if;
  end;
  if not v_rejected then raise exception 'Motorcycle passenger rides must be rejected until separately approved'; end if;

  v_rejected:=false;
  begin
    insert into public.bookings(customer_id,service_type,pickup,destination,city,state,vehicle_type)
    values(v_user,'ride','Akure market','Akure airport','Akure','Ondo','Van');
  exception when others then
    if sqlerrm like '%service and vehicle combination is not currently supported%' then v_rejected:=true; else raise; end if;
  end;
  if not v_rejected then raise exception 'Unsupported van rides must be rejected'; end if;

  v_result:=public.customer_get_service_area_availability('Ikere-Ekiti','Ekiti','car_ride');
  if coalesce((v_result->>'ready')::boolean,true) or v_result->>'reason'<>'area_not_enabled' then raise exception 'Inactive city must remain unavailable'; end if;

  v_rejected:=false;
  begin
    insert into public.bookings(customer_id,service_type,pickup,destination,city,state,vehicle_type)
    values(v_user,'ride','Ikere town','Ikere market','Ikere-Ekiti','Ekiti','Economy car');
  exception when others then
    if sqlerrm like '%has not opened this service in this city yet%' then v_rejected:=true; else raise; end if;
  end;
  if not v_rejected then raise exception 'Inactive city booking must be rejected'; end if;
end
$test$;
