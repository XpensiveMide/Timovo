
alter table public.timovo_privacy_request_events
  drop constraint timovo_privacy_request_events_request_id_fkey;

alter table public.timovo_privacy_request_events
  add constraint timovo_privacy_request_events_request_id_fkey
  foreign key (request_id)
  references public.timovo_privacy_requests(id)
  on delete restrict;
