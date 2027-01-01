
alter table public.driver_verification_documents
  drop constraint driver_verification_documents_driver_id_fkey;
alter table public.driver_verification_documents
  add constraint driver_verification_documents_driver_id_fkey
  foreign key (driver_id) references public.drivers(id) on delete restrict;

alter table public.vehicle_verification_documents
  drop constraint vehicle_verification_documents_driver_id_fkey;
alter table public.vehicle_verification_documents
  add constraint vehicle_verification_documents_driver_id_fkey
  foreign key (driver_id) references public.drivers(id) on delete restrict;

alter table public.vehicle_verification_documents
  drop constraint vehicle_verification_documents_vehicle_id_fkey;
alter table public.vehicle_verification_documents
  add constraint vehicle_verification_documents_vehicle_id_fkey
  foreign key (vehicle_id) references public.vehicles(id) on delete restrict;
