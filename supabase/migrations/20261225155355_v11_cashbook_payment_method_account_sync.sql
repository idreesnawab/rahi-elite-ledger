create or replace function public.sync_cashbook_payment_account()
returns trigger language plpgsql security definer set search_path=pg_catalog,public as $$
declare v_method text:=lower(coalesce(new.payment_method,'cash')); v_type text; v_name text;
begin
 if new.transaction_id is null then return new; end if;
 if v_method in ('bank transfer','cheque','card','jazzcash','easypaisa') then
  v_type:='bank';
  v_name:=case v_method when 'bank transfer' then 'Bank Transfer' when 'cheque' then 'Cheque Clearing' when 'card' then 'Card Settlement' when 'jazzcash' then 'JazzCash Wallet' when 'easypaisa' then 'EasyPaisa Wallet' else 'Bank' end;
 else v_type:='cash';v_name:='Cash in Hand'; end if;
 update public.transactions set account_type=v_type,account_name=v_name,payment_method=new.payment_method,reference=coalesce(nullif(new.reference,''),reference)
 where id=new.transaction_id and branch_id=new.branch_id;
 return new;
end; $$;
revoke all on function public.sync_cashbook_payment_account() from public,anon,authenticated;
drop trigger if exists customer_payments_cashbook_account_sync on public.customer_payments;
create trigger customer_payments_cashbook_account_sync after insert or update of transaction_id,payment_method,reference on public.customer_payments for each row execute function public.sync_cashbook_payment_account();
drop trigger if exists supplier_payments_cashbook_account_sync on public.supplier_payments;
create trigger supplier_payments_cashbook_account_sync after insert or update of transaction_id,payment_method,reference on public.supplier_payments for each row execute function public.sync_cashbook_payment_account();
drop trigger if exists customer_refunds_cashbook_account_sync on public.customer_refunds;
create trigger customer_refunds_cashbook_account_sync after insert or update of transaction_id,payment_method,reference on public.customer_refunds for each row execute function public.sync_cashbook_payment_account();
drop trigger if exists vouchers_cashbook_account_sync on public.vouchers;
create trigger vouchers_cashbook_account_sync after insert or update of transaction_id,payment_method,reference on public.vouchers for each row execute function public.sync_cashbook_payment_account();