-- Ensure every existing driver-eligibility caller also verifies that the latest
-- approved identity and licence files still exist in the correct private Storage
-- folder. This closes the gap between document review and online/dispatch checks.
begin;

create or replace function public.driver_has_current_license(p_driver_id uuid)
returns boolean
language sql
stable
security definer
set search_path to 'pg_catalog'
as $function$
  select coalesce(
    public.driver_has_current_driver_documents(p_driver_id),
    false
  );
$function$;

-- The detailed document helper is an internal predicate. Callers use the
-- established driver_has_current_license RPC/helper, not this lower-level API.
revoke all on function public.driver_has_current_driver_documents(uuid)
  from public, anon, authenticated;

revoke all on function public.driver_has_current_license(uuid)
  from public, anon;
grant execute on function public.driver_has_current_license(uuid)
  to authenticated;

commit;
