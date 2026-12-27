-- Roadworthiness is mandatory for every commercial vehicle TIMOVO dispatches.
insert into public.vehicle_verification_documents(vehicle_id,document_type,review_status,valid_until,submitted_at)
values
 ('30000000-0000-4000-8000-000000000001','vehicle_registration','approved',null,now()),
 ('30000000-0000-4000-8000-000000000001','insurance','approved',(now() at time zone 'Africa/Lagos')::date + 30,now()),
 ('30000000-0000-4000-8000-000000000002','vehicle_registration','approved',null,now()),
 ('30000000-0000-4000-8000-000000000002','insurance','approved',(now() at time zone 'Africa/Lagos')::date + 30,now()),
 ('30000000-0000-4000-8000-000000000002','roadworthiness','approved',(now() at time zone 'Africa/Lagos')::date + 30,now()),
 ('30000000-0000-4000-8000-000000000003','vehicle_registration','approved',null,now()),
 ('30000000-0000-4000-8000-000000000003','insurance','approved',(now() at time zone 'Africa/Lagos')::date + 30,now()),
 ('30000000-0000-4000-8000-000000000003','roadworthiness','approved',(now() at time zone 'Africa/Lagos')::date - 1,now()),
 ('30000000-0000-4000-8000-000000000004','vehicle_registration','approved',null,now()),
 ('30000000-0000-4000-8000-000000000004','insurance','approved',(now() at time zone 'Africa/Lagos')::date + 30,now()),
 ('30000000-0000-4000-8000-000000000004','roadworthiness','approved',(now() at time zone 'Africa/Lagos')::date + 30,now()-interval '1 day'),
 ('30000000-0000-4000-8000-000000000004','roadworthiness','pending',(now() at time zone 'Africa/Lagos')::date + 45,now()),
 ('30000000-0000-4000-8000-000000000005','vehicle_registration','approved',null,now()),
 ('30000000-0000-4000-8000-000000000005','insurance','pending',(now() at time zone 'Africa/Lagos')::date + 30,now()),
 ('30000000-0000-4000-8000-000000000005','roadworthiness','approved',(now() at time zone 'Africa/Lagos')::date + 30,now());

do $test$
begin
  if public.vehicle_has_current_documents('30000000-0000-4000-8000-000000000001') then
    raise exception 'Vehicle with no roadworthiness certificate must not be dispatch-ready';
  end if;
  if not public.vehicle_has_current_documents('30000000-0000-4000-8000-000000000002') then
    raise exception 'Vehicle with all three current approved documents should be dispatch-ready';
  end if;
  if public.vehicle_has_current_documents('30000000-0000-4000-8000-000000000003') then
    raise exception 'Expired roadworthiness certificate must block dispatch';
  end if;
  if public.vehicle_has_current_documents('30000000-0000-4000-8000-000000000004') then
    raise exception 'A newer pending roadworthiness replacement must supersede the older approval';
  end if;
  if public.vehicle_has_current_documents('30000000-0000-4000-8000-000000000005') then
    raise exception 'Pending insurance must block dispatch';
  end if;
end
$test$;
