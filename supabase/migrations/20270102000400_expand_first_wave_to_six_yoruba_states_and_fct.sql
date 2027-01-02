-- Expand the first-wave readiness snapshot to the six Yoruba-majority South-West states
-- plus Abuja FCT. This changes the monitored rollout scope only; it does not
-- activate any city or approve any service mode.
DO $migration$
DECLARE
  v_definition text;
  v_old_state_city text := $old$
values ('Ekiti'::text,'Ado-Ekiti'::text),('Ondo'::text,'Akure'::text),
      ('Federal Capital Territory'::text,'Abuja'::text),('Lagos'::text,'Lagos'::text)
$old$;
  v_new_state_city text := $new$
values ('Ekiti'::text,'Ado-Ekiti'::text),('Ondo'::text,'Akure'::text),
      ('Federal Capital Territory'::text,'Abuja'::text),('Lagos'::text,'Lagos'::text),
      ('Ogun'::text,'Abeokuta'::text),('Osun'::text,'Osogbo'::text),
      ('Oyo'::text,'Ibadan'::text)
$new$;
  v_old_city_state text := $old$
values ('Ado-Ekiti'::text,'Ekiti'::text),('Akure'::text,'Ondo'::text),
      ('Abuja'::text,'Federal Capital Territory'::text),('Lagos'::text,'Lagos'::text)
$old$;
  v_new_city_state text := $new$
values ('Ado-Ekiti'::text,'Ekiti'::text),('Akure'::text,'Ondo'::text),
      ('Abuja'::text,'Federal Capital Territory'::text),('Lagos'::text,'Lagos'::text),
      ('Abeokuta'::text,'Ogun'::text),('Osogbo'::text,'Osun'::text),
      ('Ibadan'::text,'Oyo'::text)
$new$;
  v_old_order text := $old$case c.city when 'Ado-Ekiti' then 1 when 'Akure' then 2 when 'Abuja' then 3 else 4 end$old$;
  v_new_order text := $new$case c.city
      when 'Ado-Ekiti' then 1 when 'Akure' then 2 when 'Abuja' then 3
      when 'Lagos' then 4 when 'Abeokuta' then 5 when 'Osogbo' then 6
      when 'Ibadan' then 7 else 8 end$new$;
BEGIN
  v_definition := pg_get_functiondef('public.admin_get_launch_readiness()'::regprocedure);

  IF position('Abeokuta' in v_definition) > 0
     AND position('Ibadan' in v_definition) > 0
     AND position('Osogbo' in v_definition) > 0 THEN
    RAISE NOTICE 'Seven-market launch-readiness scope already present';
    RETURN;
  END IF;

  IF position(v_old_state_city in v_definition) = 0
     OR position(v_old_city_state in v_definition) = 0
     OR position(v_old_order in v_definition) = 0 THEN
    RAISE EXCEPTION 'Launch-readiness market scope changed; refusing unsafe text patch';
  END IF;

  v_definition := replace(v_definition, v_old_state_city, v_new_state_city);
  v_definition := replace(v_definition, v_old_city_state, v_new_city_state);
  v_definition := replace(v_definition, v_old_order, v_new_order);
  EXECUTE v_definition;
END
$migration$;
