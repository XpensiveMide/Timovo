-- Admin-review-versus-driver-edit concurrency fixture.
-- Run after scheduled booking tests and migration 202612100015.
alter table public.vehicles
  add column if not exists color text,
  add column if not exists make text,
  add column if not exists model text,
  add column if not exists plate_number text,
  add column if not exists review_note text,
  add column if not exists reviewed_at timestamptz,
  add column if not exists reviewed_by uuid,
  add column if not exists verified_at timestamptz;

create table if not exists public.admin_users(user_id uuid primary key);
insert into public.admin_users(user_id)
values ('33333333-3333-4333-8333-333333333333')
on conflict do nothing;

create or replace function auth.jwt()
returns jsonb language sql stable
as $$ select coalesce(nullif(current_setting('request.jwt.claims',true),''),'{}')::jsonb $$;
grant execute on function auth.jwt() to authenticated;

create or replace function public.is_admin_aal2()
returns boolean language sql stable security definer set search_path=''
as $$
  select (select auth.uid()) is not null
    and coalesce((select auth.jwt() ->> 'aal'),'')='aal2'
    and exists(select 1 from public.admin_users a where a.user_id=(select auth.uid()));
$$;
revoke all on function public.is_admin_aal2() from public,anon;
grant execute on function public.is_admin_aal2() to authenticated;

-- Exact admin_review_vehicle RPC body from migration 202612100013.
create or replace function public.admin_review_vehicle(
  p_vehicle_id uuid,
  p_status text,
  p_admin_note text default null
)
returns jsonb language plpgsql security definer set search_path=pg_catalog
as $function$
declare
  v_admin uuid := auth.uid();
  v_vehicle public.vehicles%rowtype;
  v_driver_id uuid;
begin
  if not (select public.is_admin_aal2()) then
    raise exception 'Administrator MFA verification required.' using errcode='42501';
  end if;
  if p_status is null or p_status not in ('approved','rejected') then
    raise exception 'Vehicle status must be approved or rejected';
  end if;
  select driver_id into v_driver_id from public.vehicles where id=p_vehicle_id;
  if not found then raise exception 'Vehicle not found'; end if;
  perform 1 from public.drivers where id=v_driver_id for update;
  select * into v_vehicle from public.vehicles where id=p_vehicle_id for update;
  if not found or v_vehicle.driver_id is distinct from v_driver_id then
    raise exception 'Vehicle ownership changed; retry the review';
  end if;
  if p_status <> 'approved' and exists (
    select 1 from public.bookings b where b.vehicle_id=p_vehicle_id
      and b.status in ('accepted','arrived','in_progress')
  ) then
    raise exception 'A vehicle assigned to an active trip cannot be rejected until the trip is finished';
  end if;
  if p_status='approved' and (
    nullif(btrim(v_vehicle.color),'') is null
    or nullif(btrim(v_vehicle.make),'') is null
    or nullif(btrim(v_vehicle.model),'') is null
    or nullif(btrim(v_vehicle.plate_number),'') is null
    or not public.vehicle_has_current_documents(p_vehicle_id)
  ) then
    raise exception 'Complete vehicle details and obtain approval for current registration and insurance documents first';
  end if;
  update public.vehicles
  set verification_status=p_status,
      review_note=nullif(btrim(p_admin_note),''),
      reviewed_at=now(),
      reviewed_by=v_admin,
      verified_at=case when p_status='approved' then now() else null end
  where id=p_vehicle_id returning * into v_vehicle;
  if p_status <> 'approved' then
    update public.drivers set is_available=false where id=v_vehicle.driver_id;
  end if;
  return jsonb_build_object('vehicle_id',v_vehicle.id,'driver_id',v_vehicle.driver_id,
                            'verification_status',v_vehicle.verification_status);
end;
$function$;
revoke all on function public.admin_review_vehicle(uuid,text,text) from public,anon;
grant execute on function public.admin_review_vehicle(uuid,text,text) to authenticated;

-- The preceding acceptance-versus-edit suite installs its own test triggers.
-- Remove them before restoring the admin-race baseline; otherwise their
-- identity-change reset can legitimately turn the vehicle pending here.
drop trigger if exists aaa_fixture_delay_vehicle_identity_edit on public.vehicles;
drop trigger if exists fixture_guard_vehicle_identity on public.vehicles;
drop trigger if exists fixture_guard_vehicle_identity_for_admin_race on public.vehicles;
drop trigger if exists aaa_fixture_delay_admin_vehicle_race on public.vehicles;

-- Clean earlier test trips, then establish a verified, fully documented vehicle.
update public.bookings set status='completed'
where status in ('accepted','arrived','in_progress')
  and (driver_id='11111111-1111-4111-8111-111111111111'
       or vehicle_id='aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
update public.vehicles set verification_status='approved',documents_current=true,
  color='White',make='Toyota',model='Corolla',plate_number='OLD-123',
  review_note=null,reviewed_at=null,reviewed_by=null,verified_at=now()
where id='aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
update public.drivers set is_available=true
where id='11111111-1111-4111-8111-111111111111';

create or replace function public.fixture_guard_vehicle_identity_for_admin_race()
returns trigger language plpgsql security definer set search_path=pg_catalog
as $$
begin
  if new.color is distinct from old.color or new.make is distinct from old.make
    or new.model is distinct from old.model or new.plate_number is distinct from old.plate_number then
    new.verification_status:='pending';
    new.review_note:=null; new.reviewed_at:=null; new.reviewed_by:=null; new.verified_at:=null;
    update public.drivers set is_available=false where id=old.driver_id;
  end if;
  return new;
end $$;
create trigger fixture_guard_vehicle_identity_for_admin_race
before update on public.vehicles
for each row execute function public.fixture_guard_vehicle_identity_for_admin_race();

-- Deliberately hold the vehicle UPDATE after each RPC has taken driver then
-- vehicle locks, forcing the other session to overlap and wait.
create or replace function public.fixture_delay_admin_vehicle_race()
returns trigger language plpgsql as $$
begin
  if new.color is distinct from old.color or new.make is distinct from old.make
    or new.model is distinct from old.model or new.plate_number is distinct from old.plate_number
    or new.verification_status is distinct from old.verification_status then
    perform pg_sleep(1.5);
  end if;
  return new;
end $$;
create trigger aaa_fixture_delay_admin_vehicle_race
before update on public.vehicles
for each row execute function public.fixture_delay_admin_vehicle_race();
