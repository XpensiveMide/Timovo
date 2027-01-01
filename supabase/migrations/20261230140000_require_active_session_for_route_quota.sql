-- Align route quota consumption with TIMOVO's one-active-session rule.
-- Keep the existing rate-limit behavior unchanged for active authenticated users.
create or replace function public.fairfare_consume_route_quota()
returns boolean
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_user_id uuid := auth.uid();
  v_count integer;
begin
  if v_user_id is null or not private.timovo_session_is_active() then
    raise exception 'An active TIMOVO session is required' using errcode = '42501';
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
$function$;

-- PostgreSQL grants EXECUTE to PUBLIC by default for newly created functions.
-- Revoking PUBLIC is essential: otherwise anon inherits EXECUTE even without a
-- direct anon grant. Keep only authenticated callers, subject to the session guard.
revoke all on function public.fairfare_consume_route_quota() from public, anon;
grant execute on function public.fairfare_consume_route_quota() to authenticated;
