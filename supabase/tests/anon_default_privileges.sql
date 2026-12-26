-- Verify anon has no current or future access to public application objects.
-- Future application migrations execute as postgres; platform-owned role defaults
-- are managed by Supabase and are outside this project's role privileges.
DO $test$
DECLARE
  v_count integer;
BEGIN
  SELECT count(*) INTO v_count
  FROM information_schema.role_table_grants
  WHERE table_schema='public' AND grantee='anon';
  IF v_count <> 0 THEN
    RAISE EXCEPTION 'anon still has % public table grants',v_count;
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
    WHERE d.defaclrole=(SELECT oid FROM pg_roles WHERE rolname='postgres')
      AND (d.defaclnamespace=0 OR d.defaclnamespace='public'::regnamespace)
      AND d.defaclobjtype IN ('r','S','f')
      AND (a.grantee=(SELECT oid FROM pg_roles WHERE rolname='anon')
        OR (d.defaclobjtype='f' AND a.grantee=0))
  ) THEN
    RAISE EXCEPTION 'Unsafe postgres default ACL rows remain';
  END IF;
END;
$test$;
