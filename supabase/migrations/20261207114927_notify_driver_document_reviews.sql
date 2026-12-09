create or replace function public.notify_driver_document_review()
returns trigger language plpgsql security definer set search_path=''
as $function$
begin
 if new.review_status is distinct from old.review_status then
  insert into public.notifications(user_id,notification_type,title,body)
  values(new.driver_id,'driver_document_'||new.review_status,
   case when new.review_status='approved' then 'Verification document approved' else 'Verification document needs attention' end,
   initcap(replace(new.document_type,'_',' '))||case when new.review_status='approved' then ' was approved.' else ' was not approved. '||coalesce(nullif(new.review_note,''),'Please upload a clearer or corrected document.') end);
 end if;
 return new;
end;
$function$;
revoke all on function public.notify_driver_document_review() from public,anon,authenticated;
drop trigger if exists trg_notify_driver_document_review on public.driver_verification_documents;
create trigger trg_notify_driver_document_review after update of review_status on public.driver_verification_documents for each row execute function public.notify_driver_document_review();
alter publication supabase_realtime add table public.driver_verification_documents;

