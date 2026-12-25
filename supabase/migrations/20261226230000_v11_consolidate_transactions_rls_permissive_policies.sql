-- Split the broad ALL policy into action-specific policies to avoid duplicate
-- permissive SELECT evaluation while retaining manager/owner access.
DROP POLICY IF EXISTS v11_manager_owner_all ON public.transactions;

DROP POLICY IF EXISTS transactions_cashbook_select ON public.transactions;
CREATE POLICY transactions_cashbook_select
ON public.transactions
AS PERMISSIVE
FOR SELECT
TO authenticated
USING (
  public.v11_has_permission(branch_id, 'cashbook', 'view')
  OR public.v11_can_manage_branch(branch_id)
);

CREATE POLICY transactions_manager_owner_insert
ON public.transactions
AS PERMISSIVE
FOR INSERT
TO authenticated
WITH CHECK (public.v11_can_manage_branch(branch_id));

CREATE POLICY transactions_manager_owner_update
ON public.transactions
AS PERMISSIVE
FOR UPDATE
TO authenticated
USING (public.v11_can_manage_branch(branch_id))
WITH CHECK (public.v11_can_manage_branch(branch_id));

CREATE POLICY transactions_manager_owner_delete
ON public.transactions
AS PERMISSIVE
FOR DELETE
TO authenticated
USING (public.v11_can_manage_branch(branch_id));
