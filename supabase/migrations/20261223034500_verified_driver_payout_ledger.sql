create table if not exists public.driver_payout_ledger (
  id uuid primary key default gen_random_uuid(),
  booking_id uuid not null references public.bookings(id) on delete restrict,
  driver_id uuid not null references public.drivers(id) on delete restrict,
  currency text not null default 'NGN' check (currency='NGN'),
  gross_fare numeric(14,2) not null check (gross_fare > 0),
  platform_fee numeric(14,2) not null check (platform_fee >= 0 and platform_fee <= gross_fare),
  driver_net numeric(14,2) generated always as (gross_fare-platform_fee) stored,
  provider text not null check (length(btrim(provider)) between 2 and 40),
  provider_reference text not null unique check (length(btrim(provider_reference)) between 5 and 180),
  provider_status text not null check (provider_status='success'),
  verified_at timestamptz not null,
  created_at timestamptz not null default now(),
  unique (booking_id)
);

alter table public.driver_payout_ledger enable row level security;
revoke all on public.driver_payout_ledger from anon, authenticated;
grant select on public.driver_payout_ledger to authenticated;
drop policy if exists driver_reads_own_payout_ledger on public.driver_payout_ledger;
create policy driver_reads_own_payout_ledger on public.driver_payout_ledger
for select to authenticated using (driver_id=auth.uid());
drop policy if exists admin_reads_payout_ledger on public.driver_payout_ledger;
create policy admin_reads_payout_ledger on public.driver_payout_ledger
for select to authenticated using (
  exists(select 1 from public.admin_users a where a.user_id=auth.uid())
);

create or replace function public.record_verified_driver_payout(
 p_booking_id uuid,
 p_driver_id uuid,
 p_gross_fare numeric,
 p_platform_fee numeric,
 p_provider text,
 p_provider_reference text,
 p_provider_status text,
 p_verified_at timestamptz
) returns uuid
language plpgsql security definer set search_path=''
as $$
declare v_id uuid;
begin
 if coalesce(auth.role(),'') <> 'service_role' then
   raise exception 'Only the verified payment webhook may record a driver payout' using errcode='42501';
 end if;
 if p_provider_status <> 'success' or p_verified_at is null or p_verified_at > now() + interval '5 minutes' then
   raise exception 'A successful, verified provider settlement is required';
 end if;
 if p_gross_fare is null or p_platform_fee is null or p_gross_fare <= 0 or p_platform_fee < 0 or p_platform_fee > p_gross_fare then
   raise exception 'Invalid payout amounts';
 end if;
 if not exists (
   select 1 from public.bookings b
   where b.id=p_booking_id and b.driver_id=p_driver_id
     and b.status='completed' and b.agreed_fare=p_gross_fare
 ) then
   raise exception 'Payout must match the assigned driver and completed booking fare';
 end if;
 insert into public.driver_payout_ledger(
   booking_id,driver_id,gross_fare,platform_fee,provider,provider_reference,
   provider_status,verified_at
 ) values (
   p_booking_id,p_driver_id,p_gross_fare,p_platform_fee,btrim(p_provider),
   btrim(p_provider_reference),p_provider_status,p_verified_at
 ) returning id into v_id;
 return v_id;
end;
$$;
revoke all on function public.record_verified_driver_payout(uuid,uuid,numeric,numeric,text,text,text,timestamptz) from public,anon,authenticated;
grant execute on function public.record_verified_driver_payout(uuid,uuid,numeric,numeric,text,text,text,timestamptz) to service_role;

create or replace function public.admin_review_driver_payment_dispute(
 p_dispute_id uuid,p_status text,p_resolution_note text,p_resolution_reference text default null
) returns void language plpgsql security definer set search_path=''
as $function$
declare v_dispute record; v_payout record;
begin
 if not private.timovo_session_is_active() then raise exception 'TIMOVO session is no longer active. Sign in again.' using errcode='42501'; end if;
 if auth.uid() is null or not exists(select 1 from public.admin_users a where a.user_id=auth.uid()) or coalesce(auth.jwt()->>'aal','aal1')<>'aal2' then raise exception 'Administrator MFA required' using errcode='42501'; end if;
 if p_status not in ('investigating','needs_information','resolved_no_adjustment','resolved_driver_paid') then raise exception 'Invalid payment dispute outcome'; end if;
 if char_length(btrim(coalesce(p_resolution_note,'')))<5 or char_length(btrim(p_resolution_note))>500 then raise exception 'A resolution note between 5 and 500 characters is required'; end if;
 select * into v_dispute from public.driver_payment_disputes where id=p_dispute_id and status in ('open','investigating','needs_information') for update;
 if not found then raise exception 'Payment dispute is no longer open for review'; end if;
 if p_status='resolved_driver_paid' then
   select * into v_payout from public.driver_payout_ledger
   where booking_id=v_dispute.booking_id and driver_id=v_dispute.driver_id
     and provider_status='success';
   if not found then raise exception 'No matching verified driver payout exists'; end if;
   if p_resolution_reference is not null and btrim(p_resolution_reference)<>v_payout.provider_reference then
     raise exception 'Payout reference does not match the verified ledger';
   end if;
 else
   v_payout := null;
 end if;
 update public.driver_payment_disputes
 set status=p_status,resolution_note=btrim(p_resolution_note),
     resolution_reference=case when p_status='resolved_driver_paid' then v_payout.provider_reference else null end,
     resolved_by=auth.uid(),
     resolved_at=case when p_status in ('resolved_no_adjustment','resolved_driver_paid') then now() else null end,
     updated_at=now()
 where id=p_dispute_id;
end;$function$;
revoke all on function public.admin_review_driver_payment_dispute(uuid,text,text,text) from public,anon;
grant execute on function public.admin_review_driver_payment_dispute(uuid,text,text,text) to authenticated;
