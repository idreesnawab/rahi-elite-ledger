-- Preserve customer relationships when deleting master records.
-- Financial and operational history must never become detached by a customer delete.
create or replace function public.v11_prevent_customer_delete_with_history()
returns trigger
language plpgsql
security definer
set search_path = pg_catalog, public
as $function$
declare
  v_table text;
  v_column text;
  v_linked boolean;
begin
  foreach v_table in array array[
    'customer_payments',
    'customer_refunds',
    'invoices',
    'transactions',
    'bookings',
    'tickets',
    'visas',
    'umrah_cases'
  ]
  loop
    if to_regclass(format('public.%I', v_table)) is null then
      continue;
    end if;

    v_column := case when v_table = 'customer_refunds' then 'customer_id' else 'customer_id' end;
    if not exists (
      select 1
      from information_schema.columns c
      where c.table_schema = 'public'
        and c.table_name = v_table
        and c.column_name = v_column
    ) then
      continue;
    end if;

    execute format(
      'select exists (select 1 from public.%I where %I = $1)',
      v_table,
      v_column
    ) into v_linked using old.id;

    if v_linked then
      raise exception 'Cannot delete customer: linked records exist in %.', v_table
        using errcode = '23503',
              hint = 'Keep the customer record so its financial and business history remains connected.';
    end if;
  end loop;

  return old;
end;
$function$;

revoke all on function public.v11_prevent_customer_delete_with_history() from public, anon, authenticated;

drop trigger if exists v11_preserve_customer_history on public.customers;
create trigger v11_preserve_customer_history
before delete on public.customers
for each row
execute function public.v11_prevent_customer_delete_with_history();
