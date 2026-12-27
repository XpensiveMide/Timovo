do $test$
declare
  v_first uuid;
  v_retry uuid;
  v_second uuid;
  v_parcel uuid;
  v_parcel_retry uuid;
  v_count integer;
begin
  perform set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000001',true);

  v_first:=public.customer_create_ride_booking(
    '20000000-0000-4000-8000-000000000001',
    'FUTA Gate','Akure Mall','Ado-Ekiti','Ekiti','local',null,null,'Economy car',null,
    7.7,5.1,7.8,5.2
  );
  v_retry:=public.customer_create_ride_booking(
    '20000000-0000-4000-8000-000000000001',
    'FUTA Gate','Akure Mall','Ado-Ekiti','Ekiti','local',null,null,'Economy car',null,
    7.7,5.1,7.8,5.2
  );
  if v_first is distinct from v_retry then raise exception 'Ride retry must return the original booking'; end if;
  if public.customer_get_booking_request_status('20000000-0000-4000-8000-000000000001') is distinct from v_first then
    raise exception 'Passenger request-status recovery must return the original booking';
  end if;
  select count(*) into v_count from public.bookings where id=v_first;
  if v_count<>1 then raise exception 'Ride retry created a duplicate booking'; end if;

  begin
    perform public.customer_create_ride_booking(
      '20000000-0000-4000-8000-000000000001',
      'FUTA Gate','Changed destination','Ado-Ekiti','Ekiti','local',null,null,'Economy car',null,
      7.7,5.1,7.8,5.2
    );
    raise exception 'Reusing a request key with different details must fail';
  exception when raise_exception then
    if sqlerrm not like '%different booking details%' then raise; end if;
  end;

  v_second:=public.customer_create_ride_booking(
    '20000000-0000-4000-8000-000000000002',
    'FUTA Gate','Akure Mall','Ado-Ekiti','Ekiti','local',null,null,'Economy car',null,
    7.7,5.1,7.8,5.2
  );
  if v_second=v_first then raise exception 'A new request key must create a new booking'; end if;

  begin
    perform public.customer_create_ride_booking(
      '20000000-0000-4000-8000-000000000004',
      'FUTA Gate','Akure Mall','Ado-Ekiti','Ekiti','local',null,null,'Motorcycle',null,
      7.7,5.1,7.8,5.2
    );
    raise exception 'Passenger ride booking must not accept motorcycle transport';
  exception when raise_exception then
    if sqlerrm not like '%supported vehicle type%' then raise; end if;
  end;

  v_second:=public.customer_create_ride_booking(
    '20000000-0000-4000-8000-000000000003',
    'Ado-Ekiti','Ikeja','Ado-Ekiti','Ekiti','intercity','Ikeja','Lagos','Comfort car',null,
    null,null,null,null
  );
  if not exists(select 1 from public.bookings where id=v_second and journey_type='intercity' and destination_city='Ikeja' and destination_state='Lagos') then
    raise exception 'Valid intercity booking destination must be preserved';
  end if;

  v_parcel:=public.customer_create_motorcycle_parcel_booking(
    '30000000-0000-4000-8000-000000000001',
    'Ado-Ekiti Market','FUTA Gate','Ado-Ekiti','Ekiti',
    7.7,5.1,7.8,5.2,null,'documents','University documents',1,20,15,2,50000,false,null,true,
    'Recipient Name','08012345678'
  );
  v_parcel_retry:=public.customer_create_motorcycle_parcel_booking(
    '30000000-0000-4000-8000-000000000001',
    'Ado-Ekiti Market','FUTA Gate','Ado-Ekiti','Ekiti',
    7.7,5.1,7.8,5.2,null,'documents','University documents',1,20,15,2,50000,false,null,true,
    'Recipient Name','08012345678'
  );
  if v_parcel is distinct from v_parcel_retry then raise exception 'Parcel retry must return the original booking'; end if;
  select count(*) into v_count from public.bookings where id=v_parcel;
  if v_count<>1 then raise exception 'Parcel retry created a duplicate booking'; end if;
  select count(*) into v_count from public.booking_parcel_specs where booking_id=v_parcel;
  if v_count<>1 then raise exception 'Parcel retry created duplicate parcel specifications'; end if;
  select count(*) into v_count from public.booking_parcel_recipient_contacts where booking_id=v_parcel;
  if v_count<>1 then raise exception 'Parcel retry created duplicate recipient contacts'; end if;

  begin
    perform public.customer_create_motorcycle_parcel_booking(
      '30000000-0000-4000-8000-000000000001',
      'Ado-Ekiti Market','FUTA Gate','Ado-Ekiti','Ekiti',
      7.7,5.1,7.8,5.2,null,'documents','Different parcel description',1,20,15,2,50000,false,null,true,
      'Recipient Name','08012345678'
    );
    raise exception 'Parcel request key reused with changed details must fail';
  exception when raise_exception then
    if sqlerrm not like '%different booking details%' then raise; end if;
  end;

  perform set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000002',true);
  begin
    perform public.customer_create_ride_booking(
      '40000000-0000-4000-8000-000000000001',
      'FUTA Gate','Akure Mall','Ado-Ekiti','Ekiti','local',null,null,'Economy car',null,
      null,null,null,null
    );
    raise exception 'Driver role must not create passenger bookings';
  exception when insufficient_privilege then null;
  end;

  perform set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000003',true);
  begin
    perform public.customer_create_ride_booking(
      '50000000-0000-4000-8000-000000000001',
      'FUTA Gate','Akure Mall','Ado-Ekiti','Ekiti','local',null,null,'Economy car',null,
      null,null,null,null
    );
    raise exception 'Administrator role must not create passenger bookings';
  exception when insufficient_privilege then null;
  end;

  perform set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000001',true);
  begin
    perform public.customer_create_ride_booking(
      '60000000-0000-4000-8000-000000000001',
      'FUTA Gate','Akure Mall','Ikeja','Lagos','local',null,null,'Economy car',null,
      null,null,null,null
    );
    raise exception 'Inactive pickup city must not accept bookings';
  exception when raise_exception then
    if sqlerrm not like '%not currently enabled%' then raise; end if;
  end;

  if has_table_privilege('authenticated','public.bookings','INSERT') then
    raise exception 'Authenticated clients must not insert bookings outside the idempotent RPC';
  end if;
end
$test$;
