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
    select p.oid, p.proname, l.lanname, pg_get_functiondef(p.oid) as definition
    from pg_proc p
    join pg_namespace n on n.oid = p.pronamespace
    join pg_language l on l.oid = p.prolang
    where n.nspname = 'public'
      and p.prosecdef
      and has_function_privilege('authenticated', p.oid, 'EXECUTE')
      and p.proname <> 'get_public_trip_share'
      and l.lanname in ('plpgsql','sql')
    order by p.proname
  loop
    v_definition := r.definition;

    -- Make the migration safe to retry if an individual function already has
    -- the live-session check in its body.
    if position('private.timovo_session_is_active' in v_definition) > 0 then
      continue;
    end if;

    v_body_start := position(v_marker in v_definition) + char_length(v_marker);
    -- Return the exclusive end position of the body: the first character
    -- of the final closing delimiter. The suffix is copied from immediately
    -- after that delimiter below.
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
      -- All current authenticated-callable PL/pgSQL SECURITY DEFINER RPCs
      -- have a standard DECLARE/BEGIN body. Insert after executable BEGIN,
      -- preserving every existing declaration and authorization check.
      -- pg_get_functiondef emits the executable block BEGIN on its own line.
      -- Match that line rather than the word BEGIN in a preceding comment/string.
      v_begin_pos := position(E'\nBEGIN' in upper(v_body));
      if v_begin_pos = 0 then
        raise exception 'Could not locate PL/pgSQL BEGIN for %', r.proname;
      end if;
      v_begin_pos := v_begin_pos + 1;

      v_body := substring(v_body from 1 for v_begin_pos + 4)
        || v_guard
        || substring(v_body from v_begin_pos + 5);

      v_new_definition := v_prefix || v_body || v_close || v_suffix;
    else
      -- The three SQL SECURITY DEFINER RPCs return TABLE rows. Convert each
      -- into an equivalent PL/pgSQL RETURN QUERY wrapper, preserving the
      -- original SELECT and the function's signature, volatility and config.
      if position('RETURNS TABLE' in upper(v_definition)) = 0 then
        raise exception 'Unexpected SQL function return type for %', r.proname;
      end if;

      -- pg_get_functiondef can retain trailing whitespace after the SQL
      -- statement terminator. Strip all trailing terminators/whitespace,
      -- then add exactly one semicolon in the RETURN QUERY wrapper.
      v_body := regexp_replace(v_body, '[;[:space:]]+

      v_prefix := replace(v_prefix, 'LANGUAGE sql', 'LANGUAGE plpgsql');
      v_new_definition := v_prefix
        || E'\nBEGIN\n' || v_guard
        || '  RETURN QUERY ' || v_body || ';'
        || E'\nEND;\n'
        || '$function$' || v_suffix;
    end if;

    execute v_new_definition;
  end loop;

  -- Fail the migration if any authenticated-callable SECURITY DEFINER RPC
  -- (other than the intentional public bearer-link endpoint) was missed.
  if exists (
    select 1
    from pg_proc p
    join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public'
      and p.prosecdef
      and has_function_privilege('authenticated', p.oid, 'EXECUTE')
      and p.proname <> 'get_public_trip_share'
      and position('private.timovo_session_is_active' in pg_get_functiondef(p.oid)) = 0
  ) then
    raise exception 'At least one authenticated-callable SECURITY DEFINER RPC is missing the TIMOVO live-session guard';
  end if;
end;
$migration$;
, '');

      v_prefix := replace(v_prefix, 'LANGUAGE sql', 'LANGUAGE plpgsql');
      v_new_definition := v_prefix
        || E'\nBEGIN\n' || v_guard
        || '  RETURN QUERY ' || v_body || ';'
        || E'\nEND;\n'
        || '$function$' || v_suffix;
    end if;

    execute v_new_definition;
  end loop;

  -- Fail the migration if any authenticated-callable SECURITY DEFINER RPC
  -- (other than the intentional public bearer-link endpoint) was missed.
  if exists (
    select 1
    from pg_proc p
    join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public'
      and p.prosecdef
      and has_function_privilege('authenticated', p.oid, 'EXECUTE')
      and p.proname <> 'get_public_trip_share'
      and position('private.timovo_session_is_active' in pg_get_functiondef(p.oid)) = 0
  ) then
    raise exception 'At least one authenticated-callable SECURITY DEFINER RPC is missing the TIMOVO live-session guard';
  end if;
end;
$migration$;
