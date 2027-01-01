
create or replace function public.driver_has_current_driver_documents(p_driver_id uuid)
returns boolean
language sql
stable
security definer
set search_path to 'pg_catalog'
as $function$
  with latest as (
    select distinct on (d.document_type)
      d.document_type, d.review_status, d.valid_until
    from public.driver_verification_documents d
    where d.driver_id = p_driver_id
      and d.document_type in ('identity','drivers_license')
    order by d.document_type, d.submitted_at desc, d.id desc
  )
  select
    coalesce((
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
    ), false);
$function$;

create or replace function public.admin_review_driver_document(
  p_document_id uuid,
  p_status text,
  p_admin_note text default null
)
returns jsonb
language plpgsql
security definer
set search_path to 'pg_catalog'
as $function$
declare
  v_admin uuid := auth.uid();
  v_document public.driver_verification_documents%rowtype;
begin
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
    and v_document.document_type = 'drivers_license'
    and (v_document.valid_until is null
      or v_document.valid_until <= ((now() at time zone 'Africa/Lagos')::date)) then
    raise exception 'A current driver licence with a future expiry date is required';
  end if;

  if v_document.document_type in ('identity','drivers_license')
    and exists (
      select 1 from public.bookings b
      where b.driver_id = v_document.driver_id
        and b.status in ('accepted','arrived','in_progress')
    ) then
    raise exception 'Finish the active trip before reviewing replacement identity or licence documents. The trip and live tracking must remain uninterrupted.';
  end if;

  update public.driver_verification_documents
  set review_status = p_status,
      review_note = nullif(btrim(p_admin_note), ''),
      reviewed_at = now(),
      reviewed_by = v_admin
  where id = p_document_id
  returning * into v_document;

  if v_document.document_type in ('identity','drivers_license') then
    update public.drivers
    set is_available = false,
        verification_status = case
          when p_status = 'rejected' then 'pending'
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
