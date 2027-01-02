-- Ekiti's 2026 state directive requires motorcycle operators to hold a valid riding permit.
-- Require a current, reviewed rider permit before an Ekiti driver with an approved
-- motorcycle can be treated as licence-ready for online/dispatch operations.
-- This is a forward migration; do not apply to production before full migration reconciliation.

begin;

create or replace function public.driver_has_current_driver_documents(p_driver_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $function$
  with driver_profile as (
    select lower(btrim(d.operating_state)) as operating_state
    from public.drivers d
    where d.id = p_driver_id
  ), latest as (
    select distinct on (d.document_type)
      d.document_type, d.review_status, d.valid_until
    from public.driver_verification_documents d
    where d.driver_id = p_driver_id
      and d.document_type in ('identity','drivers_license','ekiti_riding_permit')
    order by d.document_type, d.submitted_at desc, d.id desc
  ), ekiti_motorcycle as (
    select exists (
      select 1
      from public.vehicles v
      join driver_profile p on true
      where v.driver_id = p_driver_id
        and p.operating_state = 'ekiti'
        and lower(btrim(v.vehicle_type)) = 'motorcycle'
        and v.verification_status = 'approved'
    ) as required
  )
  select
    private.timovo_session_is_active()
    and coalesce((
      select l.review_status = 'approved'
        and (l.valid_until is null
             or l.valid_until >= ((now() at time zone 'Africa/Lagos')::date))
      from latest l where l.document_type = 'identity'
    ), false)
    and coalesce((
      select l.review_status = 'approved'
        and l.valid_until is not null
        and l.valid_until > ((now() at time zone 'Africa/Lagos')::date)
      from latest l where l.document_type = 'drivers_license'
    ), false)
    and (
      not coalesce((select required from ekiti_motorcycle), false)
      or coalesce((
        select l.review_status = 'approved'
          and l.valid_until is not null
          and l.valid_until > ((now() at time zone 'Africa/Lagos')::date)
        from latest l where l.document_type = 'ekiti_riding_permit'
      ), false)
    );
$function$;

comment on function public.driver_has_current_driver_documents(uuid) is
  'Requires approved current identity and driver licence; additionally requires a current approved Ekiti riding permit when the driver has an approved motorcycle registered for Ekiti operations.';

create or replace function public.admin_review_driver_document(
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
  v_document public.driver_verification_documents%rowtype;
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
  from public.driver_verification_documents
  where id = p_document_id
  for update;

  if not found then
    raise exception 'Driver document not found';
  end if;

  if v_document.review_status <> 'pending' then
    raise exception 'This document has already been reviewed. Refresh the queue.';
  end if;

  perform 1 from public.drivers
  where id = v_document.driver_id
  for update;

  if not found then
    raise exception 'The document owner is no longer a registered driver';
  end if;

  if p_status = 'approved' and exists (
    select 1
    from public.driver_verification_documents newer
    where newer.driver_id = v_document.driver_id
      and newer.document_type = v_document.document_type
      and (newer.submitted_at, newer.id) > (v_document.submitted_at, v_document.id)
  ) then
    raise exception 'A newer replacement has been submitted. Only the latest document can be approved.';
  end if;

  if p_status = 'approved'
    and v_document.valid_until is not null
    and v_document.valid_until < ((now() at time zone 'Africa/Lagos')::date) then
    raise exception 'An expired document cannot be approved';
  end if;

  if p_status = 'approved'
    and v_document.document_type in ('drivers_license','ekiti_riding_permit')
    and (v_document.valid_until is null
      or v_document.valid_until <= ((now() at time zone 'Africa/Lagos')::date)) then
    raise exception 'A current document with a future expiry date is required';
  end if;

  if v_document.document_type in ('identity','drivers_license','ekiti_riding_permit')
    and exists (
      select 1 from public.bookings b
      where b.driver_id = v_document.driver_id
        and b.status in ('accepted','arrived','in_progress')
    ) then
    raise exception 'Finish the active trip before reviewing replacement identity, licence or riding-permit documents. The trip must remain uninterrupted.';
  end if;

  update public.driver_verification_documents
  set review_status = p_status,
      review_note = nullif(btrim(p_admin_note), ''),
      reviewed_at = now(),
      reviewed_by = v_admin
  where id = p_document_id
  returning * into v_document;

  if v_document.document_type in ('identity','drivers_license','ekiti_riding_permit') then
    update public.drivers
    set is_available = false,
        verification_status = case
          when p_status = 'rejected' and v_document.document_type in ('identity','drivers_license')
            then 'pending'
          else verification_status
        end
    where id = v_document.driver_id;
  end if;

  return jsonb_build_object(
    'document_id', v_document.id,
    'driver_id', v_document.driver_id,
    'review_status', v_document.review_status
  );
end;
$function$;

revoke all on function public.admin_review_driver_document(uuid,text,text) from public, anon;
grant execute on function public.admin_review_driver_document(uuid,text,text) to authenticated;

-- Keep the availability rejection message accurate now that the shared
-- document helper also checks the Ekiti riding permit where applicable.
do $availability_message$
declare
  v_definition text;
  v_old_prod text := 'Your latest identity document and current driver licence must both be approved before going online.';
  v_old_fixture text := 'Your current approved driver licence is required before going online.';
  v_new text := 'Your identity, driver licence and any required state riding permit must be approved and current before going online.';
begin
  v_definition := pg_get_functiondef('public.driver_set_availability(boolean)'::regprocedure);
  if position(v_new in v_definition) > 0 then
    return;
  end if;
  if position(v_old_prod in v_definition) > 0 then
    v_definition := replace(v_definition, v_old_prod, v_new);
  elsif position(v_old_fixture in v_definition) > 0 then
    v_definition := replace(v_definition, v_old_fixture, v_new);
  else
    -- The live schema may already use a different, equally valid availability
    -- message. The document helper above is the enforcement boundary; do not
    -- fail the migration merely because this optional wording differs.
    return;
  end if;
  execute v_definition;
end
$availability_message$;

commit;
