create table if not exists public.driver_payout_recipients (
 id uuid primary key default gen_random_uuid(),
 driver_id uuid not null unique references public.drivers(id) on delete restrict,
 provider text not null default 'paystack' check(provider='paystack'),
 recipient_code text not null unique,
 bank_code text not null,
 bank_name text not null,
 account_name text not null,
 account_number_last4 text not null check(account_number_last4 ~ '^[0-9]{4}$'),
 currency text not null default 'NGN' check(currency='NGN'),
 status text not null default 'active' check(status in ('active','disabled')),
 confirmed_by_driver_at timestamptz not null,
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now()
);
alter table public.driver_payout_recipients enable row level security;
revoke all on public.driver_payout_recipients from public,anon;
grant select on public.driver_payout_recipients to authenticated;
create policy driver_reads_own_payout_recipient on public.driver_payout_recipients
 for select to authenticated using(driver_id=auth.uid());
create policy admin_reads_payout_recipients on public.driver_payout_recipients
 for select to authenticated using(exists(select 1 from public.admin_users a where a.user_id=auth.uid()));
revoke insert,update,delete on public.driver_payout_recipients from authenticated;

create or replace function public.store_paystack_driver_recipient(
 p_driver_id uuid,p_recipient_code text,p_bank_code text,p_bank_name text,
 p_account_name text,p_account_number_last4 text
) returns void language plpgsql security definer set search_path=''
as $$
begin
 if coalesce(auth.role(),'')<>'service_role' then raise exception 'Server-side Paystack recipient creation required' using errcode='42501'; end if;
 if p_recipient_code !~ '^RCP_[A-Za-z0-9]+$' or p_bank_code !~ '^[A-Za-z0-9_-]{2,20}$'
  or length(trim(p_bank_name))<2 or length(trim(p_account_name))<2
  or p_account_number_last4 !~ '^[0-9]{4}$' then raise exception 'Invalid verified recipient details'; end if;
 insert into public.driver_payout_recipients(driver_id,recipient_code,bank_code,bank_name,account_name,account_number_last4,confirmed_by_driver_at)
 values(p_driver_id,p_recipient_code,p_bank_code,left(trim(p_bank_name),100),left(trim(p_account_name),120),p_account_number_last4,now())
 on conflict(driver_id) do update set recipient_code=excluded.recipient_code,bank_code=excluded.bank_code,
 bank_name=excluded.bank_name,account_name=excluded.account_name,account_number_last4=excluded.account_number_last4,
 status='active',confirmed_by_driver_at=now(),updated_at=now();
end;$$;
revoke all on function public.store_paystack_driver_recipient(uuid,text,text,text,text,text) from public,anon,authenticated;
grant execute on function public.store_paystack_driver_recipient(uuid,text,text,text,text,text) to service_role;
