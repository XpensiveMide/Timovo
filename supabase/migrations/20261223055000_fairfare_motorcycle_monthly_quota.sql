create table if not exists private.fairfare_motorcycle_route_monthly_usage (
  month_start date primary key,
  request_count integer not null default 0 check (request_count >= 0 and request_count <= 700),
  updated_at timestamptz not null default now()
);
alter table private.fairfare_motorcycle_route_monthly_usage enable row level security;
revoke all on table private.fairfare_motorcycle_route_monthly_usage from public,anon,authenticated;
grant all on table private.fairfare_motorcycle_route_monthly_usage to service_role;

create or replace function public.fairfare_consume_motorcycle_route_monthly_quota()
returns boolean
language plpgsql
security definer
set search_path=''
as $function$
declare v_month date:=pg_catalog.date_trunc('month',pg_catalog.now())::date; v_count integer;
begin
  if auth.uid() is null or not private.timovo_session_is_active() then
    raise exception 'An active TIMOVO session is required' using errcode='42501';
  end if;
  insert into private.fairfare_motorcycle_route_monthly_usage(month_start,request_count)
  values(v_month,0) on conflict(month_start) do nothing;
  update private.fairfare_motorcycle_route_monthly_usage
  set request_count=request_count+1,updated_at=pg_catalog.now()
  where month_start=v_month and request_count<700
  returning request_count into v_count;
  return v_count is not null;
end;
$function$;
revoke all on function public.fairfare_consume_motorcycle_route_monthly_quota() from public,anon;
grant execute on function public.fairfare_consume_motorcycle_route_monthly_quota() to authenticated;