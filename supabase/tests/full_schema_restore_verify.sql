-- Fail-fast verification for the catalog-derived V11 application schema restore.
DO $$
DECLARE
  n_tables int; n_functions int; n_views int; n_triggers int;
  n_policies int; n_rls int; n_indexes int; n_fks int; n_constraints int;
BEGIN
  SELECT count(*) INTO n_tables FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname='public' AND c.relkind='r';
  SELECT count(*) INTO n_functions
  FROM pg_proc p
  JOIN pg_namespace n ON n.oid=p.pronamespace
  WHERE n.nspname='public'
    AND p.prokind = 'f'
    AND NOT EXISTS (
      SELECT 1 FROM pg_depend d
      WHERE d.classid = 'pg_proc'::regclass
        AND d.objid = p.oid
        AND d.refclassid = 'pg_extension'::regclass
        AND d.deptype = 'e'
    );
  SELECT count(*) INTO n_views FROM pg_views WHERE schemaname='public';
  SELECT count(*) INTO n_triggers FROM pg_trigger t JOIN pg_class c ON c.oid=t.tgrelid JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname='public' AND NOT t.tgisinternal;
  SELECT count(*) INTO n_policies FROM pg_policies WHERE schemaname='public';
  SELECT count(*) INTO n_rls FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname='public' AND c.relkind='r' AND c.relrowsecurity;
  SELECT count(*) INTO n_indexes FROM pg_indexes WHERE schemaname='public';
  SELECT count(*) INTO n_fks FROM pg_constraint c JOIN pg_class t ON t.oid=c.conrelid JOIN pg_namespace n ON n.oid=t.relnamespace WHERE n.nspname='public' AND c.contype='f';
  SELECT count(*) INTO n_constraints FROM pg_constraint c JOIN pg_class t ON t.oid=c.conrelid JOIN pg_namespace n ON n.oid=t.relnamespace WHERE n.nspname='public';
  IF n_tables <> 25 OR n_functions <> 33 OR n_views <> 2 OR n_triggers <> 41
     OR n_policies <> 138 OR n_rls <> 25 OR n_indexes <> 115
     OR n_fks <> 73 OR n_constraints <> 166 THEN
    RAISE EXCEPTION 'Full V11 schema restore mismatch: tables %, functions %, views %, triggers %, policies %, RLS %, indexes %, FKs %, constraints %',
      n_tables,n_functions,n_views,n_triggers,n_policies,n_rls,n_indexes,n_fks,n_constraints;
  END IF;
  RAISE NOTICE 'PASS: full V11 public application schema restored: 25 tables, 33 functions, 2 views, 41 triggers, 138 RLS policies, 115 indexes, 73 FKs, 166 constraints.';
END $$;
