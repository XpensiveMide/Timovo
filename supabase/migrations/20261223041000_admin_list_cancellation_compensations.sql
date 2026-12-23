create or replace function public.admin_list_driver_cancellation_compensations(p_limit integer default 100)
returns setof public.driver_cancellation_compensations
language plpgsql security definer set search_path=''
as $$
begin
 if not private.timovo_session_is_active() then raise exception 'TIMOVO session is no longer active' using errcode='42501'; end if;
 if auth.uid() is null or not exists(select 1 from public.admin_users a where a.user_id=auth.uid()) or coalesce(auth.jwt()->>'aal','aal1')<>'aal2' then raise exception 'Administrator MFA required' using errcode='42501'; end if;
 return query select c.* from public.driver_cancellation_compensations c order by c.created_at desc limit greatest(1,least(coalesce(p_limit,100),200));
end;$$;
revoke all on function public.admin_list_driver_cancellation_compensations(integer) from public,anon;
grant execute on function public.admin_list_driver_cancellation_compensations(integer) to authenticated;