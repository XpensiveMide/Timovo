-- Run only after both TIMOVO single-session migrations in a disposable database.
do $test$
declare
  v_unguarded integer;
begin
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

  select count(*) into v_unguarded
  from pg_proc p
  join pg_namespace n on n.oid=p.pronamespace
  where n.nspname='public'
    and p.prosecdef
    and has_function_privilege('authenticated',p.oid,'EXECUTE')
    and p.proname <> 'get_public_trip_share'
    and position('private.timovo_session_is_active' in pg_get_functiondef(p.oid))=0;

  if v_unguarded <> 0 then
    raise exception 'Found % authenticated-callable SECURITY DEFINER RPCs without live-session checks',v_unguarded;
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

  if exists (
    select 1
    from pg_class c
    join pg_namespace n on n.oid=c.relnamespace
    where n.nspname='public' and c.relkind in ('r','p') and c.relrowsecurity
      and not exists (
        select 1 from pg_policies p
        where p.schemaname='public' and p.tablename=c.relname
          and p.policyname='timovo_require_active_auth_session'
          and p.permissive='RESTRICTIVE'
          and 'authenticated'=any(p.roles)
      )
  ) then
    raise exception 'At least one RLS-enabled public table lacks the restrictive session policy';
  end if;
end;
$test$;
