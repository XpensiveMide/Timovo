-- READ-ONLY VERIFICATION. Safe to run in a controlled test database.
-- Expected privileges for authenticated after the proposal:
-- driver_locations: SELECT INSERT UPDATE DELETE
-- driver_verification_documents: SELECT INSERT UPDATE
-- notifications: SELECT UPDATE
-- trip_messages: SELECT INSERT
-- trip_reviews: SELECT
-- trip_safety_reports: SELECT
--
-- This verifies SQL privileges only. It does NOT test RLS, user ownership,
-- app flows, Storage, RPC authorization, or end-to-end behaviour.

with expected(table_name, privilege_name, should_have) as (
  values
    ('driver_locations','SELECT',true),
    ('driver_locations','INSERT',true),
    ('driver_locations','UPDATE',true),
    ('driver_locations','DELETE',true),
    ('driver_locations','TRUNCATE',false),
    ('driver_locations','REFERENCES',false),
    ('driver_locations','TRIGGER',false),
    ('driver_locations','MAINTAIN',false),

    ('driver_verification_documents','SELECT',true),
    ('driver_verification_documents','INSERT',true),
    ('driver_verification_documents','UPDATE',true),
    ('driver_verification_documents','DELETE',false),
    ('driver_verification_documents','TRUNCATE',false),
    ('driver_verification_documents','REFERENCES',false),
    ('driver_verification_documents','TRIGGER',false),
    ('driver_verification_documents','MAINTAIN',false),

    ('notifications','SELECT',true),
    ('notifications','UPDATE',true),
    ('notifications','INSERT',false),
    ('notifications','DELETE',false),
    ('notifications','TRUNCATE',false),
    ('notifications','REFERENCES',false),
    ('notifications','TRIGGER',false),
    ('notifications','MAINTAIN',false),

    ('trip_messages','SELECT',true),
    ('trip_messages','INSERT',true),
    ('trip_messages','UPDATE',false),
    ('trip_messages','DELETE',false),
    ('trip_messages','TRUNCATE',false),
    ('trip_messages','REFERENCES',false),
    ('trip_messages','TRIGGER',false),
    ('trip_messages','MAINTAIN',false),

    ('trip_reviews','SELECT',true),
    ('trip_reviews','INSERT',false),
    ('trip_reviews','UPDATE',false),
    ('trip_reviews','DELETE',false),
    ('trip_reviews','TRUNCATE',false),
    ('trip_reviews','REFERENCES',false),
    ('trip_reviews','TRIGGER',false),
    ('trip_reviews','MAINTAIN',false),

    ('trip_safety_reports','SELECT',true),
    ('trip_safety_reports','INSERT',false),
    ('trip_safety_reports','UPDATE',false),
    ('trip_safety_reports','DELETE',false),
    ('trip_safety_reports','TRUNCATE',false),
    ('trip_safety_reports','REFERENCES',false),
    ('trip_safety_reports','TRIGGER',false),
    ('trip_safety_reports','MAINTAIN',false)
)
select e.table_name, e.privilege_name, e.should_have,
       has_table_privilege('authenticated',
         format('public.%I',e.table_name), e.privilege_name) as actual,
       (has_table_privilege('authenticated',
         format('public.%I',e.table_name), e.privilege_name)=e.should_have) as passed
from expected e
order by e.table_name,e.privilege_name;
