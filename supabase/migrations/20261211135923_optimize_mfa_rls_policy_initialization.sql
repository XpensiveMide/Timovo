
DO $migration$
DECLARE
  p record;
  v_using text;
  v_check text;
  v_sql text;
BEGIN
  FOR p IN
    SELECT schemaname, tablename, policyname, qual, with_check
    FROM pg_policies
    WHERE schemaname IN ('public','storage')
      AND (
        coalesce(qual,'') LIKE '%(auth.jwt()%'
        OR coalesce(with_check,'') LIKE '%(auth.jwt()%'
      )
  LOOP
    v_using := CASE
      WHEN p.qual IS NULL THEN NULL
      ELSE replace(p.qual, '(auth.jwt()', '(SELECT auth.jwt()')
    END;
    v_check := CASE
      WHEN p.with_check IS NULL THEN NULL
      ELSE replace(p.with_check, '(auth.jwt()', '(SELECT auth.jwt()')
    END;

    v_sql := format(
      'ALTER POLICY %I ON %I.%I%s%s',
      p.policyname,
      p.schemaname,
      p.tablename,
      CASE WHEN v_using IS NULL THEN '' ELSE format(' USING (%s)', v_using) END,
      CASE WHEN v_check IS NULL THEN '' ELSE format(' WITH CHECK (%s)', v_check) END
    );
    EXECUTE v_sql;
  END LOOP;
END
$migration$;
