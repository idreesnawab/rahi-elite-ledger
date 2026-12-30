-- Final V11 audit: allow cashbook-only members to read the transaction rows
-- required by the cashbook, while retaining the transactions module permission.
-- Also add indexes for the remaining public foreign keys flagged by Supabase.
begin;

drop policy if exists v11_permission_transactions_select on public.transactions;
create policy v11_permission_transactions_select
  on public.transactions
  as restrictive
  for select
  to authenticated
  using (
    public.v11_has_permission(branch_id, 'transactions', 'view')
    or public.v11_has_permission(branch_id, 'cashbook', 'view')
  );

create index if not exists backup_history_created_by_idx
  on public.backup_history (created_by);
create index if not exists cashbook_transfers_branch_id_idx
  on public.cashbook_transfers (branch_id);
create index if not exists cashbook_transfers_created_by_idx
  on public.cashbook_transfers (created_by);
create index if not exists currency_exchange_rates_created_by_idx
  on public.currency_exchange_rates (created_by);
create index if not exists transactions_cashbook_transfer_id_idx
  on public.transactions (cashbook_transfer_id);
create index if not exists vouchers_created_by_idx
  on public.vouchers (created_by);

commit;
