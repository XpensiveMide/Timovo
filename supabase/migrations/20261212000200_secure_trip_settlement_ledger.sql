-- TIMOVO: server-only trip settlement and append-only financial journal.
-- This migration is intentionally branch-only. Do not apply to production until
-- an isolated staging project and provider sandbox tests are available.

create table if not exists public.timovo_trip_settlements (
  id uuid primary key default gen_random_uuid(),
  booking_id uuid not null unique references public.bookings(id) on delete restrict,
  payment_attempt_id uuid not null unique references public.trip_payment_attempts(id) on delete restrict,
  customer_id uuid not null references auth.users(id) on delete restrict,
  driver_id uuid not null references public.drivers(id) on delete restrict,
  currency text not null default 'NGN' check (currency = 'NGN'),
  gross_kobo bigint not null check (gross_kobo > 0),
  commission_rate_bps integer not null default 1000 check (commission_rate_bps = 1000),
  commission_kobo bigint not null check (commission_kobo >= 0),
  driver_earnings_kobo bigint not null check (driver_earnings_kobo >= 0),
  amount_refunded_kobo bigint not null default 0 check (amount_refunded_kobo >= 0 and amount_refunded_kobo <= gross_kobo),
  commission_reversed_kobo bigint not null default 0 check (commission_reversed_kobo >= 0 and commission_reversed_kobo <= commission_kobo),
  driver_earnings_reversed_kobo bigint not null default 0 check (driver_earnings_reversed_kobo >= 0 and driver_earnings_reversed_kobo <= driver_earnings_kobo),
  state text not null default 'funds_held'
    check (state in ('funds_held','payable','partially_refunded','refunded','held_for_review')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  settled_at timestamptz,
  constraint timovo_settlement_allocation_balances
    check (commission_kobo + driver_earnings_kobo = gross_kobo)
);

create table if not exists public.timovo_financial_journal_batches (
  id uuid primary key default gen_random_uuid(),
  idempotency_key text not null unique,
  event_type text not null check (event_type in (
    'payment_collected','refund_before_completion','trip_completed',
    'refund_after_completion'
  )),
  booking_id uuid not null references public.bookings(id) on delete restrict,
  payment_attempt_id uuid not null references public.trip_payment_attempts(id) on delete restrict,
  currency text not null default 'NGN' check (currency = 'NGN'),
  created_at timestamptz not null default now()
);

create table if not exists public.timovo_financial_ledger_entries (
  batch_id uuid not null references public.timovo_financial_journal_batches(id) on delete restrict,
  line_number smallint not null check (line_number > 0),
  account_code text not null check (account_code in (
    'paystack_clearing','customer_funds_held','unapplied_funds_held',
    'timovo_commission_revenue','driver_payable'
  )),
  driver_id uuid references public.drivers(id) on delete restrict,
  debit_kobo bigint not null default 0 check (debit_kobo >= 0),
  credit_kobo bigint not null default 0 check (credit_kobo >= 0),
  created_at timestamptz not null default now(),
  primary key (batch_id,line_number),
  check ((debit_kobo > 0 and credit_kobo = 0) or (credit_kobo > 0 and debit_kobo = 0)),
  check ((account_code = 'driver_payable' and driver_id is not null)
      or (account_code <> 'driver_payable' and driver_id is null))
);

create table if not exists public.timovo_financial_reconciliation_alerts (
  id uuid primary key default gen_random_uuid(),
  booking_id uuid references public.bookings(id) on delete restrict,
  payment_attempt_id uuid references public.trip_payment_attempts(id) on delete restrict,
  alert_code text not null,
  details jsonb not null default '{}'::jsonb,
  resolved_at timestamptz,
  created_at timestamptz not null default now()
);

create index if not exists timovo_settlements_state_created_idx
  on public.timovo_trip_settlements(state,created_at desc);
create index if not exists timovo_financial_alerts_unresolved_idx
  on public.timovo_financial_reconciliation_alerts(created_at desc)
  where resolved_at is null;
create index if not exists timovo_financial_ledger_account_idx
  on public.timovo_financial_ledger_entries(account_code,created_at desc);

alter table public.timovo_trip_settlements enable row level security;
alter table public.timovo_financial_journal_batches enable row level security;
alter table public.timovo_financial_ledger_entries enable row level security;
alter table public.timovo_financial_reconciliation_alerts enable row level security;

revoke all on public.timovo_trip_settlements from public, anon, authenticated;
revoke all on public.timovo_financial_journal_batches from public, anon, authenticated;
revoke all on public.timovo_financial_ledger_entries from public, anon, authenticated;
revoke all on public.timovo_financial_reconciliation_alerts from public, anon, authenticated;
grant select on public.timovo_trip_settlements to service_role;
grant select on public.timovo_financial_journal_batches to service_role;
grant select on public.timovo_financial_ledger_entries to service_role;
grant select on public.timovo_financial_reconciliation_alerts to service_role;

create or replace function public.timovo_reject_financial_mutation()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
begin
  raise exception 'Financial journal records are append-only.';
end;
$function$;

drop trigger if exists timovo_financial_batches_append_only on public.timovo_financial_journal_batches;
create trigger timovo_financial_batches_append_only
before update or delete on public.timovo_financial_journal_batches
for each row execute function public.timovo_reject_financial_mutation();

drop trigger if exists timovo_financial_entries_append_only on public.timovo_financial_ledger_entries;
create trigger timovo_financial_entries_append_only
before update or delete on public.timovo_financial_ledger_entries
for each row execute function public.timovo_reject_financial_mutation();

create or replace function public.timovo_assert_financial_batch_balanced()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_lines bigint;
  v_debits numeric;
  v_credits numeric;
begin
  select count(*),coalesce(sum(e.debit_kobo),0),coalesce(sum(e.credit_kobo),0)
    into v_lines,v_debits,v_credits
  from public.timovo_financial_ledger_entries e
  where e.batch_id = new.id;
  if v_lines < 2 or v_debits <= 0 or v_debits <> v_credits then
    raise exception 'Financial journal batch % is not balanced.',new.id;
  end if;
  return null;
end;
$function$;

drop trigger if exists timovo_financial_batch_balance_check on public.timovo_financial_journal_batches;
create constraint trigger timovo_financial_batch_balance_check
after insert on public.timovo_financial_journal_batches
deferrable initially deferred
for each row execute function public.timovo_assert_financial_batch_balanced();

create or replace function public.timovo_post_financial_journal(
  p_idempotency_key text,
  p_event_type text,
  p_booking_id uuid,
  p_payment_attempt_id uuid,
  p_lines jsonb
)
returns boolean
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_batch_id uuid;
  v_count bigint;
  v_debits numeric;
  v_credits numeric;
begin
  if p_idempotency_key is null or length(p_idempotency_key) < 8 or length(p_idempotency_key) > 180 then
    raise exception 'Invalid financial journal idempotency key.';
  end if;
  if jsonb_typeof(p_lines) <> 'array' then
    raise exception 'Financial journal lines must be an array.';
  end if;

  select count(*) filter (where x.debit_kobo > 0 or x.credit_kobo > 0),
         coalesce(sum(x.debit_kobo),0),coalesce(sum(x.credit_kobo),0)
    into v_count,v_debits,v_credits
  from jsonb_to_recordset(p_lines) as x(
    account_code text,
    debit_kobo bigint,
    credit_kobo bigint
  );

  if v_count < 2 or v_debits <= 0 or v_debits <> v_credits
     or exists (
       select 1 from jsonb_to_recordset(p_lines) as x(
         account_code text,debit_kobo bigint,credit_kobo bigint,driver_id uuid
       )
       where x.account_code not in (
         'paystack_clearing','customer_funds_held','unapplied_funds_held',
         'timovo_commission_revenue','driver_payable'
       )
       or x.account_code is null or x.debit_kobo is null or x.credit_kobo is null
       or x.debit_kobo < 0 or x.credit_kobo < 0
       or (x.debit_kobo > 0 and x.credit_kobo > 0)
       or (x.account_code = 'driver_payable' and x.driver_id is null)
       or (x.account_code <> 'driver_payable' and x.driver_id is not null)
     ) then
    raise exception 'Financial journal is invalid or unbalanced.';
  end if;

  insert into public.timovo_financial_journal_batches(
    idempotency_key,event_type,booking_id,payment_attempt_id
  ) values (p_idempotency_key,p_event_type,p_booking_id,p_payment_attempt_id)
  on conflict (idempotency_key) do nothing
  returning id into v_batch_id;

  if v_batch_id is null then
    return false;
  end if;

  insert into public.timovo_financial_ledger_entries(
    batch_id,line_number,account_code,driver_id,debit_kobo,credit_kobo
  )
  select v_batch_id,x.ordinality::smallint,x.account_code,x.driver_id,x.debit_kobo,x.credit_kobo
  from jsonb_to_recordset(p_lines) with ordinality as x(
    account_code text,debit_kobo bigint,credit_kobo bigint,driver_id uuid,ordinality bigint
  )
  where x.debit_kobo > 0 or x.credit_kobo > 0;

  return true;
end;
$function$;

create or replace function public.timovo_reconcile_trip_financials(p_payment_attempt_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_attempt public.trip_payment_attempts%rowtype;
  v_booking public.bookings%rowtype;
  v_settlement public.timovo_trip_settlements%rowtype;
  v_driver_approved boolean;
  v_vehicle_approved boolean;
  v_gross bigint;
  v_refunded bigint;
  v_original_commission bigint;
  v_original_driver bigint;
  v_net bigint;
  v_net_commission bigint;
  v_net_driver bigint;
  v_refund_delta bigint;
  v_commission_reversal bigint;
  v_driver_reversal bigint;
  v_old_commission_reversal bigint;
  v_old_driver_reversal bigint;
begin
  select * into v_attempt
  from public.trip_payment_attempts
  where id = p_payment_attempt_id;

  if not found or v_attempt.status not in ('succeeded','partially_refunded','refunded')
     or v_attempt.paid_at is null then
    return;
  end if;

  -- Lock the booking while reconciling. This serializes payment confirmation
  -- against trip completion so one event cannot miss the other's committed state.
  select * into v_booking
  from public.bookings
  where id = v_attempt.booking_id
  for share;

  if not found then
    insert into public.timovo_financial_reconciliation_alerts(
      payment_attempt_id,alert_code,details
    ) values (v_attempt.id,'booking_missing','{"source":"payment_reconciliation"}'::jsonb);
    return;
  end if;

  v_gross := round(v_attempt.amount * 100)::bigint;
  v_refunded := round(v_attempt.amount_refunded * 100)::bigint;

  if v_gross <= 0 or v_refunded < 0 or v_refunded > v_gross
     or v_attempt.currency <> 'NGN'
     or round(coalesce(v_booking.agreed_fare,0) * 100)::bigint <> v_gross then
    if v_gross > 0 and v_attempt.currency = 'NGN' then
      perform public.timovo_post_financial_journal(
        'payment-unapplied:'||v_attempt.id::text,
        'payment_collected',v_booking.id,v_attempt.id,
        jsonb_build_array(
          jsonb_build_object('account_code','paystack_clearing','debit_kobo',v_gross,'credit_kobo',0),
          jsonb_build_object('account_code','unapplied_funds_held','debit_kobo',0,'credit_kobo',v_gross)
        )
      );
    end if;
    insert into public.timovo_financial_reconciliation_alerts(
      booking_id,payment_attempt_id,alert_code,details
    ) values (
      v_booking.id,v_attempt.id,'payment_booking_amount_mismatch',
      jsonb_build_object('payment_kobo',v_gross,'refunded_kobo',v_refunded,
                         'booking_fare',v_booking.agreed_fare,'currency',v_attempt.currency)
    );
    if v_refunded > 0 and v_refunded <= v_gross then
      perform public.timovo_post_financial_journal(
        'refund-unapplied:'||v_attempt.id::text||':'||v_refunded::text,
        'refund_before_completion',v_booking.id,v_attempt.id,
        jsonb_build_array(
          jsonb_build_object('account_code','unapplied_funds_held','debit_kobo',v_refunded,'credit_kobo',0),
          jsonb_build_object('account_code','paystack_clearing','debit_kobo',0,'credit_kobo',v_refunded)
        )
      );
    end if;
    return;
  end if;

  select coalesce(d.verification_status='approved',false)
    into v_driver_approved
  from public.drivers d where d.id = v_booking.driver_id;

  select coalesce(v.verification_status='approved',false)
    into v_vehicle_approved
  from public.vehicles v
  where v.id = v_booking.vehicle_id and v.driver_id = v_booking.driver_id;

  if v_booking.driver_id is null then
    perform public.timovo_post_financial_journal(
      'payment-unapplied:'||v_attempt.id::text,
      'payment_collected',v_booking.id,v_attempt.id,
      jsonb_build_array(
        jsonb_build_object('account_code','paystack_clearing','debit_kobo',v_gross,'credit_kobo',0),
        jsonb_build_object('account_code','unapplied_funds_held','debit_kobo',0,'credit_kobo',v_gross)
      )
    );
    insert into public.timovo_financial_reconciliation_alerts(
      booking_id,payment_attempt_id,alert_code,details
    ) values (v_booking.id,v_attempt.id,'paid_booking_without_driver',
              '{"action":"manual_review_required"}'::jsonb);
    if v_refunded > 0 and v_refunded <= v_gross then
      perform public.timovo_post_financial_journal(
        'refund-unapplied:'||v_attempt.id::text||':'||v_refunded::text,
        'refund_before_completion',v_booking.id,v_attempt.id,
        jsonb_build_array(
          jsonb_build_object('account_code','unapplied_funds_held','debit_kobo',v_refunded,'credit_kobo',0),
          jsonb_build_object('account_code','paystack_clearing','debit_kobo',0,'credit_kobo',v_refunded)
        )
      );
    end if;
    return;
  end if;

  insert into public.timovo_trip_settlements(
    booking_id,payment_attempt_id,customer_id,driver_id,gross_kobo,
    commission_kobo,driver_earnings_kobo
  ) values (
    v_booking.id,v_attempt.id,v_booking.customer_id,v_booking.driver_id,v_gross,
    floor((v_gross::numeric * 1000 + 5000) / 10000)::bigint,
    v_gross - floor((v_gross::numeric * 1000 + 5000) / 10000)::bigint
  )
  on conflict (booking_id) do nothing;

  select * into v_settlement
  from public.timovo_trip_settlements
  where booking_id = v_booking.id
  for update;

  if not found or v_settlement.payment_attempt_id <> v_attempt.id then
    perform public.timovo_post_financial_journal(
      'payment-unapplied:'||v_attempt.id::text,
      'payment_collected',v_booking.id,v_attempt.id,
      jsonb_build_array(
        jsonb_build_object('account_code','paystack_clearing','debit_kobo',v_gross,'credit_kobo',0),
        jsonb_build_object('account_code','unapplied_funds_held','debit_kobo',0,'credit_kobo',v_gross)
      )
    );
    update public.timovo_trip_settlements
    set state='held_for_review',updated_at=now()
    where booking_id=v_booking.id;
    insert into public.timovo_financial_reconciliation_alerts(
      booking_id,payment_attempt_id,alert_code,details
    ) values (v_booking.id,v_attempt.id,'multiple_successful_payment_attempts',
              '{"action":"manual_reconciliation_required"}'::jsonb);
    if v_refunded > 0 and v_refunded <= v_gross then
      perform public.timovo_post_financial_journal(
        'refund-unapplied:'||v_attempt.id::text||':'||v_refunded::text,
        'refund_before_completion',v_booking.id,v_attempt.id,
        jsonb_build_array(
          jsonb_build_object('account_code','unapplied_funds_held','debit_kobo',v_refunded,'credit_kobo',0),
          jsonb_build_object('account_code','paystack_clearing','debit_kobo',0,'credit_kobo',v_refunded)
        )
      );
    end if;
    return;
  end if;

  if not exists (
    select 1 from public.timovo_financial_journal_batches
    where idempotency_key='payment-collected:'||v_attempt.id::text
  ) then
    perform public.timovo_post_financial_journal(
      'payment-collected:'||v_attempt.id::text,
      'payment_collected',v_booking.id,v_attempt.id,
      jsonb_build_array(
        jsonb_build_object('account_code','paystack_clearing','debit_kobo',v_gross,'credit_kobo',0),
        jsonb_build_object('account_code','customer_funds_held','debit_kobo',0,'credit_kobo',v_gross)
      )
    );
  end if;

  if v_refunded < v_settlement.amount_refunded_kobo then
    update public.timovo_trip_settlements
    set state=case when amount_refunded_kobo=gross_kobo then 'refunded'
                   else 'held_for_review' end,
        updated_at=now()
    where id=v_settlement.id;
    insert into public.timovo_financial_reconciliation_alerts(
      booking_id,payment_attempt_id,alert_code,details
    ) values (v_booking.id,v_attempt.id,'refund_total_decreased',
              jsonb_build_object('stored_refund_kobo',v_settlement.amount_refunded_kobo,
                                 'provider_refund_kobo',v_refunded));
    return;
  end if;

  if v_refunded > v_settlement.amount_refunded_kobo then
    v_refund_delta := v_refunded - v_settlement.amount_refunded_kobo;

    if v_settlement.state = 'funds_held' or v_settlement.state = 'held_for_review' then
      perform public.timovo_post_financial_journal(
        'refund-held:'||v_attempt.id::text||':'||v_refunded::text,
        'refund_before_completion',v_booking.id,v_attempt.id,
        jsonb_build_array(
          jsonb_build_object('account_code','customer_funds_held','debit_kobo',v_refund_delta,'credit_kobo',0),
          jsonb_build_object('account_code','paystack_clearing','debit_kobo',0,'credit_kobo',v_refund_delta)
        )
      );
    elsif v_settlement.settled_at is not null then
      v_net := v_gross - v_refunded;
      v_net_commission := floor((v_net::numeric * 1000 + 5000) / 10000)::bigint;
      v_net_driver := v_net - v_net_commission;
      v_commission_reversal := v_settlement.commission_kobo - v_net_commission;
      v_driver_reversal := v_settlement.driver_earnings_kobo - v_net_driver;
      v_old_commission_reversal := v_settlement.commission_reversed_kobo;
      v_old_driver_reversal := v_settlement.driver_earnings_reversed_kobo;

      if v_commission_reversal < v_old_commission_reversal
         or v_driver_reversal < v_old_driver_reversal then
        update public.timovo_trip_settlements
        set state='held_for_review',updated_at=now()
        where id=v_settlement.id;
        insert into public.timovo_financial_reconciliation_alerts(
          booking_id,payment_attempt_id,alert_code,details
        ) values (v_booking.id,v_attempt.id,'refund_reconciliation_non_monotonic',
                  jsonb_build_object('refunded_kobo',v_refunded));
        return;
      end if;

      if v_refund_delta <> (v_commission_reversal-v_old_commission_reversal)
                            +(v_driver_reversal-v_old_driver_reversal) then
        update public.timovo_trip_settlements
        set state='held_for_review',updated_at=now()
        where id=v_settlement.id;
        insert into public.timovo_financial_reconciliation_alerts(
          booking_id,payment_attempt_id,alert_code,details
        ) values (v_booking.id,v_attempt.id,'refund_allocation_mismatch',
                  jsonb_build_object('refunded_delta',v_refund_delta,
                                     'commission_delta',v_commission_reversal-v_old_commission_reversal,
                                     'driver_delta',v_driver_reversal-v_old_driver_reversal));
        return;
      end if;

      if v_refund_delta > 0 then
        perform public.timovo_post_financial_journal(
          'refund-settled:'||v_attempt.id::text||':'||v_refunded::text,
          'refund_after_completion',v_booking.id,v_attempt.id,
          jsonb_build_array(
            jsonb_build_object('account_code','timovo_commission_revenue',
              'debit_kobo',v_commission_reversal-v_old_commission_reversal,'credit_kobo',0),
            jsonb_build_object('account_code','driver_payable','driver_id',v_booking.driver_id,
              'debit_kobo',v_driver_reversal-v_old_driver_reversal,'credit_kobo',0),
            jsonb_build_object('account_code','paystack_clearing','debit_kobo',0,'credit_kobo',v_refund_delta)
          )
        );
      end if;

      update public.timovo_trip_settlements
      set amount_refunded_kobo=v_refunded,
          commission_reversed_kobo=v_commission_reversal,
          driver_earnings_reversed_kobo=v_driver_reversal,
          state=case when v_refunded=v_gross then 'refunded'
                     when v_refunded>0 then 'partially_refunded' else 'payable' end,
          updated_at=now()
      where id=v_settlement.id;
      return;
    end if;

    update public.timovo_trip_settlements
    set amount_refunded_kobo=v_refunded,updated_at=now()
    where id=v_settlement.id;
    v_settlement.amount_refunded_kobo := v_refunded;
  end if;

  if v_booking.status = 'cancelled' then
    update public.timovo_trip_settlements
    set state=case when amount_refunded_kobo=gross_kobo then 'refunded'
                   else 'held_for_review' end,
        updated_at=now()
    where id=v_settlement.id;
    if v_refunded < v_gross then
      insert into public.timovo_financial_reconciliation_alerts(
        booking_id,payment_attempt_id,alert_code,details
      ) values (v_booking.id,v_attempt.id,'paid_booking_cancelled',
                '{"action":"refund_or_manual_review_required"}'::jsonb);
    end if;
    return;
  end if;

  if v_booking.status <> 'completed' or v_settlement.settled_at is not null then
    return;
  end if;

  if not coalesce(v_driver_approved,false) or not coalesce(v_vehicle_approved,false) then
    update public.timovo_trip_settlements
    set state='held_for_review',updated_at=now()
    where id=v_settlement.id;
    insert into public.timovo_financial_reconciliation_alerts(
      booking_id,payment_attempt_id,alert_code,details
    ) values (v_booking.id,v_attempt.id,'driver_or_vehicle_not_approved',
              '{"action":"manual_review_required"}'::jsonb);
    return;
  end if;

  v_net := v_gross - v_settlement.amount_refunded_kobo;
  v_original_commission := v_settlement.commission_kobo;
  v_original_driver := v_settlement.driver_earnings_kobo;
  v_net_commission := floor((v_net::numeric * 1000 + 5000) / 10000)::bigint;
  v_net_driver := v_net - v_net_commission;
  v_commission_reversal := v_original_commission - v_net_commission;
  v_driver_reversal := v_original_driver - v_net_driver;

  if v_net > 0 then
    perform public.timovo_post_financial_journal(
      'trip-settled:'||v_attempt.id::text,
      'trip_completed',v_booking.id,v_attempt.id,
      jsonb_build_array(
        jsonb_build_object('account_code','customer_funds_held','debit_kobo',v_net,'credit_kobo',0),
        jsonb_build_object('account_code','timovo_commission_revenue','debit_kobo',0,'credit_kobo',v_net_commission),
        jsonb_build_object('account_code','driver_payable','driver_id',v_booking.driver_id,
          'debit_kobo',0,'credit_kobo',v_net_driver)
      )
    );
  end if;

  update public.timovo_trip_settlements
  set commission_reversed_kobo=v_commission_reversal,
      driver_earnings_reversed_kobo=v_driver_reversal,
      state=case when v_net=0 then 'refunded'
                 when v_settlement.amount_refunded_kobo>0 then 'partially_refunded'
                 else 'payable' end,
      settled_at=now(),updated_at=now()
  where id=v_settlement.id;
end;
$function$;

create or replace function public.timovo_reconcile_on_payment_change()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
begin
  if new.status in ('succeeded','partially_refunded','refunded') and new.paid_at is not null then
    perform public.timovo_reconcile_trip_financials(new.id);
  end if;
  return new;
end;
$function$;

create or replace function public.timovo_reconcile_on_booking_change()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_attempt_id uuid;
begin
  if new.status = 'completed' and old.status is distinct from new.status then
    for v_attempt_id in
      select p.id
      from public.trip_payment_attempts p
      where p.booking_id=new.id
        and p.status in ('succeeded','partially_refunded','refunded')
        and p.paid_at is not null
    loop
      perform public.timovo_reconcile_trip_financials(v_attempt_id);
    end loop;
  end if;
  return new;
end;
$function$;

drop trigger if exists timovo_reconcile_payment_attempt on public.trip_payment_attempts;
create trigger timovo_reconcile_payment_attempt
after insert or update of status,amount_refunded,paid_at on public.trip_payment_attempts
for each row execute function public.timovo_reconcile_on_payment_change();

drop trigger if exists timovo_reconcile_completed_booking on public.bookings;
create trigger timovo_reconcile_completed_booking
after update of status on public.bookings
for each row execute function public.timovo_reconcile_on_booking_change();

revoke all on function public.timovo_reject_financial_mutation() from public,anon,authenticated;
revoke all on function public.timovo_assert_financial_batch_balanced() from public,anon,authenticated;
revoke all on function public.timovo_post_financial_journal(text,text,uuid,uuid,jsonb) from public,anon,authenticated;
revoke all on function public.timovo_reconcile_trip_financials(uuid) from public,anon,authenticated;
grant execute on function public.timovo_reconcile_trip_financials(uuid) to service_role;
revoke all on function public.timovo_reconcile_on_payment_change() from public,anon,authenticated;
revoke all on function public.timovo_reconcile_on_booking_change() from public,anon,authenticated;

create table if not exists public.timovo_driver_payout_requests (
  id uuid primary key default gen_random_uuid(),
  driver_id uuid not null references public.drivers(id) on delete restrict,
  amount_kobo bigint not null check (amount_kobo > 0),
  currency text not null default 'NGN' check (currency='NGN'),
  provider_recipient_code text not null,
  idempotency_key text not null unique,
  status text not null default 'requested'
    check (status in ('requested','approved','processing','paid','failed','held','rejected')),
  reviewed_by uuid references auth.users(id) on delete restrict,
  reviewed_at timestamptz,
  provider_transfer_reference text unique,
  paid_at timestamptz,
  failure_code text,
  review_note text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create unique index if not exists timovo_one_active_payout_per_driver_idx
  on public.timovo_driver_payout_requests(driver_id)
  where status in ('requested','approved','processing','held');

alter table public.timovo_driver_payout_requests enable row level security;
revoke all on public.timovo_driver_payout_requests from public,anon,authenticated;
grant select on public.timovo_driver_payout_requests to service_role;

-- Only the provider's opaque recipient code and masked account metadata are retained.
-- Raw bank account numbers are resolved and exchanged for the recipient code in a server-only Edge Function.
create table if not exists public.timovo_driver_payout_bank_accounts (
  driver_id uuid primary key references public.drivers(id) on delete restrict,
  provider text not null default 'paystack' check (provider='paystack'),
  provider_recipient_code text not null unique,
  bank_code text not null,
  bank_name text not null,
  account_name text not null,
  account_last4 char(4) not null check (length(account_last4)=4 and account_last4 ~ '^[0-9]{4}'),
  status text not null default 'verified' check (status in ('verified','disabled')),
  verified_at timestamptz not null,
  updated_at timestamptz not null default now()
);
alter table public.timovo_driver_payout_bank_accounts enable row level security;
revoke all on public.timovo_driver_payout_bank_accounts from public,anon,authenticated;
grant select on public.timovo_driver_payout_bank_accounts to service_role;

create or replace function public.timovo_request_driver_payout(
  p_idempotency_key text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_driver public.drivers%rowtype;
  v_available bigint;
  v_reserved bigint;
  v_request_id uuid;
  v_request_status text;
begin
  if current_setting('request.jwt.claim.role',true) is distinct from 'service_role' then
    raise exception 'Service role required';
  end if;
  if p_driver_id is null or p_amount_kobo is null or p_amount_kobo <= 0
     or p_provider_recipient_code is null
     or length(btrim(p_provider_recipient_code)) < 4
     or length(p_provider_recipient_code) > 180
     or p_idempotency_key is null or length(p_idempotency_key) < 8
     or length(p_idempotency_key) > 180 then
    raise exception 'Invalid driver payout request';
  end if;

  select * into v_driver
  from public.drivers
  where id=p_driver_id
  for update;
  if not found or v_driver.verification_status <> 'approved' then
    raise exception 'Only an approved driver can request a payout';
  end if;

  if not exists (
    select 1 from public.vehicles v
    where v.driver_id=p_driver_id and v.verification_status='approved'
  ) then
    raise exception 'An approved vehicle is required before payout';
  end if;

  if not exists (
    select 1 from public.timovo_driver_payout_bank_accounts ba
    where ba.driver_id=p_driver_id
      and ba.provider='paystack'
      and ba.provider_recipient_code=p_provider_recipient_code
      and ba.status='verified'
  ) then
    raise exception 'A verified payout bank account is required';
  end if;

  if exists (
    select 1
    from public.timovo_financial_reconciliation_alerts a
    join public.bookings b on b.id=a.booking_id
    where b.driver_id=p_driver_id and a.resolved_at is null
  ) then
    raise exception 'Driver has unresolved financial reconciliation alerts';
  end if;

  select p.id,p.status into v_request_id,v_request_status
  from public.timovo_driver_payout_requests p
  where p.idempotency_key=p_idempotency_key;
  if found then
    if exists (
      select 1 from public.timovo_driver_payout_requests p
      where p.id=v_request_id and p.driver_id=p_driver_id
        and p.amount_kobo=p_amount_kobo
        and p.provider_recipient_code=p_provider_recipient_code
    ) then
      return jsonb_build_object(
        'payout_request_id',v_request_id,
        'amount_kobo',p_amount_kobo,
        'currency','NGN',
        'status',v_request_status,
        'reused',true
      );
    end if;
    raise exception 'Payout idempotency key was already used for a different request';
  end if;

  if exists (
    select 1 from public.timovo_driver_payout_requests p
    where p.driver_id=p_driver_id and p.status in ('requested','approved','processing','held')
  ) then
    raise exception 'A payout request is already active for this driver';
  end if;

  select coalesce(sum(e.credit_kobo-e.debit_kobo),0)::bigint
  into v_available
  from public.timovo_financial_ledger_entries e
  where e.account_code='driver_payable' and e.driver_id=p_driver_id;

  select coalesce(sum(p.amount_kobo),0)::bigint
  into v_reserved
  from public.timovo_driver_payout_requests p
  where p.driver_id=p_driver_id and p.status in ('requested','approved','processing','held');

  if p_amount_kobo > v_available-v_reserved then
    raise exception 'Requested payout exceeds the available driver balance';
  end if;
  insert into public.timovo_driver_payout_requests(
    driver_id,amount_kobo,provider_recipient_code,idempotency_key,status
  ) values (
    p_driver_id,p_amount_kobo,p_provider_recipient_code,p_idempotency_key,'requested'
  )
  returning id into v_request_id;

  return jsonb_build_object(
    'payout_request_id',v_request_id,
    'amount_kobo',p_amount_kobo,
    'currency','NGN',
    'status','requested'
  );
end;
$function$;

revoke all on function public.timovo_request_driver_payout(uuid,bigint,text,text) from public,anon,authenticated;
grant execute on function public.timovo_request_driver_payout(uuid,bigint,text,text) to service_role;

create table if not exists public.timovo_financial_admin_audit (
  id uuid primary key default gen_random_uuid(),
  admin_user_id uuid not null references auth.users(id) on delete restrict,
  action text not null,
  payout_request_id uuid references public.timovo_driver_payout_requests(id) on delete restrict,
  details jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

alter table public.timovo_financial_admin_audit enable row level security;
revoke all on public.timovo_financial_admin_audit from public,anon,authenticated;
grant select on public.timovo_financial_admin_audit to service_role;

drop trigger if exists timovo_financial_audit_append_only on public.timovo_financial_admin_audit;
create trigger timovo_financial_audit_append_only
before update or delete on public.timovo_financial_admin_audit
for each row execute function public.timovo_reject_financial_mutation();

create or replace function public.admin_list_timovo_payout_queue(p_limit integer default 50)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_result jsonb;
begin
  perform public.assert_admin_mfa();
  if p_limit is null or p_limit < 1 or p_limit > 100 then
    raise exception 'Payout queue limit must be between 1 and 100';
  end if;

  select coalesce(jsonb_agg(jsonb_build_object(
    'payout_request_id',p.id,
    'driver_id',p.driver_id,
    'driver_name',coalesce(nullif(pr.full_name,''),'TIMOVO driver'),
    'amount_kobo',p.amount_kobo,
    'currency',p.currency,
    'status',p.status,
    'created_at',p.created_at,
    'reviewed_at',p.reviewed_at,
    'review_note',p.review_note
  ) order by p.created_at asc),'[]'::jsonb)
  into v_result
  from (
    select * from public.timovo_driver_payout_requests
    where status in ('requested','approved','processing','held')
    order by created_at asc
    limit p_limit
  ) p
  join public.drivers d on d.id=p.driver_id
  join public.profiles pr on pr.id=d.id;

  return v_result;
end;
$function$;

create or replace function public.admin_review_timovo_driver_payout(
  p_request_id uuid,
  p_decision text,
  p_note text default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_admin uuid := auth.uid();
  v_request public.timovo_driver_payout_requests%rowtype;
  v_driver public.drivers%rowtype;
  v_available bigint;
  v_reserved bigint;
  v_next_status text;
begin
  perform public.assert_admin_mfa();
  if v_admin is null or not exists (
    select 1 from public.admin_users a where a.user_id=v_admin
  ) then
    raise exception 'Administrator access required';
  end if;
  if p_decision is null or p_decision not in ('approve','hold','reject') then
    raise exception 'Choose approve, hold or reject';
  end if;
  if p_note is not null and length(p_note)>1000 then
    raise exception 'Review note is too long';
  end if;

  select * into v_request
  from public.timovo_driver_payout_requests
  where id=p_request_id
  for update;
  if not found or v_request.status not in ('requested','held') then
    raise exception 'This payout request is not awaiting review';
  end if;

  select * into v_driver
  from public.drivers
  where id=v_request.driver_id
  for update;
  if not found or v_driver.verification_status <> 'approved' then
    raise exception 'Driver is not currently approved';
  end if;

  if p_decision='approve' then
    if exists (
      select 1 from public.timovo_financial_reconciliation_alerts a
      join public.bookings b on b.id=a.booking_id
      where b.driver_id=v_request.driver_id and a.resolved_at is null
    ) then
      raise exception 'Driver has unresolved financial reconciliation alerts';
    end if;

    select coalesce(sum(e.credit_kobo-e.debit_kobo),0)::bigint
    into v_available
    from public.timovo_financial_ledger_entries e
    where e.account_code='driver_payable' and e.driver_id=v_request.driver_id;

    select coalesce(sum(p.amount_kobo),0)::bigint
    into v_reserved
    from public.timovo_driver_payout_requests p
    where p.driver_id=v_request.driver_id
      and p.id<>v_request.id
      and p.status in ('requested','approved','processing');

    if v_request.amount_kobo > v_available-v_reserved then
      raise exception 'Payout request exceeds the current available driver balance';
    end if;
    v_next_status:='approved';
  elsif p_decision='hold' then
    v_next_status:='held';
  else
    v_next_status:='rejected';
  end if;

  update public.timovo_driver_payout_requests
  set status=v_next_status,
      reviewed_by=v_admin,
      reviewed_at=now(),
      review_note=nullif(btrim(p_note),''),
      failure_code=case when v_next_status='rejected' then 'admin_rejected' else null end,
      updated_at=now()
  where id=v_request.id;

  insert into public.timovo_financial_admin_audit(
    admin_user_id,action,payout_request_id,details
  ) values (
    v_admin,'payout_'||v_next_status,v_request.id,
    jsonb_build_object('amount_kobo',v_request.amount_kobo,'note',nullif(btrim(p_note),''))
  );

  insert into public.notifications(user_id,notification_type,title,body)
  values (
    v_request.driver_id,
    'payout_request_update',
    case v_next_status
      when 'approved' then 'Payout request approved'
      when 'held' then 'Payout request on hold'
      else 'Payout request declined'
    end,
    case v_next_status
      when 'approved' then 'Your payout request passed admin review. Transfer has not yet been sent.'
      when 'held' then 'Your payout request needs further review. Check your driver dashboard or contact support.'
      else 'Your payout request was declined. Please contact TIMOVO support for details.'
    end
  );

  return jsonb_build_object(
    'payout_request_id',v_request.id,
    'status',v_next_status,
    'transfer_sent',false
  );
end;
$function$;

revoke all on function public.admin_list_timovo_payout_queue(integer) from public,anon;
grant execute on function public.admin_list_timovo_payout_queue(integer) to authenticated;
revoke all on function public.admin_review_timovo_driver_payout(uuid,text,text) from public,anon;
grant execute on function public.admin_review_timovo_driver_payout(uuid,text,text) to authenticated;

comment on table public.timovo_trip_settlements is
  'Server-maintained trip financial snapshots. Driver payable is a liability, not proof of a completed bank payout.';
comment on table public.timovo_financial_journal_batches is
  'Append-only, idempotent financial journal batches; every batch must balance at transaction commit.';
comment on table public.timovo_financial_ledger_entries is
  'Append-only integer-kobo double-entry ledger; no direct client access.';
comment on table public.timovo_financial_reconciliation_alerts is
  'Server-created exceptions requiring finance/admin review; no automatic payout while held.';
),
  status text not null default 'verified' check (status in ('verified','disabled')),
  verified_at timestamptz not null,
  updated_at timestamptz not null default now()
);
alter table public.timovo_driver_payout_bank_accounts enable row level security;
revoke all on public.timovo_driver_payout_bank_accounts from public,anon,authenticated;
grant select on public.timovo_driver_payout_bank_accounts to service_role;

create or replace function public.timovo_request_driver_payout(
  p_driver_id uuid,
  p_amount_kobo bigint,
  p_provider_recipient_code text,
  p_idempotency_key text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_driver public.drivers%rowtype;
  v_available bigint;
  v_reserved bigint;
  v_request_id uuid;
  v_request_status text;
begin
  if current_setting('request.jwt.claim.role',true) is distinct from 'service_role' then
    raise exception 'Service role required';
  end if;
  if p_driver_id is null or p_amount_kobo is null or p_amount_kobo <= 0
     or p_provider_recipient_code is null
     or length(btrim(p_provider_recipient_code)) < 4
     or length(p_provider_recipient_code) > 180
     or p_idempotency_key is null or length(p_idempotency_key) < 8
     or length(p_idempotency_key) > 180 then
    raise exception 'Invalid driver payout request';
  end if;

  select * into v_driver
  from public.drivers
  where id=p_driver_id
  for update;
  if not found or v_driver.verification_status <> 'approved' then
    raise exception 'Only an approved driver can request a payout';
  end if;

  if exists (
    select 1
    from public.timovo_financial_reconciliation_alerts a
    join public.bookings b on b.id=a.booking_id
    where b.driver_id=p_driver_id and a.resolved_at is null
  ) then
    raise exception 'Driver has unresolved financial reconciliation alerts';
  end if;

  select p.id,p.status into v_request_id,v_request_status
  from public.timovo_driver_payout_requests p
  where p.idempotency_key=p_idempotency_key;
  if found then
    if exists (
      select 1 from public.timovo_driver_payout_requests p
      where p.id=v_request_id and p.driver_id=p_driver_id
        and p.amount_kobo=p_amount_kobo
        and p.provider_recipient_code=p_provider_recipient_code
    ) then
      return jsonb_build_object(
        'payout_request_id',v_request_id,
        'amount_kobo',p_amount_kobo,
        'currency','NGN',
        'status',v_request_status,
        'reused',true
      );
    end if;
    raise exception 'Payout idempotency key was already used for a different request';
  end if;

  if exists (
    select 1 from public.timovo_driver_payout_requests p
    where p.driver_id=p_driver_id and p.status in ('requested','approved','processing','held')
  ) then
    raise exception 'A payout request is already active for this driver';
  end if;

  select coalesce(sum(e.credit_kobo-e.debit_kobo),0)::bigint
  into v_available
  from public.timovo_financial_ledger_entries e
  where e.account_code='driver_payable' and e.driver_id=p_driver_id;

  select coalesce(sum(p.amount_kobo),0)::bigint
  into v_reserved
  from public.timovo_driver_payout_requests p
  where p.driver_id=p_driver_id and p.status in ('requested','approved','processing','held');

  if p_amount_kobo > v_available-v_reserved then
    raise exception 'Requested payout exceeds the available driver balance';
  end if;
  insert into public.timovo_driver_payout_requests(
    driver_id,amount_kobo,provider_recipient_code,idempotency_key,status
  ) values (
    p_driver_id,p_amount_kobo,p_provider_recipient_code,p_idempotency_key,'requested'
  )
  returning id into v_request_id;

  return jsonb_build_object(
    'payout_request_id',v_request_id,
    'amount_kobo',p_amount_kobo,
    'currency','NGN',
    'status','requested'
  );
end;
$function$;

revoke all on function public.timovo_request_driver_payout(uuid,bigint,text,text) from public,anon,authenticated;
grant execute on function public.timovo_request_driver_payout(uuid,bigint,text,text) to service_role;

create table if not exists public.timovo_financial_admin_audit (
  id uuid primary key default gen_random_uuid(),
  admin_user_id uuid not null references auth.users(id) on delete restrict,
  action text not null,
  payout_request_id uuid references public.timovo_driver_payout_requests(id) on delete restrict,
  details jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

alter table public.timovo_financial_admin_audit enable row level security;
revoke all on public.timovo_financial_admin_audit from public,anon,authenticated;
grant select on public.timovo_financial_admin_audit to service_role;

drop trigger if exists timovo_financial_audit_append_only on public.timovo_financial_admin_audit;
create trigger timovo_financial_audit_append_only
before update or delete on public.timovo_financial_admin_audit
for each row execute function public.timovo_reject_financial_mutation();

create or replace function public.admin_list_timovo_payout_queue(p_limit integer default 50)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_result jsonb;
begin
  perform public.assert_admin_mfa();
  if p_limit is null or p_limit < 1 or p_limit > 100 then
    raise exception 'Payout queue limit must be between 1 and 100';
  end if;

  select coalesce(jsonb_agg(jsonb_build_object(
    'payout_request_id',p.id,
    'driver_id',p.driver_id,
    'driver_name',coalesce(nullif(pr.full_name,''),'TIMOVO driver'),
    'amount_kobo',p.amount_kobo,
    'currency',p.currency,
    'status',p.status,
    'created_at',p.created_at,
    'reviewed_at',p.reviewed_at,
    'review_note',p.review_note
  ) order by p.created_at asc),'[]'::jsonb)
  into v_result
  from (
    select * from public.timovo_driver_payout_requests
    where status in ('requested','approved','processing','held')
    order by created_at asc
    limit p_limit
  ) p
  join public.drivers d on d.id=p.driver_id
  join public.profiles pr on pr.id=d.id;

  return v_result;
end;
$function$;

create or replace function public.admin_review_timovo_driver_payout(
  p_request_id uuid,
  p_decision text,
  p_note text default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_admin uuid := auth.uid();
  v_request public.timovo_driver_payout_requests%rowtype;
  v_driver public.drivers%rowtype;
  v_available bigint;
  v_reserved bigint;
  v_next_status text;
begin
  perform public.assert_admin_mfa();
  if v_admin is null or not exists (
    select 1 from public.admin_users a where a.user_id=v_admin
  ) then
    raise exception 'Administrator access required';
  end if;
  if p_decision is null or p_decision not in ('approve','hold','reject') then
    raise exception 'Choose approve, hold or reject';
  end if;
  if p_note is not null and length(p_note)>1000 then
    raise exception 'Review note is too long';
  end if;

  select * into v_request
  from public.timovo_driver_payout_requests
  where id=p_request_id
  for update;
  if not found or v_request.status not in ('requested','held') then
    raise exception 'This payout request is not awaiting review';
  end if;

  select * into v_driver
  from public.drivers
  where id=v_request.driver_id
  for update;
  if not found or v_driver.verification_status <> 'approved' then
    raise exception 'Driver is not currently approved';
  end if;

  if p_decision='approve' then
    if exists (
      select 1 from public.timovo_financial_reconciliation_alerts a
      join public.bookings b on b.id=a.booking_id
      where b.driver_id=v_request.driver_id and a.resolved_at is null
    ) then
      raise exception 'Driver has unresolved financial reconciliation alerts';
    end if;

    select coalesce(sum(e.credit_kobo-e.debit_kobo),0)::bigint
    into v_available
    from public.timovo_financial_ledger_entries e
    where e.account_code='driver_payable' and e.driver_id=v_request.driver_id;

    select coalesce(sum(p.amount_kobo),0)::bigint
    into v_reserved
    from public.timovo_driver_payout_requests p
    where p.driver_id=v_request.driver_id
      and p.id<>v_request.id
      and p.status in ('requested','approved','processing');

    if v_request.amount_kobo > v_available-v_reserved then
      raise exception 'Payout request exceeds the current available driver balance';
    end if;
    v_next_status:='approved';
  elsif p_decision='hold' then
    v_next_status:='held';
  else
    v_next_status:='rejected';
  end if;

  update public.timovo_driver_payout_requests
  set status=v_next_status,
      reviewed_by=v_admin,
      reviewed_at=now(),
      review_note=nullif(btrim(p_note),''),
      failure_code=case when v_next_status='rejected' then 'admin_rejected' else null end,
      updated_at=now()
  where id=v_request.id;

  insert into public.timovo_financial_admin_audit(
    admin_user_id,action,payout_request_id,details
  ) values (
    v_admin,'payout_'||v_next_status,v_request.id,
    jsonb_build_object('amount_kobo',v_request.amount_kobo,'note',nullif(btrim(p_note),''))
  );

  insert into public.notifications(user_id,notification_type,title,body)
  values (
    v_request.driver_id,
    'payout_request_update',
    case v_next_status
      when 'approved' then 'Payout request approved'
      when 'held' then 'Payout request on hold'
      else 'Payout request declined'
    end,
    case v_next_status
      when 'approved' then 'Your payout request passed admin review. Transfer has not yet been sent.'
      when 'held' then 'Your payout request needs further review. Check your driver dashboard or contact support.'
      else 'Your payout request was declined. Please contact TIMOVO support for details.'
    end
  );

  return jsonb_build_object(
    'payout_request_id',v_request.id,
    'status',v_next_status,
    'transfer_sent',false
  );
end;
$function$;

revoke all on function public.admin_list_timovo_payout_queue(integer) from public,anon;
grant execute on function public.admin_list_timovo_payout_queue(integer) to authenticated;
revoke all on function public.admin_review_timovo_driver_payout(uuid,text,text) from public,anon;
grant execute on function public.admin_review_timovo_driver_payout(uuid,text,text) to authenticated;

comment on table public.timovo_trip_settlements is
  'Server-maintained trip financial snapshots. Driver payable is a liability, not proof of a completed bank payout.';
comment on table public.timovo_financial_journal_batches is
  'Append-only, idempotent financial journal batches; every batch must balance at transaction commit.';
comment on table public.timovo_financial_ledger_entries is
  'Append-only integer-kobo double-entry ledger; no direct client access.';
comment on table public.timovo_financial_reconciliation_alerts is
  'Server-created exceptions requiring finance/admin review; no automatic payout while held.';
