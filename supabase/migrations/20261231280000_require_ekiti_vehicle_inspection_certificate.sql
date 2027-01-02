-- Ekiti's published Vehicle Inspection Certificate process applies to private
-- and commercial vehicles. Require current approved VIO evidence for every
-- vehicle linked to a driver whose operating state is Ekiti.
-- Development branch only; do not apply before migration-history reconciliation.

begin;

create or replace function public.vehicle_has_current_documents(p_vehicle_id uuid)
returns boolean
language sql
stable
security definer
set search_path = 'pg_catalog'
as $function$
  with vehicle_context as (
    select lower(btrim(d.operating_state)) as operating_state
    from public.vehicles v
    join public.drivers d on d.id = v.driver_id
    where v.id = p_vehicle_id
  ), latest as (
    select distinct on (d.document_type)
      d.document_type, d.review_status, d.valid_until
    from public.vehicle_verification_documents d
    where d.vehicle_id = p_vehicle_id
      and d.document_type in (
        'vehicle_registration','insurance','roadworthiness','ekiti_vehicle_inspection'
      )
    order by d.document_type, d.submitted_at desc, d.id desc
  )
  select
    coalesce((
      select l.review_status = 'approved'
        and (l.valid_until is null
          or l.valid_until > ((now() at time zone 'Africa/Lagos')::date))
      from latest l where l.document_type = 'vehicle_registration'
    ), false)
    and coalesce((
      select l.review_status = 'approved'
        and l.valid_until is not null
        and l.valid_until > ((now() at time zone 'Africa/Lagos')::date)
      from latest l where l.document_type = 'insurance'
    ), false)
    and coalesce((
      select l.review_status = 'approved'
        and l.valid_until is not null
        and l.valid_until > ((now() at time zone 'Africa/Lagos')::date)
      from latest l where l.document_type = 'roadworthiness'
    ), not exists (
      select 1 from public.vehicle_verification_documents d
      where d.vehicle_id = p_vehicle_id and d.document_type = 'roadworthiness'
    ))
    and (
      coalesce((select operating_state = 'ekiti' from vehicle_context), false) is not true
      or coalesce((
        select l.review_status = 'approved'
          and l.valid_until is not null
          and l.valid_until > ((now() at time zone 'Africa/Lagos')::date)
        from latest l where l.document_type = 'ekiti_vehicle_inspection'
      ), false)
    );
$function$;

comment on function public.vehicle_has_current_documents(uuid) is
  'Requires current approved vehicle registration and insurance, preserves optional roadworthiness evidence when not submitted, and additionally requires current approved Ekiti Vehicle Inspection Certificate evidence for vehicles linked to drivers operating in Ekiti.';

create or replace function public.admin_review_vehicle_document(
  p_document_id uuid,
  p_status text,
  p_admin_note text default null
)
returns jsonb
language plpgsql
security definer
set search_path = 'pg_catalog'
as $function$
declare
  v_admin uuid := auth.uid();
  v_document public.vehicle_verification_documents%rowtype;
begin
  if not private.timovo_session_is_active() then
    raise exception 'TIMOVO session is no longer active. Sign in again.' using errcode = '42501';
  end if;

  perform public.assert_admin_mfa();
  if v_admin is null or not exists (
    select 1 from public.admin_users a where a.user_id = v_admin
  ) then
    raise exception 'Administrator access required';
  end if;
  if p_status is null or p_status not in ('approved','rejected') then
    raise exception 'Review status must be approved or rejected';
  end if;

  select * into v_document
  from public.vehicle_verification_documents
  where id = p_document_id
  for update;
  if not found then raise exception 'Vehicle document not found'; end if;
  if v_document.review_status is distinct from 'pending' then
    raise exception 'This vehicle document has already been reviewed. Refresh the queue and request a replacement if needed.';
  end if;

  perform 1 from public.drivers where id = v_document.driver_id for update;
  if not found then raise exception 'The document owner is no longer a registered driver'; end if;
  perform 1 from public.vehicles
  where id = v_document.vehicle_id and driver_id = v_document.driver_id
  for update;
  if not found then raise exception 'The document is not attached to a vehicle owned by this driver'; end if;

  if exists (
    select 1 from public.vehicle_verification_documents newer
    where newer.vehicle_id = v_document.vehicle_id
      and newer.document_type = v_document.document_type
      and (newer.submitted_at, newer.id) > (v_document.submitted_at, v_document.id)
  ) then
    raise exception 'A newer replacement has been submitted. Only the latest document can be reviewed.';
  end if;

  if p_status = 'approved'
    and v_document.document_type in ('insurance','roadworthiness','ekiti_vehicle_inspection')
    and (v_document.valid_until is null or v_document.valid_until <= ((now() at time zone 'Africa/Lagos')::date)) then
    raise exception 'This document expires today or is expired, or has no expiry date. Ask the driver to upload a replacement valid beyond today.';
  end if;
  if p_status = 'approved'
    and v_document.valid_until is not null
    and v_document.valid_until <= ((now() at time zone 'Africa/Lagos')::date) then
    raise exception 'A document expiring today or earlier cannot be approved';
  end if;

  if p_status = 'rejected'
    and v_document.document_type in ('vehicle_registration','insurance','roadworthiness','ekiti_vehicle_inspection')
    and exists (
      select 1 from public.bookings b
      where b.vehicle_id = v_document.vehicle_id
        and b.status in ('accepted','arrived','in_progress')
    ) then
    raise exception 'This vehicle is assigned to an active trip. Finish the trip before rejecting its safety documents.';
  end if;

  update public.vehicle_verification_documents
  set review_status = p_status,
      review_note = nullif(btrim(p_admin_note),''),
      reviewed_at = now(),
      reviewed_by = v_admin
  where id = p_document_id
  returning * into v_document;

  if p_status = 'rejected'
    and v_document.document_type in ('vehicle_registration','insurance','roadworthiness','ekiti_vehicle_inspection') then
    update public.vehicles
    set verification_status = 'pending',
        review_note = 'A required vehicle document was rejected. Upload a valid replacement for review.',
        reviewed_at = now(),
        reviewed_by = v_admin,
        verified_at = null
    where id = v_document.vehicle_id
      and verification_status = 'approved';
    update public.drivers
    set is_available = false
    where id = v_document.driver_id
      and verification_status = 'approved';
  end if;

  return jsonb_build_object(
    'document_id',v_document.id,
    'vehicle_id',v_document.vehicle_id,
    'review_status',v_document.review_status
  );
end;
$function$;

revoke all on function public.admin_review_vehicle_document(uuid,text,text) from public, anon;
grant execute on function public.admin_review_vehicle_document(uuid,text,text) to authenticated;

commit;
