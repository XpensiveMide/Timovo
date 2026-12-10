-- READ-ONLY VERIFICATION. Run only after forward proposal is applied
-- to an isolated environment. This script makes no changes.

WITH expected_objects(object_name, object_type) AS (
  VALUES
    ('booking_service_details','table'),
    ('booking_service_recipient_contacts','table'),
    ('booking_creation_idempotency','table'),
    ('create_customer_booking_with_details','function'),
    ('guard_booking_service_details','function'),
    ('guard_booking_recipient_contact','function')
),
object_status AS (
  SELECT e.object_name, e.object_type,
    CASE
      WHEN e.object_type='table' THEN
        CASE WHEN e.object_name='booking_creation_idempotency'
          THEN pg_catalog.to_regclass('timovo_private.booking_creation_idempotency') IS NOT NULL
          ELSE pg_catalog.to_regclass('public.'||e.object_name) IS NOT NULL
        END
      ELSE pg_catalog.to_regprocedure(
        CASE e.object_name
          WHEN 'create_customer_booking_with_details'
            THEN 'public.create_customer_booking_with_details(text,text,text,text,text,text,text,jsonb,uuid)'
          ELSE 'public.'||e.object_name||'()'
        END
      ) IS NOT NULL
    END AS is_present
  FROM expected_objects e
)
SELECT 'object_exists' AS check_type, object_name AS subject, is_present AS passed
FROM object_status
UNION ALL
SELECT 'rls_enabled', c.relname,
       c.relrowsecurity
FROM pg_catalog.pg_class c
JOIN pg_catalog.pg_namespace n ON n.oid=c.relnamespace
WHERE (n.nspname='public' AND c.relname IN (
    'booking_service_details','booking_service_recipient_contacts'
  ))
   OR (n.nspname='timovo_private' AND c.relname='booking_creation_idempotency')
UNION ALL
SELECT 'rls_enabled_expected', x.relation_name,
       COALESCE((
         SELECT c.relrowsecurity
         FROM pg_catalog.pg_class c
         WHERE c.oid=pg_catalog.to_regclass(x.relation_name)
       ),false)
FROM (VALUES
  ('public.booking_service_details'),
  ('public.booking_service_recipient_contacts'),
  ('timovo_private.booking_creation_idempotency')
) AS x(relation_name)
UNION ALL
SELECT 'expected_policy_exists', x.policy_name,
       EXISTS (
         SELECT 1
         FROM pg_catalog.pg_policies p
         WHERE p.schemaname=x.schema_name
           AND p.tablename=x.table_name
           AND p.policyname=x.policy_name
       )
FROM (VALUES
  ('public','booking_service_details','booking_service_details_visible_with_parent_booking'),
  ('public','booking_service_details','booking_service_details_customer_insert_pending'),
  ('public','booking_service_details','booking_service_details_customer_update_before_offer'),
  ('public','booking_service_recipient_contacts','booking_recipient_contact_customer_read'),
  ('public','booking_service_recipient_contacts','booking_recipient_contact_assigned_driver_read_in_progress'),
  ('public','booking_service_recipient_contacts','booking_recipient_contact_customer_insert_pending'),
  ('public','booking_service_recipient_contacts','booking_recipient_contact_customer_update_before_offer'),
  ('timovo_private','booking_creation_idempotency','booking_creation_idempotency_customer_read'),
  ('timovo_private','booking_creation_idempotency','booking_creation_idempotency_customer_insert')
) AS x(schema_name,table_name,policy_name)
UNION ALL
SELECT 'policy_present', t.relname||'.'||p.policyname, true
FROM pg_catalog.pg_policies p
JOIN pg_catalog.pg_namespace n ON n.nspname=p.schemaname
JOIN pg_catalog.pg_class t ON t.relname=p.tablename AND t.relnamespace=n.oid
WHERE (p.schemaname='public' AND p.tablename IN (
    'booking_service_details','booking_service_recipient_contacts'
  ))
   OR (p.schemaname='timovo_private' AND p.tablename='booking_creation_idempotency')
UNION ALL
SELECT 'authenticated_select', x.table_name,
       pg_catalog.has_table_privilege('authenticated','public.'||x.table_name,'SELECT')
FROM (VALUES
  ('booking_service_details'),
  ('booking_service_recipient_contacts')
) AS x(table_name)
UNION ALL
SELECT 'anon_select_denied', x.table_name,
       NOT pg_catalog.has_table_privilege('anon','public.'||x.table_name,'SELECT')
FROM (VALUES
  ('booking_service_details'),
  ('booking_service_recipient_contacts')
) AS x(table_name)
UNION ALL
SELECT 'service_role_table_access_denied', x.table_name,
       NOT pg_catalog.has_table_privilege('service_role','public.'||x.table_name,'SELECT')
FROM (VALUES
  ('booking_service_details'),
  ('booking_service_recipient_contacts')
) AS x(table_name)
UNION ALL
SELECT 'private_idempotency_authenticated_select',
       'timovo_private.booking_creation_idempotency',
       pg_catalog.has_table_privilege('authenticated','timovo_private.booking_creation_idempotency','SELECT')
UNION ALL
SELECT 'private_idempotency_authenticated_insert',
       'timovo_private.booking_creation_idempotency',
       pg_catalog.has_table_privilege('authenticated','timovo_private.booking_creation_idempotency','INSERT')
UNION ALL
SELECT 'private_idempotency_anon_select_denied',
       'timovo_private.booking_creation_idempotency',
       NOT pg_catalog.has_table_privilege('anon','timovo_private.booking_creation_idempotency','SELECT')
UNION ALL
SELECT 'private_idempotency_service_role_select_denied',
       'timovo_private.booking_creation_idempotency',
       NOT pg_catalog.has_table_privilege('service_role','timovo_private.booking_creation_idempotency','SELECT')
UNION ALL
SELECT 'private_schema_authenticated_usage',
       'timovo_private',
       pg_catalog.has_schema_privilege('authenticated','timovo_private','USAGE')
UNION ALL
SELECT 'private_schema_authenticated_create_denied',
       'timovo_private',
       NOT pg_catalog.has_schema_privilege('authenticated','timovo_private','CREATE')
UNION ALL
SELECT 'private_schema_anon_usage_denied',
       'timovo_private',
       NOT pg_catalog.has_schema_privilege('anon','timovo_private','USAGE')
UNION ALL
SELECT 'private_schema_service_role_usage_denied',
       'timovo_private',
       NOT pg_catalog.has_schema_privilege('service_role','timovo_private','USAGE')
UNION ALL
SELECT 'rpc_security_invoker', p.proname, NOT p.prosecdef
FROM pg_catalog.pg_proc p
JOIN pg_catalog.pg_namespace n ON n.oid=p.pronamespace
WHERE n.nspname='public'
  AND p.proname='create_customer_booking_with_details'
UNION ALL
SELECT 'rpc_search_path_empty', p.proname,
       COALESCE(p.proconfig @> ARRAY['search_path=""'],false)
FROM pg_catalog.pg_proc p
JOIN pg_catalog.pg_namespace n ON n.oid=p.pronamespace
WHERE n.nspname='public'
  AND p.proname='create_customer_booking_with_details'
UNION ALL
SELECT 'rpc_authenticated_execute', 'create_customer_booking_with_details',
       pg_catalog.has_function_privilege(
         'authenticated',
         'public.create_customer_booking_with_details(text,text,text,text,text,text,text,jsonb,uuid)',
         'EXECUTE'
       )
UNION ALL
SELECT 'rpc_anon_execute_denied', 'create_customer_booking_with_details',
       NOT pg_catalog.has_function_privilege(
         'anon',
         'public.create_customer_booking_with_details(text,text,text,text,text,text,text,jsonb,uuid)',
         'EXECUTE'
       )
UNION ALL
SELECT 'details_customer_update_column', x.column_name,
       pg_catalog.has_column_privilege(
         'authenticated','public.booking_service_details',x.column_name,'UPDATE'
       )
FROM (VALUES ('passenger_count'),('parcel_description'),('cargo_description')) x(column_name)
UNION ALL
SELECT 'details_identity_column_not_updatable', x.column_name,
       NOT pg_catalog.has_column_privilege(
         'authenticated','public.booking_service_details',x.column_name,'UPDATE'
       )
FROM (VALUES ('booking_id'),('service_type'),('schema_version'),('created_at'),('updated_at')) x(column_name)
UNION ALL
SELECT 'recipient_contact_update_fields', x.column_name,
       pg_catalog.has_column_privilege(
         'authenticated','public.booking_service_recipient_contacts',x.column_name,'UPDATE'
       )
FROM (VALUES ('recipient_name'),('recipient_phone')) x(column_name)
UNION ALL
SELECT 'recipient_contact_not_visible_to_anon', 'booking_service_recipient_contacts',
       NOT pg_catalog.has_table_privilege('anon','public.booking_service_recipient_contacts','SELECT')
UNION ALL
SELECT 'trigger_guard_is_security_definer', p.proname, p.prosecdef
FROM pg_catalog.pg_proc p
JOIN pg_catalog.pg_namespace n ON n.oid=p.pronamespace
WHERE n.nspname='public'
  AND p.proname IN ('guard_booking_service_details','guard_booking_recipient_contact')
UNION ALL
SELECT 'trigger_guard_search_path_empty', p.proname,
       COALESCE(p.proconfig @> ARRAY['search_path=""'],false)
FROM pg_catalog.pg_proc p
JOIN pg_catalog.pg_namespace n ON n.oid=p.pronamespace
WHERE n.nspname='public'
  AND p.proname IN ('guard_booking_service_details','guard_booking_recipient_contact')
UNION ALL
SELECT 'trigger_guard_execute_denied_to_api_roles', p.proname,
       NOT pg_catalog.has_function_privilege(
         'authenticated',
         'public.'||p.proname||'()',
         'EXECUTE'
       )
FROM pg_catalog.pg_proc p
JOIN pg_catalog.pg_namespace n ON n.oid=p.pronamespace
WHERE n.nspname='public'
  AND p.proname IN ('guard_booking_service_details','guard_booking_recipient_contact')
UNION ALL
SELECT 'rpc_service_role_execute_denied', 'create_customer_booking_with_details',
       NOT pg_catalog.has_function_privilege(
         'service_role',
         'public.create_customer_booking_with_details(text,text,text,text,text,text,text,jsonb,uuid)',
         'EXECUTE'
       );

-- Review every row above. A false result is a failed verification gate.
-- RLS behaviour still requires real JWT-context tests for customer A/B,
-- eligible/unrelated/assigned drivers, admin and anonymous roles.
-- This script does not prove runtime authorization or concurrency behaviour.
