-- Add requested Osun towns as selectable coming-soon service areas.
-- Keep them inactive until TIMOVO confirms local driver and support coverage.
insert into public.service_cities (city, state, country, is_active)
values
  ('Ikirun', 'Osun', 'Nigeria', false),
  ('Ile-Ife', 'Osun', 'Nigeria', false)
on conflict (city, state, country) do nothing;
