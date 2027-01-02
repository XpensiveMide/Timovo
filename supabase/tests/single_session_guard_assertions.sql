-- Run only after both TIMOVO single-session migrations in a disposable database.
do $test$
declare
  v_unguarded integer;
  v_unguarded_details text;
begin
  -- Supabase auth.sessions.user_id references auth.users(id).
  insert into auth.users(id,aud,role,email)
  values
    ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','authenticated','authenticated','timovo-session-a@example.invalid'),
    ('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb','authenticated','authenticated','timovo-session-b@example.invalid')
  on conflict (id) do nothing;

  -- Exercise live, revoked, and mismatched-owner session decisions.
  insert into auth.sessions(id,user_id)
  values ('11111111-1111-4111-8111-111111111111','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa')
  on conflict (id) do update set user_id=excluded.user_id;
  perform set_config('request.jwt.claim.sub','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',true);
  perform set_config('request.jwt.claims','{"session_id":"11111111-1111-4111-8111-111111111111"}',true);
  if not private.timovo_session_is_active() then
    raise exception 'A matching live session was rejected';
  end if;

  -- Fixture-only SQL SECURITY DEFINER functions are exercised dynamically:
  -- this same assertion file also runs against the real production schema,
  -- where these synthetic functions intentionally do not exist.
  if to_regprocedure('public.fixture_sql_scalar()') is not null then
    execute 'select public.fixture_sql_scalar()' into v_unguarded;
    if v_unguarded <> 42 then
      raise exception 'A guarded scalar SQL SECURITY DEFINER function returned an incorrect value';
    end if;
  end if;
  if to_regprocedure('public.fixture_sql_setof()') is not null then
    execute 'select count(*) from public.fixture_sql_setof()'
      into v_unguarded;
    if v_unguarded <> 2 then
      raise exception 'A guarded SETOF SQL SECURITY DEFINER function returned incorrect rows';
    end if;
  end if;
  if to_regprocedure('public.fixture_sql_table()') is not null then
    execute 'select count(*) from public.fixture_sql_table() where result = 42'
      into v_unguarded;
    if v_unguarded <> 1 then
      raise exception 'A guarded TABLE SQL SECURITY DEFINER function returned incorrect rows';
    end if;
  end if;

  delete from auth.sessions where id='11111111-1111-4111-8111-111111111111';
  if private.timovo_session_is_active() then
    raise exception 'A revoked session was accepted';
  end if;

  insert into auth.sessions(id,user_id)
  values ('11111111-1111-4111-8111-111111111111','bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb')
  on conflict (id) do update set user_id=excluded.user_id;
  if private.timovo_session_is_active() then
    raise exception 'A session belonging to another user was accepted';
  end if;
  delete from auth.sessions where id='11111111-1111-4111-8111-111111111111';
  delete from auth.users where id in ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb');
  perform set_config('request.jwt.claim.sub','',true);
  perform set_config('request.jwt.claims','{}',true);

  if to_regprocedure('private.timovo_session_is_active()') is null then
    raise exception 'Missing private session helper';
  end if;
  if to_regprocedure('public.timovo_validate_active_session()') is null then
    raise exception 'Missing authenticated session validation RPC';
  end if;
  if not has_schema_privilege('authenticated','private','USAGE')
     or not has_function_privilege('authenticated','private.timovo_session_is_active()','EXECUTE') then
    raise exception 'Authenticated role cannot execute the private session helper';
  end if;
  if has_function_privilege('anon','public.timovo_validate_active_session()','EXECUTE') then
    raise exception 'Anonymous role must not execute the session validation RPC';
  end if;

  select count(*), string_agg(format('%I(%s) [language=%s]', p.proname, pg_get_function_identity_arguments(p.oid), l.lanname), ', ' order by p.proname)
    into v_unguarded, v_unguarded_details
  from pg_proc p
  join pg_namespace n on n.oid=p.pronamespace
  join pg_language l on l.oid=p.prolang
  where n.nspname='public'
    and p.prosecdef
    and has_function_privilege('authenticated',p.oid,'EXECUTE')
    and p.proname <> 'get_public_trip_share'
    -- Trigger handlers are not RPC entry points. Some hosted auth/storage
    -- triggers are absent from the schema-only CI snapshot, so identify them
    -- by their trigger return type rather than pg_trigger visibility alone.
    and p.prorettype <> 'trigger'::regtype
    and not exists (select 1 from pg_trigger t where t.tgfoid = p.oid and not t.tgisinternal)
    and position('private.timovo_session_is_active' in pg_get_functiondef(p.oid))=0;

  if v_unguarded <> 0 then
    raise exception 'Found % authenticated-callable SECURITY DEFINER RPCs without live-session checks: %',v_unguarded,v_unguarded_details;
  end if;

  if position('private.timovo_session_is_active' in pg_get_functiondef('public.get_public_trip_share(text)'::regprocedure)) > 0 then
    raise exception 'Public bearer-token trip-share endpoint must remain usable without login';
  end if;

  if not exists (
    select 1 from pg_policies
    where schemaname='storage' and tablename='objects'
      and policyname='timovo_require_active_auth_session'
      and permissive='RESTRICTIVE'
      and 'authenticated'=any(roles)
  ) then
    raise exception 'Missing restrictive Storage session policy';
  end if;

  select string_agg(format('%I', c.relname), ', ' order by c.relname)
    into v_unguarded_details
  from pg_class c
  join pg_namespace n on n.oid=c.relnamespace
  where n.nspname='public' and c.relkind in ('r','p') and c.relrowsecurity
    and not exists (
      select 1 from pg_policies p
      where p.schemaname='public' and p.tablename=c.relname
        and p.policyname='timovo_require_active_auth_session'
        and p.permissive='RESTRICTIVE'
        and 'authenticated'=any(p.roles)
    );
  if v_unguarded_details is not null then
    raise exception 'RLS-enabled public tables lack restrictive session policy: %', v_unguarded_details;
  end if;
end;
$test$;
