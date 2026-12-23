-- Align parcel claim eligibility with the authoritative private delivery lifecycle.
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
 v_delivery private.parcel_delivery_state%rowtype;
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
 if v_booking.status='cancelled' then
  raise exception 'Claims are unavailable for cancelled deliveries.';
 end if;
 select * into v_delivery from private.parcel_delivery_state s
 where s.booking_id=p_booking_id
 and (s.customer_id=v_user or s.driver_id=v_user);
 if not found then
  raise exception 'Parcel delivery tracking is not available for this booking.' using errcode='42501';
 end if;
 if v_delivery.delivery_status not in ('rider_assigned','picked_up','in_transit','delivered') then
  raise exception 'A claim can only be opened after a rider is assigned or while delivery is in progress.';
 end if;
 if v_delivery.delivery_status='delivered' and v_delivery.delivered_at<now()-interval '14 days' then
  raise exception 'Claims must be raised within 14 days of confirmed delivery.';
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
