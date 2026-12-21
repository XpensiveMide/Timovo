-- Private verified Paystack recipient mapping. Raw account numbers are never stored.
create table if not exists public.timovo_driver_payout_recipients (
 driver_id uuid primary key references public.drivers(id) on delete restrict,
 provider text not null default 'paystack' check(provider='paystack'),
 recipient_code text not null unique,
 bank_code text not null,
 bank_name text not null check(char_length(bank_name) between 1 and 120),
 account_name text not null check(char_length(account_name) between 1 and 160),
 account_last4 text not null check(account_last4 ~ '^[0-9]{4}$'),
 currency text not null default 'NGN' check(currency='NGN'),
 verified_at timestamptz not null default now(),
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now()
);
alter table public.timovo_driver_payout_recipients enable row level security;
drop policy if exists "Drivers can read own payout recipient summary" on public.timovo_driver_payout_recipients;
create policy "Drivers can read own payout recipient summary" on public.timovo_driver_payout_recipients
 for select to authenticated using(driver_id=(select auth.uid()));
revoke all on public.timovo_driver_payout_recipients from public,anon,authenticated;
grant select on public.timovo_driver_payout_recipients to authenticated;
comment on table public.timovo_driver_payout_recipients is
 'Private Paystack transfer recipient mapping. Stores provider recipient code and masked account details only; raw account number is never persisted.';
