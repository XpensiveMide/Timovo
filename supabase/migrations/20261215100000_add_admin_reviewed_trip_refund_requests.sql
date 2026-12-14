create table if not exists public.trip_refund_requests (
  id uuid primary key default gen_random_uuid(),
  payment_attempt_id uuid not null references public.trip_payment_attempts(id) on delete restrict,
  booking_id uuid not null references public.bookings(id) on delete restrict,
  passenger_id uuid not null references auth.users(id) on delete restrict,
  amount numeric(12,2) not null check (amount > 0),
  currency text not null default 'NGN' check (currency = 'NGN'),
  passenger_reason text not null check (char_length(btrim(passenger_reason)) between 5 and 500),
  status text not null default 'requested' check (status in ('requested','approved','rejected','processing','pending','processed','failed','needs_attention')),
  admin_id uuid references auth.users(id),
  admin_note text,
  provider_refund_id text,
  provider_refund_reference text,
  provider_status text,
  decided_at timestamptz,
  processed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists trip_refund_requests_passenger_created_idx on public.trip_refund_requests(passenger_id,created_at desc);
create index if not exists trip_refund_requests_status_created_idx on public.trip_refund_requests(status,created_at);
create unique index if not exists trip_refund_requests_one_open_per_attempt on public.trip_refund_requests(payment_attempt_id)
 where status in ('requested','approved','processing','pending','needs_attention');
alter table public.trip_refund_requests enable row level security;
revoke all on public.trip_refund_requests from anon, authenticated;
grant select on public.trip_refund_requests to authenticated;
drop policy if exists trip_refund_requests_select_own_or_admin on public.trip_refund_requests;
create policy trip_refund_requests_select_own_or_admin on public.trip_refund_requests
 for select to authenticated using (
  passenger_id = (select auth.uid())
  or (exists(select 1 from public.admin_users a where a.user_id=(select auth.uid()))
      and coalesce((select auth.jwt())->>'aal','aal1')='aal2')
 );
create or replace function public.customer_request_trip_refund(p_booking_id uuid,p_reason text)
returns jsonb language plpgsql security definer set search_path=''
as $$
declare
 v_user uuid := auth.uid();
 v_booking public.bookings%rowtype;
 v_payment public.trip_payment_attempts%rowtype;
 v_request_id uuid;
 v_reason text := btrim(coalesce(p_reason,''));
begin
 if v_user is null or exists(select 1 from public.admin_users a where a.user_id=v_user)
   or exists(select 1 from public.drivers d where d.id=v_user) then
  raise exception 'Passenger account required' using errcode='42501';
 end if;
 if char_length(v_reason)<5 or char_length(v_reason)>500 then raise exception 'Provide a reason between 5 and 500 characters'; end if;
 select * into v_booking from public.bookings where id=p_booking_id and customer_id=v_user for update;
 if not found or v_booking.status<>'cancelled' then raise exception 'Only your cancelled bookings can be submitted for refund review'; end if;
 select * into v_payment from public.trip_payment_attempts
 where booking_id=p_booking_id and payer_id=v_user and provider='paystack'
 order by created_at desc limit 1 for update;
 if not found or v_payment.status not in ('succeeded','partially_refunded') then
  raise exception 'No successful refundable online payment was found';
 end if;
 if v_payment.amount - v_payment.amount_refunded <= 0 then raise exception 'This payment has already been fully refunded'; end if;
 insert into public.trip_refund_requests(payment_attempt_id,booking_id,passenger_id,amount,currency,passenger_reason)
 values(v_payment.id,p_booking_id,v_user,v_payment.amount-v_payment.amount_refunded,'NGN',v_reason)
 returning id into v_request_id;
 return jsonb_build_object('request_id',v_request_id,'status','requested','amount',v_payment.amount-v_payment.amount_refunded,'currency','NGN');
exception when unique_violation then
 raise exception 'A refund request is already open for this payment';
end $$;
create or replace function public.admin_list_trip_refund_requests(p_limit integer default 50)
returns setof public.trip_refund_requests language plpgsql security definer set search_path=''
as $$
begin
 if auth.uid() is null or not exists(select 1 from public.admin_users a where a.user_id=auth.uid())
  or coalesce(auth.jwt()->>'aal','aal1')<>'aal2' then
  raise exception 'Administrator MFA required' using errcode='42501';
 end if;
 return query select r.* from public.trip_refund_requests r order by
 case when r.status='requested' then 0 else 1 end,r.created_at asc limit greatest(1,least(coalesce(p_limit,50),100));
end $$;
create or replace function public.admin_decide_trip_refund(p_request_id uuid,p_approve boolean,p_note text)
returns jsonb language plpgsql security definer set search_path=''
as $$
declare v_request public.trip_refund_requests%rowtype;
begin
 if auth.uid() is null or not exists(select 1 from public.admin_users a where a.user_id=auth.uid())
  or coalesce(auth.jwt()->>'aal','aal1')<>'aal2' then
  raise exception 'Administrator MFA required' using errcode='42501';
 end if;
 if char_length(btrim(coalesce(p_note,'')))<5 or char_length(btrim(coalesce(p_note,'')))>500 then
  raise exception 'Admin decision note must be between 5 and 500 characters';
 end if;
 select * into v_request from public.trip_refund_requests where id=p_request_id for update;
 if not found or v_request.status<>'requested' then raise exception 'Refund request is no longer awaiting review'; end if;
 if p_approve then
  update public.trip_refund_requests set status='approved',admin_id=auth.uid(),admin_note=btrim(p_note),decided_at=now(),updated_at=now() where id=p_request_id;
  return jsonb_build_object('request_id',p_request_id,'status','approved','next_step','secure_provider_submission');
 else
  update public.trip_refund_requests set status='rejected',admin_id=auth.uid(),admin_note=btrim(p_note),decided_at=now(),updated_at=now() where id=p_request_id;
  return jsonb_build_object('request_id',p_request_id,'status','rejected');
 end if;
end $$;
revoke all on function public.customer_request_trip_refund(uuid,text) from public,anon;
revoke all on function public.admin_list_trip_refund_requests(integer) from public,anon;
revoke all on function public.admin_decide_trip_refund(uuid,boolean,text) from public,anon;
grant execute on function public.customer_request_trip_refund(uuid,text) to authenticated;
grant execute on function public.admin_list_trip_refund_requests(integer) to authenticated;
grant execute on function public.admin_decide_trip_refund(uuid,boolean,text) to authenticated;
