-- Enforce Supabase session revocation on direct authenticated table access.
-- This is a branch migration only; do not apply to production until RPCs and
-- service-role Edge Functions have also been fenced and tested.
--
-- Supabase JWTs include session_id. A session revoked by signOut({scope:'others'})
-- is removed from auth.sessions. Checking the live row makes old, still-unexpired
-- access-token JWTs fail protected database operations.

create or replace function private.timovo_session_is_active()
returns boolean
language plpgsql
stable
security definer
set search_path = pg_catalog
as $function$
declare
  v_user_id uuid;
  v_session_id uuid;
begin
  v_user_id := auth.uid();
  if v_user_id is null then
    return false;
  end if;

  begin
    v_session_id := nullif(auth.jwt() ->> 'session_id', '')::uuid;
  exception
    when invalid_text_representation then
      return false;
  end;

  if v_session_id is null then
    return false;
  end if;

  return exists (
    select 1
    from auth.sessions as s
    where s.id = v_session_id
      and s.user_id = v_user_id
  );
end;
$function$;

comment on function private.timovo_session_is_active() is
  'Returns true only when the authenticated JWT session_id still exists for auth.uid() in auth.sessions. Used by restrictive RLS policies to reject superseded sessions.';

revoke all on function private.timovo_session_is_active() from public, anon;
-- PostgreSQL requires schema USAGE as well as function EXECUTE for RLS callers.
-- This does not grant access to other private-schema functions or objects.
grant usage on schema private to authenticated;
grant execute on function private.timovo_session_is_active() to authenticated;


-- A user-scoped RPC lets authenticated Edge Functions ask PostgREST to validate
-- the caller's own JWT session before they perform service-role operations.
create or replace function public.timovo_validate_active_session()
returns boolean
language sql
stable
security invoker
set search_path = pg_catalog
as $function$
  select private.timovo_session_is_active();
$function$;

revoke all on function public.timovo_validate_active_session() from public, anon;
grant execute on function public.timovo_validate_active_session() to authenticated;

-- Restrictive policies are ANDed with existing permissive policies. They do not
-- grant access or replace ownership/participant/admin checks. Anonymous public
-- access and service_role operations are not affected by this authenticated-only
-- policy. Views and functions need separate review.
do $migration$
declare
  r record;
  v_policy_name text := 'timovo_require_active_auth_session';
  v_storage_objects regclass;
begin
  -- Resolve the optional Supabase Storage relation once. Avoid a direct
  -- 'storage.objects'::regclass cast: PostgreSQL may evaluate that cast even
  -- when a surrounding boolean condition would otherwise short-circuit.
  v_storage_objects := to_regclass('storage.objects');
  for r in
    select n.nspname as schema_name, c.relname as table_name
    from pg_class as c
    join pg_namespace as n on n.oid = c.relnamespace
    where n.nspname = 'public'
      and c.relkind in ('r', 'p')
      and c.relrowsecurity
    order by c.relname
  loop
    if not exists (
      select 1
      from pg_policies as p
      where p.schemaname = r.schema_name
        and p.tablename = r.table_name
        and p.policyname = v_policy_name
    ) then
      execute format(
        'create policy %I on %I.%I as restrictive for all to authenticated using ((select private.timovo_session_is_active())) with check ((select private.timovo_session_is_active()))',
        v_policy_name,
        r.schema_name,
        r.table_name
      );
    end if;
  end loop;
  -- Private uploads and authenticated profile-photo management must also
  -- reject revoked sessions. Public anonymous profile-photo reads stay public.
  if v_storage_objects is not null
     and exists (
       select 1 from pg_class c
       where c.oid = v_storage_objects
         and c.relrowsecurity
     )
     and not exists (
       select 1 from pg_policies p
       where p.schemaname = 'storage'
         and p.tablename = 'objects'
         and p.policyname = v_policy_name
     ) then
    execute format(
      'create policy %I on storage.objects as restrictive for all to authenticated using ((select private.timovo_session_is_active())) with check ((select private.timovo_session_is_active()))',
      v_policy_name
    );
  end if;
end;
$migration$;
