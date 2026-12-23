-- Per-driver FairFare route request limits to protect the shared routing quota.
create schema if not exists private;

create table if not exists private.fairfare_route_rate_limits (
  user_id uuid primary key references auth.users(id) on delete cascade,
  window_start timestamptz not null,
  request_count integer not null default 0 check (request_count >= 0)
);

revoke all on table private.fairfare_route_rate_limits from public, anon, authenticated;

create or replace function public.fairfare_consume_route_quota()
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_count integer;
begin
  if v_user_id is null then
    return false;
  end if;

  insert into private.fairfare_route_rate_limits as current_limit
    (user_id, window_start, request_count)
  values
    (v_user_id, date_trunc('minute', clock_timestamp()), 1)
  on conflict (user_id) do update
    set window_start = case
          when current_limit.window_start < clock_timestamp() - interval '1 minute'
            then date_trunc('minute', clock_timestamp())
          else current_limit.window_start
        end,
        request_count = case
          when current_limit.window_start < clock_timestamp() - interval '1 minute'
            then 1
          else current_limit.request_count + 1
        end
  returning request_count into v_count;

  return v_count <= 10;
end;
$$;

revoke all on function public.fairfare_consume_route_quota() from public, anon;
grant execute on function public.fairfare_consume_route_quota() to authenticated;
