
create or replace function private.disable_driver_after_core_document_upload()
returns trigger
language plpgsql
security definer
set search_path to 'pg_catalog', 'public', 'private'
as $function$
begin
  if new.document_type in ('identity', 'drivers_license')
     and not exists (
       select 1
       from public.bookings b
       where b.driver_id = new.driver_id
         and b.status in ('accepted', 'arrived', 'in_progress')
     )
  then
    -- Keep active trips and their live presence intact. The latest pending
    -- document already blocks dispatch readiness and future online activation.
    perform pg_catalog.set_config('timovo.driver_availability', 'on', true);

    update public.drivers
       set is_available = false
     where id = new.driver_id;
  end if;

  return new;
end;
$function$;

revoke all on function private.disable_driver_after_core_document_upload()
  from public, anon, authenticated;
