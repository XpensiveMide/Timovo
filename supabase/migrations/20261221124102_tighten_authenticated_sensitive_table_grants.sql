revoke all privileges on table public.driver_verification_documents from authenticated;
grant select, insert on table public.driver_verification_documents to authenticated;

revoke all privileges on table public.vehicle_verification_documents from authenticated;
grant select, insert on table public.vehicle_verification_documents to authenticated;

revoke all privileges on table public.trip_safety_reports from authenticated;
grant select on table public.trip_safety_reports to authenticated;
