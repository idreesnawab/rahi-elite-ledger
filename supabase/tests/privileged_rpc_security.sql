-- Verify privileged SECURITY DEFINER RPCs enforce an authenticated session.
DO $test$
DECLARE
  v_name text;
  v_oid oid;
  v_source text;
BEGIN
  FOREACH v_name IN ARRAY ARRAY[
    'create_supplier_bill(uuid,text,date,numeric,text,text)',
    'pay_supplier_bill(uuid,numeric,date,text,text,text,uuid)',
    'v11_approve_branch_transfer(uuid)',
    'v11_complete_branch_transfer(uuid)'
  ] LOOP
    v_oid := to_regprocedure('public.' || v_name);
    IF v_oid IS NULL THEN RAISE EXCEPTION 'Required security RPC missing: %', v_name; END IF;
    SELECT prosrc INTO v_source FROM pg_proc WHERE oid=v_oid;
    IF position('auth.uid() is null' in lower(v_source)) = 0 THEN
      RAISE EXCEPTION 'RPC % lacks an explicit authenticated-session guard', v_name;
    END IF;
  END LOOP;

  -- Every exposed SECURITY DEFINER function must pin search_path.
  IF EXISTS (
    SELECT 1 FROM pg_proc p
    JOIN pg_namespace n ON n.oid=p.pronamespace
    WHERE n.nspname='public' AND p.prosecdef
      AND NOT EXISTS (
        SELECT 1 FROM unnest(coalesce(p.proconfig, ARRAY[]::text[])) cfg
        WHERE cfg LIKE 'search_path=%'
      )
  ) THEN
    RAISE EXCEPTION 'A public SECURITY DEFINER function has no fixed search_path';
  END IF;


  -- Every authenticated-callable SECURITY DEFINER function must bind its
  -- behavior to the current user or delegate to an identity-checking helper.
  IF EXISTS (
    SELECT 1 FROM pg_proc p
    JOIN pg_namespace n ON n.oid=p.pronamespace
    WHERE n.nspname='public' AND p.prosecdef
      AND has_function_privilege('authenticated',p.oid,'EXECUTE')
      AND p.prosrc NOT ILIKE '%auth.uid()%'
      AND p.prosrc NOT ILIKE '%v11_has_permission%'
      AND p.prosrc NOT ILIKE '%is_owner()%'
      AND p.prosrc NOT ILIKE '%v11_is_manager_for_branch%'
      AND p.prosrc NOT ILIKE '%v11_can_manage_branch%'
  ) THEN
    SELECT string_agg(p.oid::regprocedure::text, ', ' ORDER BY p.oid::regprocedure::text)
      INTO v_name
    FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
    WHERE n.nspname='public' AND p.prosecdef
      AND has_function_privilege('authenticated',p.oid,'EXECUTE')
      AND p.prosrc NOT ILIKE '%auth.uid()%'
      AND p.prosrc NOT ILIKE '%v11_has_permission%'
      AND p.prosrc NOT ILIKE '%is_owner()%'
      AND p.prosrc NOT ILIKE '%v11_is_manager_for_branch%'
      AND p.prosrc NOT ILIKE '%v11_can_manage_branch%';
    RAISE EXCEPTION 'Authenticated SECURITY DEFINER functions missing visible caller identity/permission guard: %', v_name;
  END IF;

  -- No exposed SECURITY DEFINER function may be executable by anon or PUBLIC.
  IF EXISTS (
    SELECT 1 FROM pg_proc p
    JOIN pg_namespace n ON n.oid=p.pronamespace
    WHERE n.nspname='public' AND p.prosecdef
      AND (has_function_privilege('anon',p.oid,'EXECUTE')
        OR EXISTS (
          SELECT 1 FROM aclexplode(coalesce(p.proacl, acldefault('f',p.proowner))) a
          WHERE a.grantee=0 AND a.privilege_type='EXECUTE'
        ))
  ) THEN
    RAISE EXCEPTION 'A public SECURITY DEFINER function is executable by anon or PUBLIC';
  END IF;
END;
$test$;
