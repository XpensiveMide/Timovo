do $$
begin
  if not exists (
    select 1 from pg_constraint
    where conrelid='public.trip_messages'::regclass
      and conname='trip_messages_body_length_check'
  ) then
    alter table public.trip_messages
      add constraint trip_messages_body_length_check
      check (length(btrim(body)) between 1 and 1000);
  end if;
end
$$;
