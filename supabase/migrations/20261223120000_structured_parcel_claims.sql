-- Structured parcel claims tied to existing support cases.
create table if not exists public.parcel_delivery_claims (
 id uuid primary key default gen_random_uuid(),
 booking_id uuid not null references public.bookings(id) on delete restrict,
 claimant_id uuid not null references auth.users(id) on delete restrict,
 claimant_role text not null check(claimant_role in ('passenger','driver')),
 support_case_id uuid not null unique references public.support_cases(id) on delete restrict,
 claim_type text not null check(claim_type in ('missing_parcel','damaged_parcel','wrong_recipient','late_delivery','handover_dispute','other')),
 description text not null check(char_length(btrim(description)) between 10 and 3000),
 evidence_id uuid references public.parcel_delivery_evidence(id) on delete set null,
 status text not null default 'open' check(status in ('open','in_review','waiting_for_customer','resolved','closed')),
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 resolved_at timestamptz
);
create index if not exists parcel_delivery_claims_booking_created_idx on public.parcel_delivery_claims(booking_id,created_at desc);
create index if not exists parcel_delivery_claims_claimant_created_idx on public.parcel_delivery_claims(claimant_id,created_at desc);
alter table public.parcel_delivery_claims enable row level security;
revoke all on public.parcel_delivery_claims from public,anon;
grant select on public.parcel_delivery_claims to authenticated;
drop policy if exists parcel_delivery_claims_participant_read on public.parcel_delivery_claims;
create policy parcel_delivery_claims_participant_read on public.parcel_delivery_claims for select to authenticated
using (
 private.timovo_session_is_active()
 and (claimant_id=auth.uid() or exists(select 1 from public.bookings b where b.id=booking_id and (b.customer_id=auth.uid() or b.driver_id=auth.uid())))
);
drop policy if exists parcel_delivery_claims_admin_mfa_read on public.parcel_delivery_claims;
create policy parcel_delivery_claims_admin_mfa_read on public.parcel_delivery_claims for select to authenticated
using (
 private.timovo_session_is_active()
 and coalesce(auth.jwt()->>'aal','aal1')='aal2'
 and exists(select 1 from public.admin_users a where a.user_id=auth.uid())
);

create or replace function public.customer_open_parcel_claim(
 p_booking_id uuid,
 p_claim_type text,
 p_description text,
 p_evidence_id uuid default null
) returns jsonb
language plpgsql
security definer
set search_path=''
as $function$
declare
 v_user uuid:=auth.uid();
 v_booking public.bookings%rowtype;
 v_role text;
 v_case jsonb;
 v_case_id uuid;
 v_case_number bigint;
 v_claim_id uuid;
 v_subject text;
 v_message text;
begin
 if not private.timovo_session_is_active() then
  raise exception 'TIMOVO session is no longer active. Sign in again.' using errcode='42501';
 end if;
 if v_user is null or exists(select 1 from public.admin_users a where a.user_id=v_user) then
  raise exception 'Sign in as the passenger or assigned driver to submit a parcel claim.' using errcode='42501';
 end if;
 if p_claim_type not in ('missing_parcel','damaged_parcel','wrong_recipient','late_delivery','handover_dispute','other') then
  raise exception 'Choose a valid parcel claim type.';
 end if;
 if p_description is null or char_length(btrim(p_description)) not between 10 and 3000 then
  raise exception 'Describe the issue in 10–3,000 characters.';
 end if;
 select * into v_booking from public.bookings b where b.id=p_booking_id and b.service_type='express' for update;
 if not found or (v_booking.customer_id is distinct from v_user and v_booking.driver_id is distinct from v_user) then
  raise exception 'You can only claim against an express booking involving your account.' using errcode='42501';
 end if;
 if v_booking.status='cancelled' or (v_booking.trip_completed_at is not null and v_booking.trip_completed_at<now()-interval '14 days') then
  raise exception 'Claims are unavailable for cancelled deliveries or deliveries completed more than 14 days ago.';
 end if;
 if v_booking.status not in ('accepted','arrived','in_progress','completed','delivered') then
  raise exception 'A claim can only be opened for an active or completed delivery.';
 end if;
 v_role:=case when v_booking.customer_id=v_user then 'passenger' else 'driver' end;
 if p_evidence_id is not null and not exists(select 1 from public.parcel_delivery_evidence e where e.id=p_evidence_id and e.booking_id=p_booking_id) then
  raise exception 'The selected evidence does not belong to this delivery.' using errcode='42501';
 end if;
 if exists(select 1 from public.parcel_delivery_claims c where c.booking_id=p_booking_id and c.claimant_id=v_user and c.status not in ('resolved','closed')) then
  raise exception 'You already have an open claim for this delivery. Continue in your existing support case.';
 end if;
 v_subject:='Parcel claim: '||replace(p_claim_type,'_',' ');
 v_message:='PARCEL CLAIM TYPE: '||replace(p_claim_type,'_',' ')||E'\n\n'||btrim(p_description);
 if p_evidence_id is not null then v_message:=v_message||E'\n\nPrivate parcel evidence attached: '||p_evidence_id::text; end if;
 v_case:=public.customer_open_support_case(p_booking_id,'trip',v_subject,v_message);
 v_case_id:=(v_case->>'case_id')::uuid;
 v_case_number:=(v_case->>'case_number')::bigint;
 insert into public.parcel_delivery_claims(booking_id,claimant_id,claimant_role,support_case_id,claim_type,description,evidence_id)
 values(p_booking_id,v_user,v_role,v_case_id,p_claim_type,btrim(p_description),p_evidence_id)
 returning id into v_claim_id;
 if p_claim_type in ('missing_parcel','damaged_parcel','wrong_recipient','handover_dispute') then
  update public.support_cases set priority='high',updated_at=now() where id=v_case_id;
 end if;
 return jsonb_build_object('claim_id',v_claim_id,'support_case_id',v_case_id,'case_number',v_case_number,'status','open');
end;
$function$;
revoke all on function public.customer_open_parcel_claim(uuid,text,text,uuid) from public,anon;
grant execute on function public.customer_open_parcel_claim(uuid,text,text,uuid) to authenticated;

create or replace function private.sync_parcel_claim_status_from_support_case()
returns trigger language plpgsql security definer set search_path=''
as $function$
begin
 update public.parcel_delivery_claims c
 set status=case new.status
  when 'in_progress' then 'in_review'
  when 'waiting_for_user' then 'waiting_for_customer'
  when 'resolved' then 'resolved'
  when 'closed' then 'closed'
  else 'open'
 end,
 updated_at=now(),
 resolved_at=case when new.status in ('resolved','closed') then coalesce(c.resolved_at,now()) else null end
 where c.support_case_id=new.id
 and old.status is distinct from new.status;
 return new;
end;
$function$;
revoke all on function private.sync_parcel_claim_status_from_support_case() from public,anon,authenticated;
drop trigger if exists sync_parcel_claim_status_from_support_case on public.support_cases;
create trigger sync_parcel_claim_status_from_support_case
after update of status on public.support_cases
for each row execute function private.sync_parcel_claim_status_from_support_case();
