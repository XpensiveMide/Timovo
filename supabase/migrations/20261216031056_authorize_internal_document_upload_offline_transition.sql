create or replace function private.disable_driver_after_core_document_upload()
returns trigger
language plpgsql
security definer
set search_path = pg_catalog, public, private
as $function$
begin
  if new.document_type in ('identity', 'drivers_license') then
    -- Reuse the existing protected availability transition used by the driver RPC.
    perform pg_catalog.set_config('timovo.driver_availability', 'on', true);

    update public.drivers
    set is_available = false
    where id = new.driver_id;
  end if;

  return new;
end;
$function$;
revoke all on function private.disable_driver_after_core_document_upload() from public, anon, authenticated;