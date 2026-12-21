-- Add live-session checks to every authenticated-callable SECURITY DEFINER RPC.
-- The bearer-token public trip-share endpoint is deliberately excluded: it is
-- designed to work for a trusted recipient who is not logged into TIMOVO.
-- This migration is branch-only and must be tested against a disposable DB.

do $migration$
declare
  r record;
  v_definition text;
  v_body_start integer;
  v_body_end integer;
  v_begin_pos integer;
  v_body text;
  v_prefix text;
  v_suffix text;
  v_new_definition text;
  v_marker constant text := 'AS $function$';
  v_close constant text := '$function$';
  v_guard constant text := E'\n  IF NOT private.timovo_session_is_active() THEN\n    RAISE EXCEPTION ''TIMOVO session is no longer active. Sign in again.'' USING ERRCODE = ''42501'';\n  END IF;\n';
begin
  for r in
    select p.oid, p.proname, l.lanname, p.proretset, pg_get_functiondef(p.oid) as definition
    from pg_proc p
    join pg_namespace n on n.oid = p.pronamespace
    join pg_language l on l.oid = p.prolang
    where n.nspname = 'public'
      and p.prosecdef
      and has_function_privilege('authenticated', p.oid, 'EXECUTE')
      and p.proname <> 'get_public_trip_share'
      -- Exclude trigger-returning functions even when their triggers live in
      -- hosted schemas (auth/storage) omitted from the schema-only CI snapshot.
      -- Auth signup invokes handle_new_user before a JWT session exists.
      and p.prorettype <> 'trigger'::regtype
      and not exists (select 1 from pg_trigger t where t.tgfoid = p.oid and not t.tgisinternal)
      and l.lanname in ('plpgsql','sql')
    order by p.proname
  loop
    v_definition := r.definition;

    if position('private.timovo_session_is_active' in v_definition) > 0 then
      continue;
    end if;

    v_body_start := position(v_marker in v_definition) + char_length(v_marker);
    v_body_end := char_length(v_definition)
      - position(reverse(v_close) in reverse(v_definition))
      - char_length(v_close) + 2;

    if v_body_start <= char_length(v_marker)
       or v_body_end <= v_body_start then
      raise exception 'Could not locate function body for %', r.proname;
    end if;

    v_body := substring(v_definition from v_body_start for v_body_end - v_body_start);
    v_prefix := substring(v_definition from 1 for v_body_start - 1);
    v_suffix := substring(v_definition from v_body_end + char_length(v_close));

    if r.lanname = 'plpgsql' then
      -- Insert immediately after the executable block BEGIN.
      v_begin_pos := position(E'\nBEGIN' in upper(v_body));
      if v_begin_pos > 0 then
        v_begin_pos := v_begin_pos + 1;
      else
        -- pg_get_functiondef may place a compact function's DECLARE/BEGIN
        -- block on the same line as AS $function$.
        v_begin_pos := position('BEGIN' in upper(v_body));
      end if;
      if v_begin_pos = 0 then
        raise exception 'Could not locate PL/pgSQL BEGIN for %', r.proname;
      end if;
      v_body := substring(v_body from 1 for v_begin_pos + 4)
        || v_guard
        || substring(v_body from v_begin_pos + 5);
      v_new_definition := v_prefix || v_body || v_close || v_suffix;
    else
      -- SQL functions can return TABLE/SETOF rows or one scalar value.
      -- Preserve set-returning semantics with RETURN QUERY; scalar SELECTs
      -- become a scalar subquery in RETURN (...).
      v_body := rtrim(v_body, E' ;\t\n\r');
      v_prefix := replace(v_prefix, 'LANGUAGE sql', 'LANGUAGE plpgsql');
      if r.proretset then
        v_new_definition := v_prefix
          || E'\nBEGIN\n' || v_guard
          || '  RETURN QUERY ' || v_body || ';'
          || E'\nEND;\n'
          || v_close || v_suffix;
      else
        v_new_definition := v_prefix
          || E'\nBEGIN\n' || v_guard
          || '  RETURN (' || v_body || ');'
          || E'\nEND;\n'
          || v_close || v_suffix;
      end if;
    end if;

    execute v_new_definition;
  end loop;

  if exists (
    select 1
    from pg_proc p
    join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public'
      and p.prosecdef
      and has_function_privilege('authenticated', p.oid, 'EXECUTE')
      and p.proname <> 'get_public_trip_share'
      and p.prorettype <> 'trigger'::regtype
      and not exists (select 1 from pg_trigger t where t.tgfoid = p.oid and not t.tgisinternal)
      and position('private.timovo_session_is_active' in pg_get_functiondef(p.oid)) = 0
  ) then
    raise exception 'At least one authenticated-callable SECURITY DEFINER RPC is missing the TIMOVO live-session guard';
  end if;
end;
$migration$;
