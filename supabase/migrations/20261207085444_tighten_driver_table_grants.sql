revoke all privileges on table public.drivers from anon;
revoke update, delete, truncate, references, trigger on table public.drivers from authenticated;
grant select, insert on table public.drivers to authenticated;

