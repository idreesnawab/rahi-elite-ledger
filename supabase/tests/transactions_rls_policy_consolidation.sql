DO $$
DECLARE
  v_select integer;
  v_insert integer;
  v_update integer;
  v_delete integer;
BEGIN
  SELECT count(*) INTO v_select FROM pg_policy
  WHERE polrelid='public.transactions'::regclass AND polpermissive
    AND polcmd IN ('r','*') AND 'authenticated'::regrole::oid = ANY(polroles);
  SELECT count(*) INTO v_insert FROM pg_policy
  WHERE polrelid='public.transactions'::regclass AND polpermissive
    AND polcmd IN ('a','*') AND 'authenticated'::regrole::oid = ANY(polroles);
  SELECT count(*) INTO v_update FROM pg_policy
  WHERE polrelid='public.transactions'::regclass AND polpermissive
    AND polcmd IN ('w','*') AND 'authenticated'::regrole::oid = ANY(polroles);
  SELECT count(*) INTO v_delete FROM pg_policy
  WHERE polrelid='public.transactions'::regclass AND polpermissive
    AND polcmd IN ('d','*') AND 'authenticated'::regrole::oid = ANY(polroles);

  IF v_select <> 1 OR v_insert <> 1 OR v_update <> 1 OR v_delete <> 1 THEN
    RAISE EXCEPTION 'Expected exactly one permissive authenticated transactions policy per action; got SELECT %, INSERT %, UPDATE %, DELETE %',
      v_select, v_insert, v_update, v_delete;
  END IF;
END $$;
