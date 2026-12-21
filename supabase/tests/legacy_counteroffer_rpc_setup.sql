-- Disposable PostgreSQL fixture for legacy counteroffer RPC retirement.
do $$
begin
  if not exists (select 1 from pg_roles where rolname='anon') then create role anon nologin; end if;
  if not exists (select 1 from pg_roles where rolname='authenticated') then create role authenticated nologin; end if;
  if not exists (select 1 from pg_roles where rolname='service_role') then create role service_role nologin; end if;
end $$;

create or replace function public.customer_counter_driver_offer(uuid,numeric)
returns jsonb language sql as $$ select '{}'::jsonb $$;
create or replace function public.driver_counter_customer_offer(uuid,numeric)
returns jsonb language sql as $$ select '{}'::jsonb $$;
create or replace function public.driver_respond_to_counteroffer(uuid,boolean)
returns jsonb language sql as $$ select '{}'::jsonb $$;
create or replace function public.customer_decline_driver_counteroffer(uuid)
returns jsonb language sql as $$ select '{}'::jsonb $$;
