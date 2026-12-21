revoke all privileges on table public.timovo_privacy_requests from authenticated;
grant select, insert, update on table public.timovo_privacy_requests to authenticated;

revoke all privileges on table public.trip_reviews from authenticated;
grant select on table public.trip_reviews to authenticated;
