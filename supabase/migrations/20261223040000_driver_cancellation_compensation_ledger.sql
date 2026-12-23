create table if not exists public.driver_cancellation_compensations (
 id uuid primary key default gen_random_uuid(),
 review_id uuid not null unique references public.driver_cancellation_reviews(id) on delete restrict,
 booking_id uuid not null unique references public.bookings(id) on delete restrict,
 driver_id uuid not null references public.drivers(id) on delete restrict,
 amount numeric(14,2) not null check(amount>0),
 currency text not null default 'NGN' check(currency='NGN'),
 decision_status text not null check(decision_status in ('approved','declined','paid')),
 decision_note text not null check(char_length(btrim(decision_note)) between 5 and 500),
 decided_by uuid not null references public.admin_users(user_id),
 decided_at timestamptz not null default now(),
 provider text,
 provider_reference text unique,
 provider_status text,
 paid_at timestamptz,
 created_at timestamptz not null default now(),
 check (
  (decision_status='paid' and provider is not null and provider_reference is not null and provider_status='success' and paid_at is not null)
  or
  (decision_status<>'paid' and provider is null and provider_reference is null and provider_status is null and paid_at is null)
 )
);
alter table public.driver_cancellation_compensations enable row level security;
revoke all on public.driver_cancellation_compensations from public,anon,authenticated;
grant select on public.driver_cancellation_compensations to authenticated;
create policy driver_reads_own_cancellation_compensation on public.driver_cancellation_compensations
 for select to authenticated using(driver_id=auth.uid());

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
   values(p_review_id,v_review.booking_id,v_review.driver_id,1,'declined',btrim(p_note),auth.uid()) returning id into v_id;
   update public.driver_cancellation_reviews set review_status='reviewed_no_compensation',admin_note=btrim(p_note),reviewed_by=auth.uid(),reviewed_at=now() where id=p_review_id;
 end if;
 return v_id;
end;$$;
revoke all on function public.admin_decide_driver_cancellation_compensation(uuid,numeric,text,text) from public,anon;
grant execute on function public.admin_decide_driver_cancellation_compensation(uuid,numeric,text,text) to authenticated;

create or replace function public.record_verified_driver_cancellation_compensation(
 p_compensation_id uuid,p_provider text,p_provider_reference text,p_provider_status text,p_paid_at timestamptz
) returns void language plpgsql security definer set search_path=''
as $$
begin
 if coalesce(auth.role(),'')<>'service_role' then raise exception 'Only verified payment webhook may record compensation' using errcode='42501'; end if;
 if p_provider_status<>'success' or p_paid_at is null or p_paid_at>now()+interval '5 minutes' then raise exception 'Successful verified transfer required'; end if;
 update public.driver_cancellation_compensations
 set decision_status='paid',provider=btrim(p_provider),provider_reference=btrim(p_provider_reference),provider_status='success',paid_at=p_paid_at
 where id=p_compensation_id and decision_status='approved' and provider_reference is null
   and length(btrim(coalesce(p_provider,''))) between 2 and 40
   and length(btrim(coalesce(p_provider_reference,''))) between 5 and 180;
 if not found then raise exception 'Approved unpaid compensation not found or reference already used'; end if;
end;$$;
revoke all on function public.record_verified_driver_cancellation_compensation(uuid,text,text,text,timestamptz) from public,anon,authenticated;
grant execute on function public.record_verified_driver_cancellation_compensation(uuid,text,text,text,timestamptz) to service_role;