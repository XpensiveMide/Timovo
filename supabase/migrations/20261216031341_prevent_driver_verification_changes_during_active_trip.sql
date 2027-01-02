
create or replace function public.admin_set_driver_verification(
  p_driver_id uuid,
  p_status text
)
returns jsonb
language plpgsql
security definer
set search_path to 'pg_catalog'
as $function$
declare
  v_admin_id uuid := auth.uid();
  v_result jsonb;
begin
  perform public.assert_admin_mfa();

  if v_admin_id is null or not exists (
    select 1 from public.admin_users a where a.user_id = v_admin_id
  ) then
    raise exception 'Administrator access required';
  end if;

  if p_status not in ('approved','rejected') then
    raise exception 'Status must be approved or rejected';
  end if;

  perform 1 from public.drivers where id = p_driver_id for update;
  if not found then
    raise exception 'Driver application not found';
  end if;

  if exists (
    select 1 from public.bookings b
    where b.driver_id = p_driver_id
      and b.status in ('accepted','arrived','in_progress')
  ) then
    raise exception 'Finish the active trip before changing driver verification. Live trip tracking must remain uninterrupted.';
  end if;

  if p_status = 'approved' then
    if not exists (
      select 1
      from public.driver_verification_documents d
      where d.driver_id = p_driver_id
        and d.document_type = 'identity'
        and d.review_status = 'approved'
        and d.id = (
          select latest.id
          from public.driver_verification_documents latest
          where latest.driver_id = p_driver_id
            and latest.document_type = 'identity'
          order by latest.submitted_at desc, latest.id desc
          limit 1
        )
    ) then
      raise exception 'Cannot approve driver until the latest identity document is approved';
    end if;

    if not public.driver_has_current_license(p_driver_id) then
      raise exception 'Cannot approve driver until the latest driver licence is approved and current';
    end if;
  end if;

  update public.drivers
  set verification_status = p_status,
      is_available = false
  where id = p_driver_id
  returning jsonb_build_object(
    'driver_id', id,
    'verification_status', verification_status,
    'is_available', is_available
  ) into v_result;

  return v_result;
end;
$function$;
