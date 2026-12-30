-- Keep financial source records immutable after they are posted.
-- Invoices with payments or operational references, payments, and refunds must
-- remain available for audit, reconciliation, and backup restoration.
create or replace function public.v11_prevent_accounting_history_delete()
returns trigger
language plpgsql
security definer
set search_path = pg_catalog, public
as $function$
begin
  if tg_table_name = 'invoices' then
    if exists (select 1 from public.customer_payments p where p.invoice_id = old.id) then
      raise exception 'Cannot delete invoice: customer payment history exists'
        using errcode = '23503',
              hint = 'Keep the invoice to preserve payment and accounting history.';
    end if;

    if to_regclass('public.tickets') is not null
       and exists (select 1 from public.tickets t where t.invoice_id = old.id) then
      raise exception 'Cannot delete invoice: linked ticket record exists'
        using errcode = '23503';
    end if;

    if to_regclass('public.visas') is not null
       and exists (select 1 from public.visas v where v.invoice_id = old.id) then
      raise exception 'Cannot delete invoice: linked visa record exists'
        using errcode = '23503';
    end if;

    if to_regclass('public.umrah_cases') is not null
       and exists (select 1 from public.umrah_cases u where u.invoice_id = old.id) then
      raise exception 'Cannot delete invoice: linked Umrah case exists'
        using errcode = '23503';
    end if;

  elsif tg_table_name = 'customer_payments' then
    raise exception 'Cannot delete a posted customer payment; record a refund or correction instead'
      using errcode = '23503',
            hint = 'Posted payments are permanent audit records.';
  elsif tg_table_name = 'customer_refunds' then
    raise exception 'Cannot delete a posted customer refund; keep the audit record'
      using errcode = '23503',
            hint = 'Posted refunds are permanent audit records.';
  end if;

  return old;
end;
$function$;

revoke all on function public.v11_prevent_accounting_history_delete() from public, anon, authenticated;

drop trigger if exists v11_preserve_invoice_history on public.invoices;
create trigger v11_preserve_invoice_history
before delete on public.invoices
for each row execute function public.v11_prevent_accounting_history_delete();

drop trigger if exists v11_preserve_customer_payment_history on public.customer_payments;
create trigger v11_preserve_customer_payment_history
before delete on public.customer_payments
for each row execute function public.v11_prevent_accounting_history_delete();

drop trigger if exists v11_preserve_customer_refund_history on public.customer_refunds;
create trigger v11_preserve_customer_refund_history
before delete on public.customer_refunds
for each row execute function public.v11_prevent_accounting_history_delete();
