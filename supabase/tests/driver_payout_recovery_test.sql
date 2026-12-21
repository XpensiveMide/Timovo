\set ON_ERROR_STOP on
insert into public.drivers(id,verification_status) values
 ('00000000-0000-0000-0000-000000000001','approved');
insert into public.timovo_driver_payout_requests
 (id,driver_id,amount,status,provider_reference,transfer_initiated_at)
values
 ('20000000-0000-0000-0000-000000000001','00000000-0000-0000-0000-000000000001',1500,'processing','tmv_unsubmitted',now()-interval '10 minutes'),
 ('20000000-0000-0000-0000-000000000002','00000000-0000-0000-0000-000000000001',2000,'processing','tmv_submitted',now()-interval '10 minutes');
select set_config('request.jwt.claims','{"role":"service_role"}',false);

do $$
declare r jsonb; marked boolean; n integer;
begin
 r:=public.timovo_release_unsubmitted_driver_payout(
  '20000000-0000-0000-0000-000000000001','tmv_unsubmitted','worker stopped before external request');
 if r->>'released'<>'true' then raise exception 'Unsubmitted payout was not safely released: %',r; end if;
 if not exists(select 1 from public.timovo_driver_payout_requests where id='20000000-0000-0000-0000-000000000001' and status='requested' and provider_reference is null) then
  raise exception 'Unsubmitted payout did not return to requested queue';
 end if;

 marked:=public.timovo_mark_driver_payout_submitted('20000000-0000-0000-0000-000000000002','tmv_submitted');
 if not marked then raise exception 'Could not mark transfer submission'; end if;
 begin
  perform public.timovo_release_unsubmitted_driver_payout(
   '20000000-0000-0000-0000-000000000002','tmv_submitted','must not release');
  raise exception 'Submitted payout was incorrectly released';
 exception when others then
  if sqlerrm='Submitted payout was incorrectly released' then raise; end if;
 end;
 select count(*) into n from public.timovo_recover_stale_driver_payouts_v2(5,30)
 where request_id='20000000-0000-0000-0000-000000000002' and transfer_submitted_at is not null;
 if n<>1 then raise exception 'Stale recovery did not return submitted marker'; end if;
end $$;

select 'PASS: pre-submit claims can be requeued; potentially submitted transfers remain reserved for provider verification' as test_result;
