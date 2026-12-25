-- Verify cashbook-only permission is not blocked by the transactions module guard.
do $$
declare
  v_qual text;
begin
  select qual into v_qual
  from pg_policies
  where schemaname='public'
    and tablename='transactions'
    and policyname='v11_permission_transactions_select';
  if v_qual is null
     or position('transactions' in v_qual)=0
     or position('cashbook' in v_qual)=0
     or position(' OR ' in upper(v_qual))=0 then
    raise exception 'Transactions SELECT guard must allow transactions:view OR cashbook:view';
  end if;

  if to_regclass('public.backup_history_created_by_idx') is null
     or to_regclass('public.cashbook_transfers_branch_id_idx') is null
     or to_regclass('public.cashbook_transfers_created_by_idx') is null
     or to_regclass('public.currency_exchange_rates_created_by_idx') is null
     or to_regclass('public.transactions_cashbook_transfer_id_idx') is null
     or to_regclass('public.vouchers_created_by_idx') is null then
    raise exception 'One or more final audit foreign-key indexes are missing';
  end if;
end $$;

select 'PASS: cashbook SELECT permission and final foreign-key indexes' as result;
