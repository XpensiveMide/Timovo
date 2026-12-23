create table if not exists public.fairfare_fuel_price_history (
  id uuid primary key default gen_random_uuid(),
  fuel_price_id uuid not null,
  action text not null check (action in ('INSERT','UPDATE','DELETE')),
  old_record jsonb,
  new_record jsonb,
  changed_by uuid references auth.users(id) on delete set null,
  actor_aal text,
  occurred_at timestamptz not null default clock_timestamp(),
  constraint airfare_fuel_history_payload_check check (
    (action = 'INSERT' and old_record is null and new_record is not null) or
    (action = 'UPDATE' and old_record is not null and new_record is not null) or
    (action = 'DELETE' and old_record is not null and new_record is null)
  )
);

comment on table public.fairfare_fuel_price_history is
  'Append-only audit history for verified FairFare market fuel price changes.';

create index if not exists idx_fairfare_fuel_history_price_time
  on public.fairfare_fuel_price_history (fuel_price_id, occurred_at desc);

create index if not exists idx_fairfare_fuel_history_time
  on public.fairfare_fuel_price_history (occurred_at desc);

alter table public.fairfare_fuel_price_history enable row level security;

revoke all on table public.fairfare_fuel_price_history from anon, authenticated;
grant select on table public.fairfare_fuel_price_history to authenticated;

drop policy if exists "TIMOVO admins with MFA can read FairFare fuel history"
  on public.fairfare_fuel_price_history;
create policy "TIMOVO admins with MFA can read FairFare fuel history"
  on public.fairfare_fuel_price_history
  as permissive
  for select
  to authenticated
  using (
    coalesce((select auth.jwt() ->> 'aal'), 'aal1') = 'aal2'
    and exists (
      select 1 from public.admin_users a
      where a.user_id = (select auth.uid())
    )
    and private.timovo_session_is_active()
  );

create or replace function public.fairfare_log_fuel_price_change()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_op = 'UPDATE' and to_jsonb(old) is not distinct from to_jsonb(new) then
    return new;
  end if;

  if tg_op = 'INSERT' then
    insert into public.fairfare_fuel_price_history
      (fuel_price_id, action, old_record, new_record, changed_by, actor_aal)
    values
      (new.id, 'INSERT', null, to_jsonb(new), auth.uid(), auth.jwt() ->> 'aal');
    return new;
  elsif tg_op = 'UPDATE' then
    insert into public.fairfare_fuel_price_history
      (fuel_price_id, action, old_record, new_record, changed_by, actor_aal)
    values
      (new.id, 'UPDATE', to_jsonb(old), to_jsonb(new), auth.uid(), auth.jwt() ->> 'aal');
    return new;
  elsif tg_op = 'DELETE' then
    insert into public.fairfare_fuel_price_history
      (fuel_price_id, action, old_record, new_record, changed_by, actor_aal)
    values
      (old.id, 'DELETE', to_jsonb(old), null, auth.uid(), auth.jwt() ->> 'aal');
    return old;
  end if;
  return null;
end;
$$;

revoke all on function public.fairfare_log_fuel_price_change() from public, anon, authenticated;

drop trigger if exists trg_fairfare_fuel_price_audit on public.fairfare_fuel_prices;
create trigger trg_fairfare_fuel_price_audit
after insert or update or delete on public.fairfare_fuel_prices
for each row execute function public.fairfare_log_fuel_price_change();
