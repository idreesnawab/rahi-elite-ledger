-- Regression tests: explicit module permissions must not be bypassed
-- by older permissive branch/manager policies.
DO $test$
DECLARE
  v_table text;
  v_policy text;
BEGIN
  FOREACH v_table IN ARRAY ARRAY[
    'customers','bookings','tickets','visas','customer_payments',
    'customer_refunds','invoices','supplier_bills','supplier_payments',
    'suppliers','umrah_cases'
  ] LOOP
    IF NOT EXISTS (
      SELECT 1 FROM pg_class c
      JOIN pg_namespace n ON n.oid=c.relnamespace
      WHERE n.nspname='public' AND c.relname=v_table AND c.relrowsecurity
    ) THEN
      RAISE EXCEPTION 'RLS must remain enabled on public.%', v_table;
    END IF;
  END LOOP;

  FOREACH v_policy IN ARRAY ARRAY[
    'v11_branch_insert','v11_branch_read','v11_branch_update',
    'v11_manager_delete','v11_manager_owner_all',
    'customer_refunds_manager_select',
    'transactions_manager_owner_insert','transactions_manager_owner_update',
    'transactions_manager_owner_delete'
  ] LOOP
    IF EXISTS (
      SELECT 1 FROM pg_policies
      WHERE schemaname='public' AND policyname=v_policy
        AND tablename IN (
          'customers','bookings','tickets','visas','customer_payments',
          'customer_refunds','invoices','supplier_bills','supplier_payments',
          'suppliers','umrah_cases','transactions'
        )
    ) THEN
      RAISE EXCEPTION 'Legacy permissive policy % still exists on a protected table', v_policy;
    END IF;
  END LOOP;

  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname='public' AND tablename='transactions'
      AND policyname='transactions_cashbook_select'
      AND cmd='SELECT'
      AND qual LIKE '%v11_has_permission%'
      AND qual NOT LIKE '%v11_can_manage_branch%'
  ) THEN
    RAISE EXCEPTION 'Cashbook transaction SELECT policy is not permission-gated';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname='public' AND tablename='customers'
      AND policyname='v11_permission_customers_select'
      AND cmd='SELECT'
  ) THEN
    RAISE EXCEPTION 'Granular customer SELECT policy is missing';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname='public' AND tablename='invoices'
      AND policyname='v11_permission_invoices_update'
      AND cmd='UPDATE'
      AND with_check IS NOT NULL
  ) THEN
    RAISE EXCEPTION 'Invoice UPDATE policy must include WITH CHECK';
  END IF;
END;
$test$;
