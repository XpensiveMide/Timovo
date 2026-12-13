-- Reveal courier contact details only to the sender and assigned driver,
-- with recipient contact withheld until the parcel has been collected.
begin;

create or replace function public.courier_get_stage_contacts(p_job_id uuid)
returns table (
  sender_phone text,
  recipient_phone text,
  sender_contact_note text,
  recipient_contact_note text,
  recipient_contact_available boolean
)
language plpgsql
security definer
set search_path=''
as $function$
declare
  v_user_id uuid:=auth.uid();
  v_job public.courier_jobs%rowtype;
  v_contact public.courier_job_contacts%rowtype;
begin
  if v_user_id is null then raise exception 'Sign in to view courier contact details'; end if;
  select * into v_job from public.courier_jobs where id=p_job_id;
  if not found then raise exception 'Courier request not found'; end if;
  if v_job.sender_id is distinct from v_user_id
    and v_job.assigned_driver_id is distinct from v_user_id then
    raise exception 'You are not a participant in this courier request';
  end if;
  select * into v_contact from public.courier_job_contacts where job_id=p_job_id;
  if not found then raise exception 'Courier contact details are unavailable'; end if;

  if v_job.sender_id=v_user_id then
    return query select v_contact.sender_phone,v_contact.recipient_phone,
      v_contact.sender_contact_note,v_contact.recipient_contact_note,true;
    return;
  end if;

  if v_job.status in ('assigned','pickup_arrived') then
    return query select v_contact.sender_phone,null::text,
      v_contact.sender_contact_note,null::text,false;
    return;
  end if;

  if v_job.status in ('picked_up','in_transit','delivery_arrived') then
    return query select v_contact.sender_phone,v_contact.recipient_phone,
      v_contact.sender_contact_note,v_contact.recipient_contact_note,true;
    return;
  end if;

  if v_job.status in ('delivered','delivery_failed','returning','returned','cancelled') then
    return query select v_contact.sender_phone,v_contact.recipient_phone,
      v_contact.sender_contact_note,v_contact.recipient_contact_note,true;
    return;
  end if;

  raise exception 'Contact details are available only after a driver has been assigned';
end;
$function$;

revoke all on function public.courier_get_stage_contacts(uuid) from public,anon;
grant execute on function public.courier_get_stage_contacts(uuid) to authenticated;

comment on function public.courier_get_stage_contacts(uuid) is
  'Sender can see contacts for their own courier request. Assigned driver sees sender contact after assignment and recipient contact only after pickup. No public or unassigned-driver access.';

commit;
