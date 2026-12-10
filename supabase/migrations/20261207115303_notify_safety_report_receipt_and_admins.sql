create or replace function public.notify_new_trip_safety_report()
returns trigger language plpgsql security definer set search_path=''
as $function$
begin
 insert into public.notifications(user_id,notification_type,title,body,booking_id)
 values(new.reporter_id,'safety_report_received','Safety report received','TIMOVO has received your report. Our team will review it.',new.booking_id);
 insert into public.notifications(user_id,notification_type,title,body,booking_id)
 select a.user_id,'new_safety_report','New safety report','A new trip safety report requires review. Report reference: '||new.id::text,new.booking_id
 from public.admin_users a;
 return new;
end;
$function$;
revoke all on function public.notify_new_trip_safety_report() from public,anon,authenticated;
drop trigger if exists trg_notify_new_trip_safety_report on public.trip_safety_reports;
create trigger trg_notify_new_trip_safety_report after insert on public.trip_safety_reports for each row execute function public.notify_new_trip_safety_report();

