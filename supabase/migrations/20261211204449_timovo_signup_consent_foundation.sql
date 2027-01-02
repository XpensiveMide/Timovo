create table if not exists public.timovo_account_consents (
  user_id uuid primary key references auth.users(id) on delete cascade,
  terms_version text not null,
  privacy_version text not null,
  age_confirmed boolean not null default false,
  marketing_opt_in boolean not null default false,
  accepted_at timestamptz not null default now(),
  marketing_updated_at timestamptz not null default now(),
  constraint timovo_account_consents_age_check check (age_confirmed = true)
);

alter table public.timovo_account_consents enable row level security;
revoke all on table public.timovo_account_consents from anon, authenticated;
grant select on table public.timovo_account_consents to authenticated;

drop policy if exists "Users can read their own TIMOVO consent" on public.timovo_account_consents;
create policy "Users can read their own TIMOVO consent"
on public.timovo_account_consents
for select to authenticated
using ((select auth.uid()) = user_id);

create or replace function public.timovo_record_signup_consent()
returns trigger
language plpgsql
security definer
set search_path = pg_catalog
as $$
declare
  consent jsonb;
begin
  consent := coalesce(new.raw_user_meta_data -> 'timovo_consent', '{}'::jsonb);
  if consent ->> 'age_confirmed' = 'true'
     and consent ->> 'terms_accepted' = 'true'
     and nullif(consent ->> 'terms_version', '') is not null
     and nullif(consent ->> 'privacy_version', '') is not null then
    insert into public.timovo_account_consents
      (user_id, terms_version, privacy_version, age_confirmed, marketing_opt_in)
    values
      (new.id,
       consent ->> 'terms_version',
       consent ->> 'privacy_version',
       true,
       coalesce((consent ->> 'marketing_opt_in')::boolean, false))
    on conflict (user_id) do nothing;
  end if;
  return new;
end;
$$;

revoke all on function public.timovo_record_signup_consent() from public, anon, authenticated, service_role;

drop trigger if exists timovo_record_signup_consent on auth.users;
create trigger timovo_record_signup_consent
after insert on auth.users
for each row execute function public.timovo_record_signup_consent();

create or replace function public.timovo_set_marketing_consent(opt_in boolean)
returns void
language plpgsql
security definer
set search_path = pg_catalog
as $$
begin
  if auth.uid() is null then
    raise exception 'Authentication required';
  end if;
  update public.timovo_account_consents
     set marketing_opt_in = opt_in,
         marketing_updated_at = now()
   where user_id = auth.uid();
  if not found then
    raise exception 'No recorded signup consent exists for this account';
  end if;
end;
$$;

revoke all on function public.timovo_set_marketing_consent(boolean) from public, anon;
grant execute on function public.timovo_set_marketing_consent(boolean) to authenticated;