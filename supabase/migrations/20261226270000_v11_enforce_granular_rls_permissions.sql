-- Enforce explicit per-module branch permissions.
-- PostgreSQL combines permissive policies with OR, so legacy broad policies
-- must not coexist with v11_permission_* policies on the same protected rows.
BEGIN;

-- Customer and operational modules: remove older branch-wide allow policies.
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

-- Accounting and supplier modules: the permission helper already grants the
-- default owner/manager access while honoring an explicit per-action override.
DROP POLICY IF EXISTS v11_manager_owner_all ON public.customer_payments;
DROP POLICY IF EXISTS customer_refunds_manager_select ON public.customer_refunds;
DROP POLICY IF EXISTS v11_manager_owner_all ON public.invoices;
DROP POLICY IF EXISTS v11_manager_owner_all ON public.supplier_bills;
DROP POLICY IF EXISTS v11_manager_owner_all ON public.supplier_payments;
DROP POLICY IF EXISTS v11_manager_owner_all ON public.suppliers;
DROP POLICY IF EXISTS v11_manager_delete ON public.umrah_cases;

-- Transactions: remove manager-only shortcuts that bypass explicit overrides.
DROP POLICY IF EXISTS transactions_manager_owner_insert ON public.transactions;
DROP POLICY IF EXISTS transactions_manager_owner_update ON public.transactions;
DROP POLICY IF EXISTS transactions_manager_owner_delete ON public.transactions;

-- Cashbook readers may read transaction rows only when their cashbook view
-- permission is true. Do not OR in a broad manager check: v11_has_permission
-- already handles default manager access and explicit false overrides.
DROP POLICY IF EXISTS transactions_cashbook_select ON public.transactions;
CREATE POLICY transactions_cashbook_select
ON public.transactions
AS PERMISSIVE
FOR SELECT
TO authenticated
USING (public.v11_has_permission(branch_id, 'cashbook', 'view'));

COMMIT;
