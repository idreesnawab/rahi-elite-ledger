-- Verify anon has no current or future access to public API objects.
DO $test$
DECLARE
  v_count integer;
BEGIN
  SELECT count(*) INTO v_count
  FROM information_schema.role_table_grants
  WHERE table_schema='public' AND grantee='anon';
  IF v_count <> 0 THEN
    RAISE EXCEPTION 'anon still has % public table grants', v_count;
  END IF;

  IF EXISTS (
    SELECT 1 FROM pg_class c
    JOIN pg_namespace n ON n.oid=c.relnamespace
    WHERE n.nspname='public' AND c.relkind='S'
      AND (has_sequence_privilege('anon',c.oid,'USAGE')
        OR has_sequence_privilege('anon',c.oid,'SELECT')
        OR has_sequence_privilege('anon',c.oid,'UPDATE'))
  ) THEN
    RAISE EXCEPTION 'anon still has privileges on a public sequence';
  END IF;

  IF EXISTS (
    SELECT 1 FROM pg_proc p
    JOIN pg_namespace n ON n.oid=p.pronamespace
    WHERE n.nspname='public' AND has_function_privilege('anon',p.oid,'EXECUTE')
  ) THEN
    RAISE EXCEPTION 'anon can still execute a public function';
  END IF;

  IF EXISTS (
    SELECT 1
    FROM pg_default_acl d
    CROSS JOIN LATERAL aclexplode(d.defaclacl) a
    WHERE d.defaclnamespace='public'::regnamespace
      AND d.defaclobjtype IN ('r','S','f')
      AND (a.grantee=(SELECT oid FROM pg_roles WHERE rolname='anon')
        OR (d.defaclobjtype='f' AND a.grantee=0))
  ) THEN
    RAISE EXCEPTION 'Unsafe default ACL rows remain: %', (SELECT jsonb_agg(jsonb_build_object('owner',r.rolname,'schema',coalesce(n.nspname,'<global>'),'object_type',d.defaclobjtype,'grantee',coalesce(g.rolname,'PUBLIC'),'privilege',a.privilege_type)) FROM pg_default_acl d JOIN pg_roles r ON r.oid=d.defaclrole LEFT JOIN pg_namespace n ON n.oid=d.defaclnamespace CROSS JOIN LATERAL aclexplode(d.defaclacl) a LEFT JOIN pg_roles g ON g.oid=a.grantee WHERE d.defaclnamespace IN (0,'public'::regnamespace) AND d.defaclobjtype IN ('r','S','f') AND (a.grantee=(SELECT oid FROM pg_roles WHERE rolname='anon') OR (d.defaclobjtype='f' AND a.grantee=0)));
  END IF;
END;
$test$;
