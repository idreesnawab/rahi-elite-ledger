-- Final security gate for every public table and exposed SECURITY DEFINER routine.
DO $$
DECLARE
  v_count integer;
BEGIN
  SELECT count(*) INTO v_count
  FROM pg_tables
  WHERE schemaname='public' AND NOT rowsecurity;
  IF v_count > 0 THEN
    RAISE EXCEPTION 'Security audit failed: % public tables have RLS disabled', v_count;
  END IF;

  SELECT count(*) INTO v_count
  FROM pg_tables t
  WHERE schemaname='public'
    AND (has_table_privilege('anon', format('%I.%I', t.schemaname, t.tablename), 'SELECT')
      OR has_table_privilege('anon', format('%I.%I', t.schemaname, t.tablename), 'INSERT')
      OR has_table_privilege('anon', format('%I.%I', t.schemaname, t.tablename), 'UPDATE')
      OR has_table_privilege('anon', format('%I.%I', t.schemaname, t.tablename), 'DELETE'));
  IF v_count > 0 THEN
    RAISE EXCEPTION 'Security audit failed: anon has direct privileges on % public tables', v_count;
  END IF;

  SELECT count(*) INTO v_count
  FROM pg_policies
  WHERE schemaname='public' AND 'anon'=ANY(roles);
  IF v_count > 0 THEN
    RAISE EXCEPTION 'Security audit failed: % public RLS policies grant anon access', v_count;
  END IF;

  SELECT count(*) INTO v_count
  FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
  WHERE n.nspname='public' AND p.prosecdef
    AND has_function_privilege('anon', p.oid, 'EXECUTE');
  IF v_count > 0 THEN
    RAISE EXCEPTION 'Security audit failed: anon can execute % SECURITY DEFINER functions', v_count;
  END IF;

  SELECT count(*) INTO v_count
  FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
  WHERE n.nspname='public' AND p.prosecdef
    AND NOT EXISTS (
      SELECT 1 FROM unnest(coalesce(p.proconfig, ARRAY[]::text[])) cfg
      WHERE cfg LIKE 'search_path=%'
    );
  IF v_count > 0 THEN
    RAISE EXCEPTION 'Security audit failed: % SECURITY DEFINER functions lack a fixed search_path', v_count;
  END IF;
END $$;

SELECT 'PASS: public-table RLS, anon grants/policies, anon SECURITY DEFINER execution, and fixed search_path checks' AS security_audit_result;
