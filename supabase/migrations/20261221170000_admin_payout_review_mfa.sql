-- MFA-gated administrator payout review. This never sends money.
create or replace function public.timovo_admin_list_payout_requests(p_status text default 'requested')
returns jsonb
language plpgsql
stable
security definer
set search_path=''
as $$
declare v_admin uuid:=auth.uid(); v_rows jsonb;
begin
 if v_admin is null or coalesce(auth.jwt()->>'aal','')<>'aal2'
   or not exists(select 1 from public.admin_users a where a.user_id=v_admin) then
  raise exception 'Administrator MFA verification is required' using errcode='42501';
 end if;
 if p_status not in ('requested','approved','processing','paid','rejected','failed','cancelled','all') then
  raise exception 'Invalid payout status filter';
 end if;
 select coalesce(jsonb_agg(jsonb_build_object(
  'id',p.id,'driver_id',p.driver_id,'amount',p.amount,'currency',p.currency,
  'status',p.status,'requested_at',p.requested_at,'processed_at',p.processed_at,
  'admin_note',p.admin_note
 ) order by p.requested_at asc),'[]'::jsonb)
 into v_rows
 from public.timovo_driver_payout_requests p
 where p_status='all' or p.status=p_status;
 return v_rows;
end;
$$;
create or replace function public.timovo_admin_review_payout_request(
 p_request_id uuid,p_decision text,p_note text default null
)
returns jsonb
language plpgsql
security definer
set search_path=''
as $$
declare v_admin uuid:=auth.uid(); v_request public.timovo_driver_payout_requests%rowtype;
begin
 if v_admin is null or coalesce(auth.jwt()->>'aal','')<>'aal2'
   or not exists(select 1 from public.admin_users a where a.user_id=v_admin) then
  raise exception 'Administrator MFA verification is required' using errcode='42501';
 end if;
 if p_decision not in ('approved','rejected') then
  raise exception 'Choose approve or reject';
 end if;
 if p_note is not null and char_length(p_note)>500 then
  raise exception 'Review note is too long';
 end if;
 select * into v_request from public.timovo_driver_payout_requests
 where id=p_request_id for update;
 if not found then raise exception 'Payout request not found'; end if;
 if v_request.status<>'requested' then
  raise exception 'Only new payout requests can be reviewed';
 end if;
 if p_decision='approved' then
  update public.timovo_driver_payout_requests
  set status='approved',admin_note=nullif(btrim(p_note),'')
  where id=p_request_id;
 else
  update public.timovo_driver_payout_requests
  set status='rejected',admin_note=coalesce(nullif(btrim(p_note),''),'Rejected by administrator'),
      processed_at=now()
  where id=p_request_id;
 end if;
 return jsonb_build_object('reviewed',true,'request_id',p_request_id,'status',p_decision);
end;
$$;
revoke all on function public.timovo_admin_list_payout_requests(text) from public,anon,authenticated;
revoke all on function public.timovo_admin_review_payout_request(uuid,text,text) from public,anon,authenticated;
grant execute on function public.timovo_admin_list_payout_requests(text) to authenticated;
grant execute on function public.timovo_admin_review_payout_request(uuid,text,text) to authenticated;