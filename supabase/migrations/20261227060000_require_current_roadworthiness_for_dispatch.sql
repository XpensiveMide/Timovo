-- Commercial TIMOVO vehicles must have a current approved roadworthiness certificate.
-- A missing certificate is not treated as compliant.
create or replace function public.vehicle_has_current_documents(p_vehicle_id uuid)
returns boolean
language sql
stable
security definer
set search_path to 'pg_catalog'
as $function$
  with latest as (
    select distinct on (d.document_type)
      d.document_type, d.review_status, d.valid_until
    from public.vehicle_verification_documents d
    where d.vehicle_id = p_vehicle_id
      and d.document_type in ('vehicle_registration','insurance','roadworthiness')
    order by d.document_type, d.submitted_at desc, d.id desc
  )
  select
    coalesce((
      select l.review_status = 'approved'
        and (l.valid_until is null or l.valid_until > ((now() at time zone 'Africa/Lagos')::date))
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
    ), false);
$function$;
