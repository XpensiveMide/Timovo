\set ON_ERROR_STOP on

-- An aal1 administrator cannot review.
do $$
begin
  begin
    perform public.admin_review_vehicle_document(
      'dddddddd-dddd-4ddd-8ddd-dddddddddddd','approved','aal1 attempt'
    );
    raise exception 'aal1 review unexpectedly succeeded';
  exception when others then
    if sqlerrm='aal1 review unexpectedly succeeded' then raise; end if;
    if sqlerrm not like 'Administrator MFA verification required%' then raise; end if;
  end;
end $$;

-- A non-admin cannot gain access by claiming aal2.
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',true);
select set_config('request.jwt.claims','{"aal":"aal2"}',true);
do $$
begin
  begin
    perform public.admin_review_vehicle_document(
      'dddddddd-dddd-4ddd-8ddd-dddddddddddd','approved','non-admin attempt'
    );
    raise exception 'non-admin review unexpectedly succeeded';
  exception when others then
    if sqlerrm='non-admin review unexpectedly succeeded' then raise; end if;
    if sqlerrm not like 'Administrator MFA verification required%' then raise; end if;
  end;
end $$;
commit;

-- aal2 admin cannot mutate uploaded evidence or set a NULL review status.
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub','33333333-3333-4333-8333-333333333333',true);
select set_config('request.jwt.claims','{"aal":"aal2"}',true);
do $$
declare
  v_stmt text;
begin
  foreach v_stmt in array array[
    $q$update public.vehicle_verification_documents set object_path='tampered' where id='dddddddd-dddd-4ddd-8ddd-dddddddddddd'$q$,
    $q$update public.vehicle_verification_documents set document_type='vehicle_registration' where id='dddddddd-dddd-4ddd-8ddd-dddddddddddd'$q$,
    $q$update public.vehicle_verification_documents set valid_until=(now() at time zone 'Africa/Lagos')::date+90 where id='dddddddd-dddd-4ddd-8ddd-dddddddddddd'$q$,
    $q$update public.vehicle_verification_documents set vehicle_id='bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb' where id='dddddddd-dddd-4ddd-8ddd-dddddddddddd'$q$,
    $q$update public.vehicle_verification_documents set driver_id='22222222-2222-4222-8222-222222222222' where id='dddddddd-dddd-4ddd-8ddd-dddddddddddd'$q$,
    $q$update public.vehicle_verification_documents set review_status=null,reviewed_by=auth.uid(),reviewed_at=now() where id='dddddddd-dddd-4ddd-8ddd-dddddddddddd'$q$
  ] loop
    begin
      execute v_stmt;
      raise exception 'immutable evidence or NULL review status update unexpectedly succeeded';
    exception when others then
      if sqlerrm='immutable evidence or NULL review status update unexpectedly succeeded' then raise; end if;
      if sqlerrm not like 'Document ownership, type, file and expiry cannot be edited%'
        and sqlerrm not like 'A valid administrator review decision is required%' then
        raise;
      end if;
    end;
  end loop;
end $$;
commit;

-- Current insurance can be approved through the actual admin RPC.
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub','33333333-3333-4333-8333-333333333333',true);
select set_config('request.jwt.claims','{"aal":"aal2"}',true);
select public.admin_review_vehicle_document(
 'dddddddd-dddd-4ddd-8ddd-dddddddddddd','approved','current insurance accepted'
);
commit;

-- Expired insurance, expired registration, and missing mandatory expiry cannot be approved.
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub','33333333-3333-4333-8333-333333333333',true);
select set_config('request.jwt.claims','{"aal":"aal2"}',true);
do $$
begin
  begin
    perform public.admin_review_vehicle_document(
      'eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee','approved',null
    );
    raise exception 'expired roadworthiness approval unexpectedly succeeded';
  exception when others then
    if sqlerrm='expired roadworthiness approval unexpectedly succeeded' then raise; end if;
    if sqlerrm not like 'This document is expired or has no expiry date%' then raise; end if;
  end;
  begin
    perform public.admin_review_vehicle_document(
      'abababab-abab-4bab-8bab-abababababab','approved',null
    );
    raise exception 'missing insurance expiry approval unexpectedly succeeded';
  exception when others then
    if sqlerrm='missing insurance expiry approval unexpectedly succeeded' then raise; end if;
    if sqlerrm not like 'This document is expired or has no expiry date%' then raise; end if;
  end;
  begin
    perform public.admin_review_vehicle_document(
      'bcbcbcbc-bcbc-4bcb-8bcb-bcbcbcbcbcbc','approved',null
    );
    raise exception 'expired registration approval unexpectedly succeeded';
  exception when others then
    if sqlerrm='expired registration approval unexpectedly succeeded' then raise; end if;
    if sqlerrm not like 'An expired document cannot be approved%' then raise; end if;
  end;
  -- Registration with no expiry is permitted by the current policy.
  perform public.admin_review_vehicle_document(
    'ffffffff-ffff-4fff-8fff-ffffffffffff','approved','registration no expiry'
  );
end $$;
commit;

-- Rejecting a mandatory document during an active trip must fail without changing it.
insert into public.bookings values
 ('cccccccc-cccc-4ccc-8ccc-cccccccccccc',
  '11111111-1111-4111-8111-111111111111',
  'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','in_progress');
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub','33333333-3333-4333-8333-333333333333',true);
select set_config('request.jwt.claims','{"aal":"aal2"}',true);
do $$
begin
  begin
    perform public.admin_review_vehicle_document(
      'dddddddd-dddd-4ddd-8ddd-dddddddddddd','rejected','active trip attempt'
    );
    raise exception 'active-trip document rejection unexpectedly succeeded';
  exception when others then
    if sqlerrm='active-trip document rejection unexpectedly succeeded' then raise; end if;
    if sqlerrm not like 'This vehicle is assigned to an active trip%' then raise; end if;
  end;
end $$;
commit;

do $$
begin
  if (select review_status from public.vehicle_verification_documents
      where id='dddddddd-dddd-4ddd-8ddd-dddddddddddd') <> 'approved' then
    raise exception 'failed active-trip rejection changed document state';
  end if;
end $$;
select 'vehicle document MFA and evidence integrity fixture tests passed' as result;


-- The driver-document trigger itself must reject NULL review_status.
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub','33333333-3333-4333-8333-333333333333',true);
select set_config('request.jwt.claims','{"aal":"aal2"}',true);
do $$
begin
  begin
    update public.driver_verification_documents
    set review_status=null, reviewed_by=auth.uid(), reviewed_at=now()
    where id='12121212-1212-4212-8212-121212121212';
    raise exception 'NULL driver-document review status unexpectedly succeeded';
  exception when others then
    if sqlerrm='NULL driver-document review status unexpectedly succeeded' then raise; end if;
    if sqlerrm not like 'A valid administrator review decision is required%' then raise; end if;
  end;
end $$;
commit;

-- An aal2 admin may approve a current licence through the trigger.
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub','33333333-3333-4333-8333-333333333333',true);
select set_config('request.jwt.claims','{"aal":"aal2"}',true);
update public.driver_verification_documents
set review_status='approved', reviewed_by=auth.uid(), reviewed_at=now()
where id='12121212-1212-4212-8212-121212121212';
commit;

-- Core identity/licence rejection is blocked while the driver has an active trip.
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub','33333333-3333-4333-8333-333333333333',true);
select set_config('request.jwt.claims','{"aal":"aal2"}',true);
do $$
begin
  begin
    update public.driver_verification_documents
    set review_status='rejected', reviewed_by=auth.uid(), reviewed_at=now()
    where id='12121212-1212-4212-8212-121212121212';
    raise exception 'active-trip driver-document rejection unexpectedly succeeded';
  exception when others then
    if sqlerrm='active-trip driver-document rejection unexpectedly succeeded' then raise; end if;
    if sqlerrm not like 'This driver is assigned to an active trip%' then raise; end if;
  end;
end $$;
commit;

select 'vehicle and driver document review MFA fixture tests passed' as result;

-- The completed trip no longer blocks a later document rejection-reason check.
update public.bookings set status='completed'
where id='cccccccc-cccc-4ccc-8ccc-cccccccccccc';


-- The database rejects a vehicle-document rejection without an actionable reason,
-- even if a caller bypasses the inline admin form and invokes the RPC directly.
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub','33333333-3333-4333-8333-333333333333',true);
select set_config('request.jwt.claims','{"aal":"aal2"}',true);
do $$
begin
  begin
    perform public.admin_review_vehicle_document(
      'abababab-abab-4bab-8bab-abababababab','rejected',null
    );
    raise exception 'vehicle document rejection without reason unexpectedly succeeded';
  exception when others then
    if sqlerrm='vehicle document rejection without reason unexpectedly succeeded' then raise; end if;
    if sqlerrm not like 'A rejection reason of 5 to 500 characters is required%' then raise; end if;
  end;
  begin
    perform public.admin_review_vehicle_document(
      'abababab-abab-4bab-8bab-abababababab','rejected','bad'
    );
    raise exception 'short vehicle document rejection reason unexpectedly succeeded';
  exception when others then
    if sqlerrm='short vehicle document rejection reason unexpectedly succeeded' then raise; end if;
    if sqlerrm not like 'A rejection reason of 5 to 500 characters is required%' then raise; end if;
  end;
  perform public.admin_review_vehicle_document(
    'abababab-abab-4bab-8bab-abababababab','rejected','Upload current insurance evidence.'
  );
end $$;
commit;


-- After the active trip is completed, the driver identity/licence review path
-- also rejects direct status changes that omit a useful explanation.
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub','33333333-3333-4333-8333-333333333333',true);
select set_config('request.jwt.claims','{"aal":"aal2"}',true);
do $$
begin
  begin
    update public.driver_verification_documents
    set review_status='rejected', review_note=null, reviewed_by=auth.uid(), reviewed_at=now()
    where id='12121212-1212-4212-8212-121212121212';
    raise exception 'driver document rejection without reason unexpectedly succeeded';
  exception when others then
    if sqlerrm='driver document rejection without reason unexpectedly succeeded' then raise; end if;
    if sqlerrm not like 'A rejection reason of 5 to 500 characters is required%' then raise; end if;
  end;
  begin
    update public.driver_verification_documents
    set review_status='rejected', review_note='bad', reviewed_by=auth.uid(), reviewed_at=now()
    where id='12121212-1212-4212-8212-121212121212';
    raise exception 'short driver document rejection reason unexpectedly succeeded';
  exception when others then
    if sqlerrm='short driver document rejection reason unexpectedly succeeded' then raise; end if;
    if sqlerrm not like 'A rejection reason of 5 to 500 characters is required%' then raise; end if;
  end;
  update public.driver_verification_documents
  set review_status='rejected',
      review_note='Upload a clearer, valid replacement document.',
      reviewed_by=auth.uid(), reviewed_at=now()
  where id='12121212-1212-4212-8212-121212121212';
end $$;
commit;

select 'mandatory rejection-reason checks passed for driver and vehicle documents' as result;
