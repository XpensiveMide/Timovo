-- Verify no client or service role can execute legacy negotiation RPCs.
do $$
declare
  signature text;
  role_name text;
  target_roles text[] := array['public','anon','authenticated','service_role'];
  signatures text[] := array[
    'public.customer_counter_driver_offer(uuid,numeric)',
    'public.driver_counter_customer_offer(uuid,numeric)',
    'public.driver_respond_to_counteroffer(uuid,boolean)',
    'public.customer_decline_driver_counteroffer(uuid)'
  ];
  function_oid oid;
begin
  foreach signature in array signatures loop
    function_oid := to_regprocedure(signature);
    if function_oid is null then
      raise exception 'FAIL: expected compatibility RPC missing: %', signature;
    end if;
    foreach role_name in array target_roles loop
      if has_function_privilege(role_name,function_oid,'EXECUTE') then
        raise exception 'FAIL: % can execute %', role_name, signature;
      end if;
    end loop;
    if obj_description(function_oid,'pg_proc') is null
      or position('disabled' in lower(obj_description(function_oid,'pg_proc'))) = 0 then
      raise exception 'FAIL: % must document its disabled compatibility status', signature;
    end if;
    raise notice 'PASS: % is retained for compatibility, documented disabled, and not executable by client/service roles', signature;
  end loop;
end $$;
