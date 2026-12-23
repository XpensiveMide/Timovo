create or replace function public.admin_review_driver_payment_dispute(
 p_dispute_id uuid,p_status text,p_resolution_note text,p_resolution_reference text default null
) returns void language plpgsql security definer set search_path=''
as $function$
begin
 if not private.timovo_session_is_active() then raise exception 'TIMOVO session is no longer active. Sign in again.' using errcode='42501'; end if;
 if auth.uid() is null or not exists(select 1 from public.admin_users a where a.user_id=auth.uid()) or coalesce(auth.jwt()->>'aal','aal1')<>'aal2' then raise exception 'Administrator MFA required' using errcode='42501'; end if;
 if p_status not in ('investigating','needs_information','resolved_no_adjustment') then raise exception 'Driver-paid closure is unavailable until TIMOVO has a verified payout record'; end if;
 if char_length(btrim(coalesce(p_resolution_note,'')))<5 or char_length(btrim(p_resolution_note))>500 then raise exception 'A resolution note between 5 and 500 characters is required'; end if;
 update public.driver_payment_disputes set status=p_status,resolution_note=btrim(p_resolution_note),resolution_reference=null,resolved_by=auth.uid(),resolved_at=case when p_status='resolved_no_adjustment' then now() else null end,updated_at=now()
 where id=p_dispute_id and status in ('open','investigating','needs_information');
 if not found then raise exception 'Payment dispute is no longer open for review'; end if;
end;$function$;
revoke all on function public.admin_review_driver_payment_dispute(uuid,text,text,text) from public,anon;
grant execute on function public.admin_review_driver_payment_dispute(uuid,text,text,text) to authenticated;
