begin;
do $$
begin
  assert to_regclass('public.cashbook_transfers') is not null, 'cashbook_transfers table exists';
  assert exists (
    select 1 from information_schema.columns
    where table_schema='public' and table_name='transactions'
      and column_name='account_type' and is_nullable='NO'
  ), 'transactions.account_type is required';
  assert (select relrowsecurity from pg_class where oid='public.cashbook_transfers'::regclass), 'cashbook_transfers RLS is enabled';
  assert not has_table_privilege('anon','public.cashbook_transfers','select,insert,update,delete'), 'anon has no cashbook transfer privileges';
  assert has_table_privilege('authenticated','public.cashbook_transfers','select,insert,update'), 'authenticated has only required cashbook transfer privileges';
  assert not has_function_privilege('anon','public.create_cashbook_entry(uuid,text,numeric,text,date,text,text,text,text,text,text)','execute'), 'anon cannot create cashbook entries';
  assert not has_function_privilege('anon','public.create_cashbook_transfer(uuid,date,numeric,text,text,text,text,text,text,text)','execute'), 'anon cannot create cashbook transfers';
  assert has_function_privilege('authenticated','public.create_cashbook_entry(uuid,text,numeric,text,date,text,text,text,text,text,text)','execute'), 'authenticated can create cashbook entries';
  assert has_function_privilege('authenticated','public.create_cashbook_transfer(uuid,date,numeric,text,text,text,text,text,text,text)','execute'), 'authenticated can create cashbook transfers';
  assert exists(select 1 from pg_policies where schemaname='public' and tablename='transactions' and policyname='transactions_cashbook_select'), 'cashbook can read transactions';
  assert exists(select 1 from pg_trigger where tgname='customer_payments_cashbook_account_sync' and not tgisinternal), 'customer payment method sync trigger exists';
  assert exists(select 1 from pg_trigger where tgname='supplier_payments_cashbook_account_sync' and not tgisinternal), 'supplier payment method sync trigger exists';
  assert exists(select 1 from pg_trigger where tgname='customer_refunds_cashbook_account_sync' and not tgisinternal), 'customer refund method sync trigger exists';
  assert exists(select 1 from pg_trigger where tgname='vouchers_cashbook_account_sync' and not tgisinternal), 'voucher payment method sync trigger exists';
end;
$$;
rollback;
