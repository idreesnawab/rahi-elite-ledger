do $test$
declare missing_count integer;
begin
  with expected(table_name,index_name) as (values
    ('bookings','bookings_customer_id_idx'),
    ('branch_member_permissions','branch_member_permissions_updated_by_idx'),
    ('branch_memberships','branch_memberships_user_id_idx'),
    ('branch_transfers','branch_transfers_approved_by_idx'),
    ('branch_transfers','branch_transfers_completed_by_idx'),
    ('branch_transfers','branch_transfers_requested_by_idx'),
    ('customer_payments','customer_payments_created_by_idx'),
    ('customer_payments','customer_payments_customer_id_idx'),
    ('customer_payments','customer_payments_invoice_id_idx'),
    ('customer_payments','customer_payments_transaction_id_idx'),
    ('customer_refunds','customer_refunds_created_by_idx'),
    ('customer_refunds','customer_refunds_customer_id_idx'),
    ('customer_refunds','customer_refunds_invoice_id_idx'),
    ('invoices','invoices_booking_id_idx'),
    ('invoices','invoices_customer_id_idx'),
    ('supplier_bills','supplier_bills_created_by_idx'),
    ('supplier_payments','supplier_payments_created_by_idx'),
    ('tickets','tickets_booking_id_idx'),
    ('tickets','tickets_customer_id_idx'),
    ('transactions','transactions_booking_id_idx'),
    ('transactions','transactions_customer_id_idx'),
    ('umrah_cases','umrah_cases_created_by_idx'),
    ('visas','visas_customer_id_idx')
  )
  select count(*) into missing_count
  from expected e
  where not exists (
    select 1 from pg_indexes i
    where i.schemaname='public' and i.tablename=e.table_name and i.indexname=e.index_name
  );
  if missing_count<>0 then raise exception 'Missing % expected foreign-key indexes',missing_count; end if;
end;
$test$;
