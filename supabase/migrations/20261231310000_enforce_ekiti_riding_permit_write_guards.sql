-- Extend Ekiti motorcycle riding-permit support through the driver's
-- document CHECK constraint, write/expiry guard and post-upload availability
-- guard. Preserve the existing active-trip exception.

begin;

alter table public.driver_verification_documents
  drop constraint if exists driver_verification_documents_document_type_check;

alter table public.driver_verification_documents
  add constraint driver_verification_documents_document_type_check
  check (document_type in (
    'identity','drivers_license','vehicle_registration','insurance','ekiti_riding_permit'
  ));

create or replace function public.guard_driver_document_expiry()
returns trigger
language plpgsql
security definer
set search_path = 'pg_catalog'
as $function$
declare
  v_admin boolean;
begin
  if tg_op = 'INSERT' then
    if new.driver_id is distinct from auth.uid() then
      raise exception 'You can only upload your own verification documents';
    end if;
    if not exists (
      select 1 from storage.objects o
      where o.bucket_id='driver-documents' and o.name=new.object_path
    ) then
      raise exception 'The uploaded private document file could not be verified. Upload it again.';
    end if;
    if new.document_type in ('drivers_license','ekiti_riding_permit')
      and (new.valid_until is null
        or new.valid_until <= ((now() at time zone 'Africa/Lagos')::date)) then
      raise exception 'Enter a future expiry date for driver licence and Ekiti riding permit documents';
    end if;
    new.review_status := 'pending';
    new.review_note := null;
    new.reviewed_at := null;
    new.reviewed_by := null;
    return new;
  end if;

  select exists (
    select 1 from public.admin_users a where a.user_id=auth.uid()
  ) into v_admin;
  if not v_admin then
    raise exception 'Only TIMOVO administrators can review verification documents';
  end if;
  if new.driver_id is distinct from old.driver_id
    or new.document_type is distinct from old.document_type
    or new.object_path is distinct from old.object_path
    or new.valid_until is distinct from old.valid_until then
    raise exception 'Document ownership, type, file and expiry cannot be edited. Upload a replacement.';
  end if;
  if new.review_status is null
    or new.review_status not in ('approved','rejected')
    or new.reviewed_by is distinct from auth.uid()
    or new.reviewed_at is null then
    raise exception 'A valid administrator review decision is required';
  end if;

  perform 1 from public.drivers where id=old.driver_id for update;
  if not found then raise exception 'The document owner is no longer a registered driver'; end if;

  if new.review_status='approved' and not exists (
    select 1 from storage.objects o
    where o.bucket_id='driver-documents' and o.name=new.object_path
  ) then
    raise exception 'The private document file is missing. Request a replacement before approval.';
  end if;
  if new.review_status='approved'
    and new.valid_until is not null
    and new.valid_until < ((now() at time zone 'Africa/Lagos')::date) then
    raise exception 'An expired document cannot be approved';
  end if;
  if new.review_status='approved'
    and new.document_type in ('drivers_license','ekiti_riding_permit')
    and (new.valid_until is null
      or new.valid_until <= ((now() at time zone 'Africa/Lagos')::date)) then
    raise exception 'A current document with a future expiry date is required';
  end if;
  if new.review_status='rejected'
    and new.document_type in ('identity','drivers_license')
    and exists (
      select 1 from public.bookings b
      where b.driver_id=old.driver_id
        and b.status in ('accepted','arrived','in_progress')
    ) then
    raise exception 'This driver is assigned to an active trip. Finish the trip before rejecting identity or licence documents.';
  end if;
  if new.review_status='rejected'
    and new.document_type in ('identity','drivers_license') then
    update public.drivers
    set verification_status='pending',is_available=false
    where id=old.driver_id;
  end if;
  return new;
end;
$function$;

create or replace function private.disable_driver_after_core_document_upload()
returns trigger
language plpgsql
security definer
set search_path = 'pg_catalog','public','private'
as $function$
begin
  if new.document_type in ('identity','drivers_license','ekiti_riding_permit')
    and not exists (
      select 1 from public.bookings b
      where b.driver_id = new.driver_id
        and b.status in ('accepted','arrived','in_progress')
    ) then
    perform pg_catalog.set_config('timovo.driver_availability','on',true);
    update public.drivers set is_available=false where id=new.driver_id;
  end if;
  return new;
end;
$function$;

revoke all on function private.disable_driver_after_core_document_upload() from public,anon,authenticated;

-- Preserve the existing own-document submission path; the INSERT RLS policy
-- restricts authenticated drivers to their own pending evidence.
grant insert on table public.driver_verification_documents to authenticated;

commit;
