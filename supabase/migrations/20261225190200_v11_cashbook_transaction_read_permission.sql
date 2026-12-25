create policy transactions_cashbook_select on public.transactions
for select to authenticated
using (public.v11_has_permission(branch_id,'cashbook','view'));