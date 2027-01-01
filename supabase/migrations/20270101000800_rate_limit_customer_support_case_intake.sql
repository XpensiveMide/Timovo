BEGIN;
-- Bound customer support intake to three new cases per user per hour.
-- A BEFORE INSERT trigger protects every insertion path, including future RPCs.
create schema if not exists private;

create table if not exists private.support_case_intake_rate_limits (
  user_id uuid primary key references auth.users(id) on delete cascade,
  window_started_at timestamptz not null,
  request_count integer not null check (request_count >= 1)
);

revoke all on table private.support_case_intake_rate_limits from public, anon, authenticated;

create or replace function private.enforce_support_case_intake_rate_limit()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_actor uuid := auth.uid();
  v_count integer;
begin
  -- Only throttle customer-originated inserts. Trusted service operations
  -- and administrative case creation are not charged to a customer's quota.
  if v_actor is null or new.user_id is distinct from v_actor then
    return new;
  end if;

  insert into private.support_case_intake_rate_limits as current_limit
    (user_id, window_started_at, request_count)
  values (v_actor, clock_timestamp(), 1)
  on conflict (user_id) do update
    set window_started_at = case
          when current_limit.window_started_at <= clock_timestamp() - interval '1 hour'
            then clock_timestamp()
          else current_limit.window_started_at
        end,
        request_count = case
          when current_limit.window_started_at <= clock_timestamp() - interval '1 hour'
            then 1
          else current_limit.request_count + 1
        end
  returning request_count into v_count;

  if v_count > 3 then
    raise exception 'For abuse prevention, you can open up to three new support cases per hour. If anyone is in immediate danger, call 112.'
      using errcode = 'P0001';
  end if;

  return new;
end;
$function$;

revoke all on function private.enforce_support_case_intake_rate_limit() from public, anon, authenticated;

drop trigger if exists support_case_intake_rate_limit_before_insert on public.support_cases;
create trigger support_case_intake_rate_limit_before_insert
before insert on public.support_cases
for each row execute function private.enforce_support_case_intake_rate_limit();

COMMIT;
