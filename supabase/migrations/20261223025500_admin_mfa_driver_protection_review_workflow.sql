revoke insert,update,delete on public.driver_cancellation_reviews from authenticated;
revoke insert,update,delete on public.driver_payment_disputes from authenticated;
drop policy if exists admin_manage_cancellation_reviews on public.driver_cancellation_reviews;
drop policy if exists admin_manage_payment_disputes on public.driver_payment_disputes;
create or replace function public.admin_list_driver_cancellation_reviews(p_limit integer default 50)
returns setof public.driver_cancellation_reviews language plpgsql security definer set search_path=''
as $function$
begin
 if not private.timovo_session_is_active() then raise exception 'TIMOVO session is no longer active. Sign in again.' using errcode='42501'; end if;
 if auth.uid() is null or not exists(select 1 from public.admin_users a where a.user_id=auth.uid()) or coalesce(auth.jwt()->>'aal','aal1')<>'aal2' then raise exception 'Administrator MFA required' using errcode='42501'; end if;
 return query select r.* from public.driver_cancellation_reviews r order by case when r.review_status in ('pending','needs_more_information') then 0 else 1 end,r.created_at asc limit greatest(1,least(coalesce(p_limit,50),100));
end;$function$;
revoke all on function public.admin_list_driver_cancellation_reviews(integer) from public,anon;
grant execute on function public.admin_list_driver_cancellation_reviews(integer) to authenticated;
create or replace function public.admin_review_driver_cancellation(p_booking_id uuid,p_review_status text,p_admin_note text)
returns void language plpgsql security definer set search_path=''
as $function$
begin
 if not private.timovo_session_is_active() then raise exception 'TIMOVO session is no longer active. Sign in again.' using errcode='42501'; end if;
 if auth.uid() is null or not exists(select 1 from public.admin_users a where a.user_id=auth.uid()) or coalesce(auth.jwt()->>'aal','aal1')<>'aal2' then raise exception 'Administrator MFA required' using errcode='42501'; end if;
 if p_review_status not in ('reviewed_driver_protected','reviewed_no_compensation','needs_more_information') then raise exception 'Invalid cancellation review outcome'; end if;
 if char_length(btrim(coalesce(p_admin_note,'')))<5 or char_length(btrim(p_admin_note))>500 then raise exception 'A review note between 5 and 500 characters is required'; end if;
 update public.driver_cancellation_reviews set review_status=p_review_status,admin_note=btrim(p_admin_note),reviewed_by=auth.uid(),reviewed_at=now() where booking_id=p_booking_id and review_status in ('pending','needs_more_information');
 if not found then raise exception 'Cancellation review is no longer awaiting a decision'; end if;
end;$function$;
revoke all on function public.admin_review_driver_cancellation(uuid,text,text) from public,anon;
grant execute on function public.admin_review_driver_cancellation(uuid,text,text) to authenticated;
create or replace function public.admin_list_driver_payment_disputes(p_limit integer default 50)
returns setof public.driver_payment_disputes language plpgsql security definer set search_path=''
as $function$
begin
 if not private.timovo_session_is_active() then raise exception 'TIMOVO session is no longer active. Sign in again.' using errcode='42501'; end if;
 if auth.uid() is null or not exists(select 1 from public.admin_users a where a.user_id=auth.uid()) or coalesce(auth.jwt()->>'aal','aal1')<>'aal2' then raise exception 'Administrator MFA required' using errcode='42501'; end if;
 return query select d.* from public.driver_payment_disputes d order by case when d.status in ('open','needs_information','investigating') then 0 else 1 end,d.created_at asc limit greatest(1,least(coalesce(p_limit,50),100));
end;$function$;
revoke all on function public.admin_list_driver_payment_disputes(integer) from public,anon;
grant execute on function public.admin_list_driver_payment_disputes(integer) to authenticated;
