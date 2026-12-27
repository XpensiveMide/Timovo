create trigger timovo_record_signup_consent_test
after insert on auth.users
for each row execute function public.timovo_record_signup_consent();

do $test$
declare
  v_signup_user uuid := '10000000-0000-4000-8000-000000000001';
  v_existing_user uuid := '10000000-0000-4000-8000-000000000002';
  v_row public.timovo_account_consents%rowtype;
  v_rejected boolean;
begin
  if not has_function_privilege('authenticated','public.timovo_accept_existing_account_consent(boolean,boolean,text,text)','EXECUTE') then
    raise exception 'Authenticated users must be able to submit their own current consent';
  end if;

  insert into auth.users(id,raw_user_meta_data)
  values(v_signup_user,jsonb_build_object('timovo_consent',jsonb_build_object(
    'age_confirmed',true,'terms_accepted',true,
    'terms_version','timovo-terms-2026-12-14',
    'privacy_version','timovo-privacy-2026-12-23',
    'marketing_opt_in',true
  )));
  select * into v_row from public.timovo_account_consents where user_id=v_signup_user;
  if v_row.terms_version<>'timovo-terms-2026-12-14' or v_row.privacy_version<>'timovo-privacy-2026-12-23' or not v_row.age_confirmed or not v_row.marketing_opt_in then
    raise exception 'Signup must record the exact current legal versions and optional marketing choice';
  end if;

  v_rejected:=false;
  begin
    insert into auth.users(id,raw_user_meta_data)
    values('10000000-0000-4000-8000-000000000003',jsonb_build_object('timovo_consent',jsonb_build_object(
      'age_confirmed',true,'terms_accepted',true,
      'terms_version','timovo-terms-2026-12-14',
      'privacy_version','timovo-privacy-2026-12-14'
    )));
  exception when sqlstate '22023' then
    v_rejected:=true;
  end;
  if not v_rejected then raise exception 'Signup with the superseded Privacy Notice version must be rejected'; end if;

  v_rejected:=false;
  begin
    insert into auth.users(id,raw_user_meta_data)
    values('10000000-0000-4000-8000-000000000004',jsonb_build_object('timovo_consent',jsonb_build_object(
      'age_confirmed',true,'terms_accepted',true,
      'terms_version','tampered-version',
      'privacy_version','timovo-privacy-2026-12-23'
    )));
  exception when sqlstate '22023' then
    v_rejected:=true;
  end;
  if not v_rejected then raise exception 'Signup with an unknown Terms version must be rejected'; end if;

  insert into public.timovo_account_consents(user_id,terms_version,privacy_version,age_confirmed,marketing_opt_in,accepted_at)
  values(v_existing_user,'timovo-terms-2026-12-14','timovo-privacy-2026-12-14',true,true,now()-interval '10 days');

  perform set_config('request.jwt.claim.sub',v_existing_user::text,true);
  perform set_config('timovo.test_session_active','true',true);
  perform public.timovo_accept_existing_account_consent(true,true,'timovo-terms-2026-12-14','timovo-privacy-2026-12-23');
  select * into v_row from public.timovo_account_consents where user_id=v_existing_user;
  if v_row.privacy_version<>'timovo-privacy-2026-12-23' or v_row.terms_version<>'timovo-terms-2026-12-14' or not v_row.marketing_opt_in then
    raise exception 'Existing account re-consent must update versions and preserve marketing preference';
  end if;

  v_rejected:=false;
  begin
    perform public.timovo_accept_existing_account_consent(true,true,'timovo-terms-2026-12-14','timovo-privacy-2026-12-14');
  exception when sqlstate '22023' then
    v_rejected:=true;
  end;
  if not v_rejected then raise exception 'Existing-account RPC must reject superseded Privacy Notice version'; end if;

  perform set_config('timovo.test_session_active','false',true);
  v_rejected:=false;
  begin
    perform public.timovo_accept_existing_account_consent(true,true,'timovo-terms-2026-12-14','timovo-privacy-2026-12-23');
  exception when insufficient_privilege then
    v_rejected:=true;
  end;
  if not v_rejected then raise exception 'Existing-account consent must require an active TIMOVO session'; end if;
end
$test$;
