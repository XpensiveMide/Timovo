-- Keep signup and existing-account consent aligned with the published Privacy Notice version.
-- Existing users with an older version must explicitly re-consent in the app.
create or replace function public.timovo_record_signup_consent()
returns trigger
language plpgsql
security definer
set search_path to 'pg_catalog'
as $function$
declare
  consent jsonb;
  terms_version text;
  privacy_version text;
  marketing_opt_in boolean;
begin
  consent := coalesce(new.raw_user_meta_data -> 'timovo_consent', '{}'::jsonb);
  terms_version := nullif(consent ->> 'terms_version', '');
  privacy_version := nullif(consent ->> 'privacy_version', '');

  if consent ->> 'age_confirmed' is distinct from 'true'
     or consent ->> 'terms_accepted' is distinct from 'true'
     or terms_version is distinct from 'timovo-terms-2026-12-14'
     or privacy_version is distinct from 'timovo-privacy-2026-12-23' then
    raise exception 'TIMOVO signup requires confirmation of age 18+, acceptance of the current Terms of Service, and acknowledgement of the current Privacy Notice.'
      using errcode = '22023';
  end if;

  begin
    marketing_opt_in := coalesce((consent ->> 'marketing_opt_in')::boolean, false);
  exception when invalid_text_representation then
    marketing_opt_in := false;
  end;

  insert into public.timovo_account_consents
    (user_id, terms_version, privacy_version, age_confirmed, marketing_opt_in)
  values
    (new.id, terms_version, privacy_version, true, marketing_opt_in)
  on conflict (user_id) do nothing;

  return new;
end;
$function$;

create or replace function public.timovo_accept_existing_account_consent(
  p_age_confirmed boolean,
  p_terms_accepted boolean,
  p_terms_version text,
  p_privacy_version text
)
returns void
language plpgsql
security definer
set search_path to 'pg_catalog'
as $function$
declare
  v_user_id uuid := auth.uid();
begin
  if not private.timovo_session_is_active() then
    raise exception 'TIMOVO session is no longer active. Sign in again.' using errcode = '42501';
  end if;

  if v_user_id is null then
    raise exception 'Sign in is required to record account consent.' using errcode = '42501';
  end if;

  if p_age_confirmed is distinct from true
     or p_terms_accepted is distinct from true
     or p_terms_version is distinct from 'timovo-terms-2026-12-14'
     or p_privacy_version is distinct from 'timovo-privacy-2026-12-23' then
    raise exception 'Please confirm that you are 18 or older and accept the current TIMOVO legal documents.' using errcode = '22023';
  end if;

  insert into public.timovo_account_consents
    (user_id, terms_version, privacy_version, age_confirmed, marketing_opt_in, accepted_at)
  values
    (v_user_id, p_terms_version, p_privacy_version, true, false, pg_catalog.now())
  on conflict (user_id) do update
    set terms_version = excluded.terms_version,
        privacy_version = excluded.privacy_version,
        age_confirmed = true,
        accepted_at = pg_catalog.now();
end;
$function$;

revoke all on function public.timovo_accept_existing_account_consent(boolean,boolean,text,text) from public,anon;
grant execute on function public.timovo_accept_existing_account_consent(boolean,boolean,text,text) to authenticated;
