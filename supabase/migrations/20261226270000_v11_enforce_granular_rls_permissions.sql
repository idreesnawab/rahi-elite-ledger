-- Enforce explicit per-module branch permissions without removing the
-- permissive RLS grant needed for authenticated owner/manager/staff access.
-- The companion v11_permission_* policies are RESTRICTIVE: they constrain
-- access but do not themselves grant access. Each table therefore also needs
-- a matching PERMISSIVE policy that delegates to the same permission helper.
BEGIN;

-- Remove legacy broad allow policies that could bypass explicit false overrides.
DROP POLICY IF EXISTS v11_branch_insert ON public.customers;
DROP POLICY IF EXISTS v11_branch_read ON public.customers;
DROP POLICY IF EXISTS v11_branch_update ON public.customers;
DROP POLICY IF EXISTS v11_manager_delete ON public.customers;

DROP POLICY IF EXISTS v11_branch_insert ON public.bookings;
DROP POLICY IF EXISTS v11_branch_read ON public.bookings;
DROP POLICY IF EXISTS v11_branch_update ON public.bookings;
DROP POLICY IF EXISTS v11_manager_delete ON public.bookings;

DROP POLICY IF EXISTS v11_branch_insert ON public.tickets;
DROP POLICY IF EXISTS v11_branch_read ON public.tickets;
DROP POLICY IF EXISTS v11_branch_update ON public.tickets;
DROP POLICY IF EXISTS v11_manager_delete ON public.tickets;

DROP POLICY IF EXISTS v11_branch_insert ON public.visas;
DROP POLICY IF EXISTS v11_branch_read ON public.visas;
DROP POLICY IF EXISTS v11_branch_update ON public.visas;
DROP POLICY IF EXISTS v11_manager_delete ON public.visas;

DROP POLICY IF EXISTS v11_manager_owner_all ON public.customer_payments;
DROP POLICY IF EXISTS customer_refunds_manager_select ON public.customer_refunds;
DROP POLICY IF EXISTS v11_manager_owner_all ON public.invoices;
DROP POLICY IF EXISTS v11_manager_owner_all ON public.supplier_bills;
DROP POLICY IF EXISTS v11_manager_owner_all ON public.supplier_payments;
DROP POLICY IF EXISTS v11_manager_owner_all ON public.suppliers;
DROP POLICY IF EXISTS v11_manager_delete ON public.umrah_cases;
DROP POLICY IF EXISTS v11_umrah_insert ON public.umrah_cases;
DROP POLICY IF EXISTS v11_umrah_read ON public.umrah_cases;
DROP POLICY IF EXISTS v11_umrah_update ON public.umrah_cases;

DROP POLICY IF EXISTS transactions_manager_owner_insert ON public.transactions;
DROP POLICY IF EXISTS transactions_manager_owner_update ON public.transactions;
DROP POLICY IF EXISTS transactions_manager_owner_delete ON public.transactions;

-- Create permission-aware PERMISSIVE policies. The existing
-- v11_permission_* RESTRICTIVE policies remain in place as an additional gate.
DO $policies$
DECLARE
  r record;
  v_policy text;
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
      ('umrah_cases','umrah_cases')
    ) AS modules(table_name,module_name)
  LOOP
    v_policy := 'v11_granular_allow_select';
    EXECUTE format('DROP POLICY IF EXISTS %I ON public.%I',v_policy,r.table_name);
    EXECUTE format(
      'CREATE POLICY %I ON public.%I AS PERMISSIVE FOR SELECT TO authenticated USING (public.v11_has_permission(branch_id,%L,%L))',
      v_policy,r.table_name,r.module_name,'view'
    );

    v_policy := 'v11_granular_allow_insert';
    EXECUTE format('DROP POLICY IF EXISTS %I ON public.%I',v_policy,r.table_name);
    EXECUTE format(
      'CREATE POLICY %I ON public.%I AS PERMISSIVE FOR INSERT TO authenticated WITH CHECK (public.v11_has_permission(branch_id,%L,%L))',
      v_policy,r.table_name,r.module_name,'add'
    );

    v_policy := 'v11_granular_allow_update';
    EXECUTE format('DROP POLICY IF EXISTS %I ON public.%I',v_policy,r.table_name);
    EXECUTE format(
      'CREATE POLICY %I ON public.%I AS PERMISSIVE FOR UPDATE TO authenticated USING (public.v11_has_permission(branch_id,%L,%L)) WITH CHECK (public.v11_has_permission(branch_id,%L,%L))',
      v_policy,r.table_name,r.module_name,'edit',r.module_name,'edit'
    );

    v_policy := 'v11_granular_allow_delete';
    EXECUTE format('DROP POLICY IF EXISTS %I ON public.%I',v_policy,r.table_name);
    EXECUTE format(
      'CREATE POLICY %I ON public.%I AS PERMISSIVE FOR DELETE TO authenticated USING (public.v11_has_permission(branch_id,%L,%L))',
      v_policy,r.table_name,r.module_name,'delete'
    );
  END LOOP;
END;
$policies$;

-- Transactions are shared by the transactions and cashbook modules.
DROP POLICY IF EXISTS transactions_cashbook_select ON public.transactions;
CREATE POLICY transactions_cashbook_select
ON public.transactions
AS PERMISSIVE
FOR SELECT
TO authenticated
USING (
  public.v11_has_permission(branch_id,'transactions','view')
  OR public.v11_has_permission(branch_id,'cashbook','view')
);

DROP POLICY IF EXISTS v11_granular_allow_insert ON public.transactions;
CREATE POLICY v11_granular_allow_insert
ON public.transactions
AS PERMISSIVE
FOR INSERT
TO authenticated
WITH CHECK (public.v11_has_permission(branch_id,'transactions','add'));

DROP POLICY IF EXISTS v11_granular_allow_update ON public.transactions;
CREATE POLICY v11_granular_allow_update
ON public.transactions
AS PERMISSIVE
FOR UPDATE
TO authenticated
USING (public.v11_has_permission(branch_id,'transactions','edit'))
WITH CHECK (public.v11_has_permission(branch_id,'transactions','edit'));

DROP POLICY IF EXISTS v11_granular_allow_delete ON public.transactions;
CREATE POLICY v11_granular_allow_delete
ON public.transactions
AS PERMISSIVE
FOR DELETE
TO authenticated
USING (public.v11_has_permission(branch_id,'transactions','delete'));

COMMIT;
