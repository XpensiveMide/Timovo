\set ON_ERROR_STOP on

-- The authenticated owner can edit their own vehicle. The existing trigger resets
-- the vehicle to pending and takes the driver offline.
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',true);
select public.driver_update_vehicle_details(
 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','Black','Toyota','Corolla','ABC-123'
);
commit;

do $$
begin
  if not exists (
    select 1 from public.vehicles
    where id='aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa'
      and color='Black' and verification_status='pending'
  ) then raise exception 'vehicle edit did not save/reset verification'; end if;
  if (select is_available from public.drivers where id='11111111-1111-4111-8111-111111111111') is distinct from false then
    raise exception 'driver was not taken offline after vehicle identity change';
  end if;
end $$;

-- Direct client table UPDATE must be denied even though the fixture granted it
-- before applying the migration.
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',true);
do $$
begin
  begin
    update public.vehicles set color='Direct write' where id='aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
    raise exception 'direct UPDATE unexpectedly succeeded';
  exception when insufficient_privilege then
    null;
  end;
end $$;
commit;

-- A driver cannot edit another driver's vehicle.
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',true);
do $$
begin
  begin
    perform public.driver_update_vehicle_details(
      'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb','Red','Honda','Civic','XYZ-987'
    );
    raise exception 'cross-driver edit unexpectedly succeeded';
  exception when others then
    if sqlerrm = 'cross-driver edit unexpectedly succeeded' then raise; end if;
    if sqlerrm not like 'This vehicle does not belong%' then raise; end if;
  end;
end $$;
commit;

-- Blank and overlength details must be rejected.
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',true);
do $$
begin
  begin
    perform public.driver_update_vehicle_details(
      'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','   ','Toyota','Corolla','ABC-123'
    );
    raise exception 'blank input unexpectedly succeeded';
  exception when others then
    if sqlerrm = 'blank input unexpectedly succeeded' then raise; end if;
    if sqlerrm not like 'Complete the vehicle colour%' then raise; end if;
  end;
  begin
    perform public.driver_update_vehicle_details(
      'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','Black',repeat('M',101),'Corolla','ABC-123'
    );
    raise exception 'overlength input unexpectedly succeeded';
  exception when others then
    if sqlerrm = 'overlength input unexpectedly succeeded' then raise; end if;
    if sqlerrm not like 'One or more vehicle details%' then raise; end if;
  end;
end $$;
commit;

-- Editing a vehicle attached to an active trip must be rejected.
insert into public.bookings(id,vehicle_id,status)
values ('cccccccc-cccc-4ccc-8ccc-cccccccccccc','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','in_progress');
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',true);
do $$
begin
  begin
    perform public.driver_update_vehicle_details(
      'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','Silver','Toyota','Corolla','ABC-123'
    );
    raise exception 'active-trip edit unexpectedly succeeded';
  exception when others then
    if sqlerrm = 'active-trip edit unexpectedly succeeded' then raise; end if;
    if sqlerrm not like 'Vehicle details cannot be changed during an active trip%' then raise; end if;
  end;
end $$;
commit;

select 'vehicle edit RPC fixture tests passed' as result;


-- Authentication and null-argument failures must be explicit and fail closed.
do $auth_and_null_tests$
begin
  begin
    perform public.driver_update_vehicle_details(
      'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','Green','Toyota','Corolla','ABC-123'
    );
    raise exception 'unauthenticated vehicle edit unexpectedly succeeded';
  exception when others then
    if sqlerrm = 'unauthenticated vehicle edit unexpectedly succeeded' then raise; end if;
    if sqlerrm not like 'You must be signed in%' then raise; end if;
  end;
end
$auth_and_null_tests$;

begin;
set local role authenticated;
select set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',true);
do $null_arguments$
begin
  begin
    perform public.driver_update_vehicle_details(
      null,'Green','Toyota','Corolla','ABC-123'
    );
    raise exception 'NULL vehicle id unexpectedly succeeded';
  exception when others then
    if sqlerrm = 'NULL vehicle id unexpectedly succeeded' then raise; end if;
    if sqlerrm not like 'Complete the vehicle colour%' then raise; end if;
  end;

  begin
    perform public.driver_update_vehicle_details(
      'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','Green','Toyota','Corolla',null
    );
    raise exception 'NULL plate number unexpectedly succeeded';
  exception when others then
    if sqlerrm = 'NULL plate number unexpectedly succeeded' then raise; end if;
    if sqlerrm not like 'Complete the vehicle colour%' then raise; end if;
  end;
end
$null_arguments$;
commit;

-- Every active-trip state blocks vehicle identity edits, not only in_progress.
insert into public.bookings(id,vehicle_id,status) values
 ('dddddddd-dddd-4ddd-8ddd-dddddddddddd','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','accepted'),
 ('eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','arrived');
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',true);
do $active_status_tests$
declare
  v_status text;
begin
  foreach v_status in array array['accepted','arrived','in_progress'] loop
    begin
      perform public.driver_update_vehicle_details(
        'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','Silver','Toyota','Corolla','ABC-123'
      );
      raise exception 'vehicle edit unexpectedly succeeded for active status %', v_status;
    exception when others then
      if sqlerrm like 'vehicle edit unexpectedly succeeded%' then raise; end if;
      if sqlerrm not like 'Vehicle details cannot be changed during an active trip%' then raise; end if;
    end;
  end loop;
end
$active_status_tests$;
commit;
