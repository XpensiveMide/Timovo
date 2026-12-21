-- TIMOVO driver earnings accounting foundation.
-- Entries are written only by trusted server-side workflows/admin processes.
create table if not exists public.timovo_driver_earnings_ledger (
 id uuid primary key default gen_random_uuid(),
 driver_id uuid not null references public.drivers(id) on delete restrict,
 booking_id uuid references public.bookings(id) on delete restrict,
 entry_type text not null check (entry_type in ('trip_earning','adjustment','refund_reversal','payout_debit')),
 amount numeric(14,2) not null check (amount <> 0),
 currency text not null default 'NGN' check (currency = 'NGN'),
 idempotency_key text not null unique,
 description text not null default '' check (char_length(description) <= 300),
 created_at timestamptz not null default now()
);
create index if not exists timovo_driver_earnings_driver_created_idx
 on public.timovo_driver_earnings_ledger(driver_id,created_at desc);
create table if not exists public.timovo_driver_payout_requests (
 id uuid primary key default gen_random_uuid(),
 driver_id uuid not null references public.drivers(id) on delete restrict,
 amount numeric(14,2) not null check (amount >= 1000),
 currency text not null default 'NGN' check (currency = 'NGN'),
 status text not null default 'requested' check (status in ('requested','approved','processing','paid','rejected','failed','cancelled')),
 recipient_code text,
 provider_reference text unique,
 idempotency_key text not null unique,
 admin_note text check (admin_note is null or char_length(admin_note) <= 500),
 requested_at timestamptz not null default now(),
 processed_at timestamptz
);
create index if not exists timovo_driver_payout_requests_driver_created_idx
 on public.timovo_driver_payout_requests(driver_id,requested_at desc);
alter table public.timovo_driver_earnings_ledger enable row level security;
alter table public.timovo_driver_payout_requests enable row level security;
drop policy if exists "Drivers can read their own earnings" on public.timovo_driver_earnings_ledger;
create policy "Drivers can read their own earnings" on public.timovo_driver_earnings_ledger
 for select to authenticated using (driver_id=(select auth.uid()));
drop policy if exists "Drivers can read their own payout requests" on public.timovo_driver_payout_requests;
create policy "Drivers can read their own payout requests" on public.timovo_driver_payout_requests
 for select to authenticated using (driver_id=(select auth.uid()));
revoke all on public.timovo_driver_earnings_ledger from anon,authenticated;
revoke all on public.timovo_driver_payout_requests from anon,authenticated;
grant select on public.timovo_driver_earnings_ledger to authenticated;
grant select on public.timovo_driver_payout_requests to authenticated;
comment on table public.timovo_driver_earnings_ledger is
 'Append-only accounting ledger. Only trusted backend workflows may post earnings or reversals; client writes are revoked.';
comment on table public.timovo_driver_payout_requests is
 'Payout request audit trail. Does not itself initiate or confirm a bank transfer.';