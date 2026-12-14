-- TIMOVO Driver Goals: targets are driver-entered; progress comes only from real completed trips.
create table if not exists private.timovo_driver_weekly_goals (
  driver_id uuid primary key references public.drivers(id) on delete cascade,
  weekly_trip_goal integer not null default 10 check (weekly_trip_goal between 1 and 200),
  weekly_gross_fare_goal numeric(14,2) not null default 0 check (weekly_gross_fare_goal between 0 and 50000000),
  updated_at timestamptz not null default pg_catalog.now()
);

alter table private.timovo_driver_weekly_goals enable row level security;
revoke all on table private.timovo_driver_weekly_goals from public, anon, authenticated;

create or replace function public.driver_get_my_weekly_goal()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_driver_id uuid := auth.uid();
  v_goal record;
  v_week_start timestamptz;
  v_completed integer := 0;
  v_gross numeric(14,2) := 0;
begin
  if v_driver_id is null
     or exists (select 1 from public.admin_users a where a.user_id = v_driver_id)
     or not exists (select 1 from public.profiles p where p.id = v_driver_id and p.role = 'driver')
     or not exists (select 1 from public.drivers d where d.id = v_driver_id) then
    raise exception 'Sign in with a registered driver account';
  end if;

  insert into private.timovo_driver_weekly_goals(driver_id)
  values (v_driver_id)
  on conflict (driver_id) do nothing;

  select g.weekly_trip_goal, g.weekly_gross_fare_goal, g.updated_at
  into v_goal
  from private.timovo_driver_weekly_goals g
  where g.driver_id = v_driver_id;

  v_week_start := pg_catalog.date_trunc('week', pg_catalog.timezone('Africa/Lagos', pg_catalog.now())) at time zone 'Africa/Lagos';

  select count(*)::integer,
         coalesce(sum(b.agreed_fare), 0)::numeric(14,2)
  into v_completed, v_gross
  from public.bookings b
  where b.driver_id = v_driver_id
    and b.status = 'completed'
    and b.trip_completed_at >= v_week_start
    and b.trip_completed_at <= pg_catalog.now();

  return pg_catalog.jsonb_build_object(
    'weekly_trip_goal', v_goal.weekly_trip_goal,
    'weekly_gross_fare_goal', v_goal.weekly_gross_fare_goal,
    'completed_trips', v_completed,
    'gross_agreed_fares', v_gross,
    'week_starts_at', v_week_start,
    'updated_at', v_goal.updated_at
  );
end;
$function$;

create or replace function public.driver_set_my_weekly_goal(
  p_weekly_trip_goal integer,
  p_weekly_gross_fare_goal numeric default 0
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_driver_id uuid := auth.uid();
begin
  if v_driver_id is null
     or exists (select 1 from public.admin_users a where a.user_id = v_driver_id)
     or not exists (select 1 from public.profiles p where p.id = v_driver_id and p.role = 'driver')
     or not exists (select 1 from public.drivers d where d.id = v_driver_id) then
    raise exception 'Sign in with a registered driver account';
  end if;

  if p_weekly_trip_goal is null or p_weekly_trip_goal < 1 or p_weekly_trip_goal > 200 then
    raise exception 'Set a weekly trip target between 1 and 200';
  end if;
  if p_weekly_gross_fare_goal is null
     or p_weekly_gross_fare_goal < 0
     or p_weekly_gross_fare_goal > 50000000 then
    raise exception 'Set a gross-fare target between ₦0 and ₦50,000,000';
  end if;

  insert into private.timovo_driver_weekly_goals(
    driver_id, weekly_trip_goal, weekly_gross_fare_goal, updated_at
  )
  values (
    v_driver_id, p_weekly_trip_goal, p_weekly_gross_fare_goal, pg_catalog.now()
  )
  on conflict (driver_id) do update
  set weekly_trip_goal = excluded.weekly_trip_goal,
      weekly_gross_fare_goal = excluded.weekly_gross_fare_goal,
      updated_at = pg_catalog.now();

  return public.driver_get_my_weekly_goal();
end;
$function$;

revoke all on function public.driver_get_my_weekly_goal() from public, anon;
revoke all on function public.driver_set_my_weekly_goal(integer, numeric) from public, anon;
grant execute on function public.driver_get_my_weekly_goal() to authenticated;
grant execute on function public.driver_set_my_weekly_goal(integer, numeric) to authenticated;
