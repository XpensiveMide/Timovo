create schema if not exists auth;
create schema if not exists private;
do $roles$
begin
  if not exists(select 1 from pg_roles where rolname='anon') then create role anon nologin; end if;
  if not exists(select 1 from pg_roles where rolname='authenticated') then create role authenticated nologin; end if;
end
$roles$;
create table public.timovo_account_consents(
  user_id uuid primary key,
  terms_version text not null,
  privacy_version text not null,
  age_confirmed boolean not null default false,
  marketing_opt_in boolean not null default false,
  accepted_at timestamptz not null default now()
);
create table auth.users(
  id uuid primary key,
  raw_user_meta_data jsonb not null default '{}'::jsonb
);
create or replace function auth.uid()
returns uuid language sql stable
as $function$
  select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid
$function$;
create or replace function private.timovo_session_is_active()
returns boolean language sql stable
as $function$
  select coalesce(current_setting('timovo.test_session_active',true),'false')='true'
$function$;
