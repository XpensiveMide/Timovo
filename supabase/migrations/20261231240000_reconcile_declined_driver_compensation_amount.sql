-- Forward repair for the 20261223040500 version collision. Keep the
-- FairFare readiness function and the declined-compensation correction
-- independently recoverable even if migration history recorded only one file.
alter table public.driver_cancellation_compensations
  alter column amount drop not null;

alter table public.driver_cancellation_compensations
  drop constraint if exists driver_cancellation_compensations_amount_check;

-- Repair historical placeholder amounts before enforcing the corrected invariant.
update public.driver_cancellation_compensations
set amount = null
where decision_status = 'declined';

alter table public.driver_cancellation_compensations
  drop constraint if exists driver_cancellation_compensation_amount_valid;

alter table public.driver_cancellation_compensations
  add constraint driver_cancellation_compensation_amount_valid check (
    (decision_status='declined' and amount is null)
    or (decision_status in ('approved','paid') and amount is not null and amount>0)
  );

create or replace function public.admin_decide_driver_cancellation_compensation(
  p_review_id uuid,p_amount numeric,p_decision text,p_note text
) returns uuid language plpgsql security definer set search_path=''
as $$
declare v_review public.driver_cancellation_reviews%rowtype; v_id uuid;
begin
 if not private.timovo_session_is_active() then raise exception 'TIMOVO session is no longer active' using errcode='42501'; end if;
 if auth.uid() is null or not exists(select 1 from public.admin_users a where a.user_id=auth.uid()) or coalesce(auth.jwt()->>'aal','aal1')<>'aal2' then raise exception 'Administrator MFA required' using errcode='42501'; end if;
 if p_decision not in ('approved','declined') then raise exception 'Decision must be approved or declined'; end if;
 if char_length(btrim(coalesce(p_note,'')))<5 or char_length(btrim(p_note))>500 then raise exception 'A decision note between 5 and 500 characters is required'; end if;
 if p_decision='approved' and (p_amount is null or p_amount<=0 or p_amount>10000000) then raise exception 'Approved compensation amount is invalid'; end if;
 select * into v_review from public.driver_cancellation_reviews where id=p_review_id for update;
 if not found or v_review.review_status not in ('pending','needs_more_information') then raise exception 'Cancellation review is not awaiting a decision'; end if;
 if exists(select 1 from public.driver_cancellation_compensations where review_id=p_review_id) then raise exception 'A compensation decision already exists'; end if;
 if p_decision='approved' then
   insert into public.driver_cancellation_compensations(review_id,booking_id,driver_id,amount,decision_status,decision_note,decided_by)
   values(p_review_id,v_review.booking_id,v_review.driver_id,p_amount,'approved',btrim(p_note),auth.uid()) returning id into v_id;
   update public.driver_cancellation_reviews set review_status='reviewed_driver_protected',admin_note=btrim(p_note),reviewed_by=auth.uid(),reviewed_at=now() where id=p_review_id;
 else
   insert into public.driver_cancellation_compensations(review_id,booking_id,driver_id,amount,decision_status,decision_note,decided_by)
   values(p_review_id,v_review.booking_id,v_review.driver_id,null,'declined',btrim(p_note),auth.uid()) returning id into v_id;
   update public.driver_cancellation_reviews set review_status='reviewed_no_compensation',admin_note=btrim(p_note),reviewed_by=auth.uid(),reviewed_at=now() where id=p_review_id;
 end if;
 return v_id;
end;$$;
