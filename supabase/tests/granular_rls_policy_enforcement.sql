-- Regression tests for granular permissions and usable RLS policies.
DO $test$
DECLARE
  r record;
  v_cmd text;
  v_found boolean;
BEGIN
  FOR r IN
    SELECT * FROM (VALUES
      ('customers','customers'),
      ('bookings','bookings'),
      ('tickets','tickets'),
      ('visas','visas'),
      ('invoices','invoices'),
      ('customer_payments','customer_payments'),
      ('customer_refunds','customer_refunds'),
      ('suppliers','suppliers'),
      ('supplier_bills','supplier_bills'),
      ('supplier_payments','supplier_payments'),
      ('umrah_cases','umrah_cases'),
      ('transactions','transactions')
    ) AS modules(table_name,module_name)
  LOOP
    IF NOT EXISTS (
      SELECT 1 FROM pg_class c
      JOIN pg_namespace n ON n.oid=c.relnamespace
      WHERE n.nspname='public' AND c.relname=r.table_name AND c.relrowsecurity
    ) THEN
      RAISE EXCEPTION 'RLS must remain enabled on public.%',r.table_name;
    END IF;

    FOREACH v_cmd IN ARRAY ARRAY['SELECT','INSERT','UPDATE','DELETE']
    LOOP
      SELECT EXISTS (
        SELECT 1 FROM pg_policies p
        WHERE p.schemaname='public'
          AND p.tablename=r.table_name
          AND p.permissive='PERMISSIVE'
          AND p.cmd=v_cmd
          AND (
            CASE WHEN v_cmd IN ('SELECT','DELETE') THEN coalesce(p.qual,'')
                 ELSE coalesce(p.with_check,'') END
          ) ILIKE '%v11_has_permission%'
      ) INTO v_found;

      IF NOT v_found THEN
        RAISE EXCEPTION 'Missing permission-aware PERMISSIVE % policy on public.%',v_cmd,r.table_name;
      END IF;
    END LOOP;
  END LOOP;

  IF EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname='public'
      AND tablename IN (
        'customers','bookings','tickets','visas','customer_payments',
        'customer_refunds','invoices','supplier_bills','supplier_payments',
        'suppliers','umrah_cases','transactions'
      )
      AND policyname IN (
        'v11_branch_insert','v11_branch_read','v11_branch_update',
        'v11_manager_delete','v11_manager_owner_all',
        'customer_refunds_manager_select',
        'transactions_manager_owner_insert','transactions_manager_owner_update',
        'transactions_manager_owner_delete',
        'v11_umrah_insert','v11_umrah_read','v11_umrah_update'
      )
  ) THEN
    RAISE EXCEPTION 'A legacy broad permissive policy remains on a protected table';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname='public' AND tablename='transactions'
      AND policyname='transactions_cashbook_select'
      AND cmd='SELECT'
      AND qual ILIKE '%v11_has_permission%'
      AND qual NOT ILIKE '%v11_can_manage_branch%'
  ) THEN
    RAISE EXCEPTION 'Cashbook transaction SELECT policy is not permission-gated';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname='public' AND tablename='invoices'
      AND policyname='v11_permission_invoices_update'
      AND cmd='UPDATE'
      AND with_check IS NOT NULL
  ) THEN
    RAISE EXCEPTION 'Invoice UPDATE restrictive policy must include WITH CHECK';
  END IF;
END;
$test$;
