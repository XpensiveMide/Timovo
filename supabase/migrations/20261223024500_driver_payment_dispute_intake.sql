create table if not exists public.driver_payment_disputes (
  id uuid primary key default gen_random_uuid(),
  booking_id uuid not null references public.bookings(id) on delete restrict,
  driver_id uuid not null references public.drivers(id) on delete restrict,
  issue_type text not null check (issue_type in ('fare_not_received','amount_mismatch','platform_fee_mismatch','cash_payment_dispute','refund_or_deduction_dispute','other')),
  disputed_amount numeric(12,2) check (disputed_amount is null or disputed_amount > 0),
  description text not null check (char_length(btrim(description)) between 10 and 1500),
  status text not null default 'open' check (status in ('open','investigating','resolved_driver_paid','resolved_no_adjustment','needs_information')),
  resolution_note text,
  resolved_by uuid references public.admin_users(user_id),
  resolved_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists driver_payment_disputes_driver_created_idx on public.driver_payment_disputes(driver_id,created_at desc);
create index if not exists driver_payment_disputes_status_created_idx on public.driver_payment_disputes(status,created_at asc);
alter table public.driver_payment_disputes enable row level security;
revoke all on public.driver_payment_disputes from public,anon,authenticated;
grant select,insert,update on public.driver_payment_disputes to authenticated;
drop policy if exists driver_read_own_payment_disputes on public.driver_payment_disputes;
create policy driver_read_own_payment_disputes on public.driver_payment_disputes
for select to authenticated using (driver_id=(select auth.uid()));
drop policy if exists admin_manage_payment_disputes on public.driver_payment_disputes;
create policy admin_manage_payment_disputes on public.driver_payment_disputes
for all to authenticated using (exists(select 1 from public.admin_users a where a.user_id=(select auth.uid())))
with check (exists(select 1 from public.admin_users a where a.user_id=(select auth.uid())));
create or replace function public.driver_open_payment_dispute(p_booking_id uuid,p_issue_type text,p_disputed_amount numeric,p_description text)
returns uuid language plpgsql security definer set search_path=''
as $function$
declare v_driver uuid:=auth.uid(); v_id uuid;
begin
 if not private.timovo_session_is_active() then raise exception 'TIMOVO session is no longer active. Sign in again.' using errcode='42501'; end if;
 if v_driver is null or exists(select 1 from public.admin_users a where a.user_id=v_driver)
    or not exists(select 1 from public.drivers d where d.id=v_driver) then
   raise exception 'Only a signed-in driver can open a payment dispute' using errcode='42501';
 end if;
 if p_issue_type not in ('fare_not_received','amount_mismatch','platform_fee_mismatch','cash_payment_dispute','refund_or_deduction_dispute','other') then raise exception 'Choose a valid payment issue type'; end if;
 if char_length(btrim(coalesce(p_description,''))) not between 10 and 1500 then raise exception 'Explain the payment issue in 10 to 1500 characters'; end if;
 if p_disputed_amount is not null and p_disputed_amount<=0 then raise exception 'Disputed amount must be positive'; end if;
 if not exists(select 1 from public.bookings b where b.id=p_booking_id and b.driver_id=v_driver and b.status='completed') then raise exception 'You can open a payment dispute only for your completed trip'; end if;
 if exists(select 1 from public.driver_payment_disputes d where d.booking_id=p_booking_id and d.driver_id=v_driver and d.status in ('open','investigating','needs_information')) then raise exception 'An active payment dispute already exists for this trip'; end if;
 insert into public.driver_payment_disputes(booking_id,driver_id,issue_type,disputed_amount,description)
 values(p_booking_id,v_driver,p_issue_type,p_disputed_amount,btrim(p_description)) returning id into v_id;
 return v_id;
end;
$function$;
revoke all on function public.driver_open_payment_dispute(uuid,text,numeric,text) from public,anon;
grant execute on function public.driver_open_payment_dispute(uuid,text,numeric,text) to authenticated;
