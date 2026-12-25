-- Preserve supplier ledger and issued voucher audit records.
create or replace function public.v11_prevent_supplier_voucher_delete()
returns trigger
language plpgsql
security definer
set search_path = pg_catalog, public
as $function$
begin
  if tg_table_name = 'supplier_bills' then
    if exists (select 1 from public.supplier_payments p where p.bill_id = old.id) then
      raise exception 'Cannot delete supplier bill: payment history exists'
        using errcode = '23503',
              hint = 'Keep the bill and its payment trail for supplier reconciliation.';
    end if;
  elsif tg_table_name = 'supplier_payments' then
    raise exception 'Cannot delete a posted supplier payment; use a correction entry instead'
      using errcode = '23503',
            hint = 'Posted supplier payments are permanent audit records.';
  elsif tg_table_name = 'vouchers' then
    raise exception 'Cannot delete an issued voucher; retain it for audit and accounting history'
      using errcode = '23503',
            hint = 'Correct the accounting with a new adjustment voucher.';
  end if;
  return old;
end;
$function$;

revoke all on function public.v11_prevent_supplier_voucher_delete() from public, anon, authenticated;

drop trigger if exists v11_preserve_supplier_bill_history on public.supplier_bills;
create trigger v11_preserve_supplier_bill_history
before delete on public.supplier_bills
for each row execute function public.v11_prevent_supplier_voucher_delete();

drop trigger if exists v11_preserve_supplier_payment_history on public.supplier_payments;
create trigger v11_preserve_supplier_payment_history
before delete on public.supplier_payments
for each row execute function public.v11_prevent_supplier_voucher_delete();

drop trigger if exists v11_preserve_voucher_history on public.vouchers;
create trigger v11_preserve_voucher_history
before delete on public.vouchers
for each row execute function public.v11_prevent_supplier_voucher_delete();
