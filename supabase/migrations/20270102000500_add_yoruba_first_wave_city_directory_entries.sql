-- Add core South-West operating-city directory entries for TIMOVO's expanded
-- first-wave geography. These are discoverable locations only: all remain inactive
-- unless separately enabled after the applicable city/service approvals.
INSERT INTO public.service_cities(city,state,country,is_active)
SELECT v.city,v.state,'Nigeria',false
FROM (VALUES
  ('Ibadan','Oyo'),
  ('Ogbomoso','Oyo'),
  ('Abeokuta','Ogun'),
  ('Sagamu','Ogun'),
  ('Ijebu-Ode','Ogun'),
  ('Osogbo','Osun'),
  ('Ile-Ife','Osun')
) AS v(city,state)
WHERE NOT EXISTS (
  SELECT 1
  FROM public.service_cities s
  WHERE lower(s.city)=lower(v.city)
    AND lower(s.state)=lower(v.state)
    AND s.country='Nigeria'
);
