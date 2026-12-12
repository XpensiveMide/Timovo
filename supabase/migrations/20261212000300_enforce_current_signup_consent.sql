-- Enforce current signup consent at the Auth database boundary.
-- Registration remains disabled until the final legal policy versions are explicitly configured.
create table if not exists public.timovo_signup_policy_settings (
  singleton boolean primary key default true check (singleton),
  registration_enabled boolean not null default false,
  terms_version text,
  privacy_version text,
  updated_at timestamptz not null default now(),
  constraint timovo_signup_policy_versions_when_enabled check (
    not registration_enabled
    or (
      nullif(btrim(terms_version), '') is not null
      and nullif(btrim(privacy_version), '') is not null
    )
  )
);

insert into public.timovo_signup_policy_settings
  (singleton, registration_enabled, terms_version, privacy_version)
values (true, false, null, null)
on conflict (singleton) do nothing;

alter table public.timovo_signup_policy_settings enable row level security;
revoke all on table public.timovo_signup_policy_settings from public, anon, authenticated;
grant all on table public.timovo_signup_policy_settings to service_role;

create or replace function public.timovo_require_current_signup_consent()
returns trigger
language plpgsql
security definer
set search_path = pg_catalog
as $function$
declare
  consent jsonb;
  v_registration_enabled boolean := false;
  v_terms_version text;
  v_privacy_version text;
begin
  select registration_enabled, terms_version, privacy_version
    into v_registration_enabled, v_terms_version, v_privacy_version
    from public.timovo_signup_policy_settings
   where singleton = true;

  if not found then
    raise exception 'TIMOVO registration is not enabled'
      using errcode = 'check_violation';
  end if;

  if v_registration_enabled is not true
     or nullif(btrim(v_terms_version), '') is null
     or nullif(btrim(v_privacy_version), '') is null then
    raise exception 'TIMOVO registration is not enabled'
      using errcode = 'check_violation';
  end if;

  consent := new.raw_user_meta_data -> 'timovo_consent';
  if jsonb_typeof(consent) is distinct from 'object'
     or consent ->> 'age_confirmed' is distinct from 'true'
     or consent ->> 'terms_accepted' is distinct from 'true'
     or consent ->> 'terms_version' is distinct from v_terms_version
     or consent ->> 'privacy_version' is distinct from v_privacy_version
     or (
       consent ? 'marketing_opt_in'
       and jsonb_typeof(consent -> 'marketing_opt_in') is distinct from 'boolean'
     ) then
    raise exception 'Current TIMOVO age, Terms and Privacy consent is required'
      using errcode = 'check_violation';
  end if;

  return new;
end;
$function$;

revoke all on function public.timovo_require_current_signup_consent() from public, anon, authenticated;

drop trigger if exists timovo_require_current_signup_consent on auth.users;
create trigger timovo_require_current_signup_consent
before insert on auth.users
for each row execute function public.timovo_require_current_signup_consent();

comment on table public.timovo_signup_policy_settings is
  'Private server-controlled switch and exact legal policy versions required for new TIMOVO Auth accounts. Registration is fail-closed by default.';
