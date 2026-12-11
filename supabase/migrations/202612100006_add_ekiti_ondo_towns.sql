-- Add requested Ekiti and Ondo towns as selectable coming-soon service areas.
-- Keep them inactive until TIMOVO confirms local driver and support coverage.
insert into public.service_cities (city, state, country, is_active)
values
  ('Igbara-Odo', 'Ekiti', 'Nigeria', false),
  ('Oye-Ekiti', 'Ekiti', 'Nigeria', false),
  ('Okitipupa', 'Ondo', 'Nigeria', false),
  ('Odigbo', 'Ondo', 'Nigeria', false)
on conflict (city, state, country) do nothing;
