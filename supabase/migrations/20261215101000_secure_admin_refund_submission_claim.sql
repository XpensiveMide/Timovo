create or replace function public.admin_claim_trip_refund_submission(p_request_id uuid)
returns jsonb language plpgsql security definer set search_path=''
as $$
declare v_request public.trip_refund_requests%rowtype; v_payment public.trip_payment_attempts%rowtype;
begin
 if auth.uid() is null or not exists(select 1 from public.admin_users a where a.user_id=auth.uid())
  or coalesce(auth.jwt()->>'aal','aal1')<>'aal2' then raise exception 'Administrator MFA required' using errcode='42501'; end if;
 select * into v_request from public.trip_refund_requests where id=p_request_id for update;
 if not found or v_request.status not in ('approved','processing') then raise exception 'Refund is not approved for submission'; end if;
 select * into v_payment from public.trip_payment_attempts where id=v_request.payment_attempt_id for update;
 if not found or v_payment.provider<>'paystack' or v_payment.status not in ('succeeded','partially_refunded') then raise exception 'Payment is not refundable'; end if;
 if v_request.amount > v_payment.amount-v_payment.amount_refunded then raise exception 'Refund exceeds remaining paid amount'; end if;
 update public.trip_refund_requests set status='processing',updated_at=now() where id=p_request_id and status='approved';
 return jsonb_build_object('request_id',v_request.id,'payment_reference',v_payment.provider_reference,
  'amount_kobo',round(v_request.amount*100)::bigint,'currency','NGN',
  'refund_reference','TIMOVO_REFUND_'||replace(v_request.id::text,'-',''),
  'reason',v_request.passenger_reason);
end $$;
revoke all on function public.admin_claim_trip_refund_submission(uuid) from public,anon;
grant execute on function public.admin_claim_trip_refund_submission(uuid) to authenticated;
