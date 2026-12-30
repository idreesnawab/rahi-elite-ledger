-- Verify supplier and voucher accounting history cannot be deleted.
begin;
do $$
declare
  b uuid;
  s uuid;
  bill uuid;
  payment uuid;
  voucher uuid;
  tx uuid;
begin
  insert into public.branches default values returning id into b;
  insert into public.suppliers(branch_id,name) values(b,'Delete guard test supplier') returning id into s;
  insert into public.supplier_bills(branch_id,supplier_id,bill_no,bill_date,total_amount,paid_amount,currency,status)
    values(b,s,'GUARD-001',current_date,100,50,'PKR','partial') returning id into bill;
  insert into public.transactions(type,category,description,amount,transaction_date,currency,branch_id)
    values('Expense','Supplier Payment','Delete guard test',50,current_date,'PKR',b) returning id into tx;
  insert into public.supplier_payments(branch_id,supplier_id,bill_id,amount,currency,payment_date,transaction_id)
    values(b,s,bill,50,'PKR',current_date,tx) returning id into payment;
  insert into public.vouchers(branch_id,voucher_no,voucher_type,voucher_date,amount,currency,narration,transaction_id)
    values(b,'GUARD-V-001','Payment Voucher',current_date,50,'PKR','Delete guard test',tx) returning id into voucher;

  begin
    delete from public.supplier_bills where id=bill;
    raise exception 'Supplier bill with payment history was deleted';
  exception when sqlstate '23503' then null;
  end;
  begin
    delete from public.supplier_payments where id=payment;
    raise exception 'Posted supplier payment was deleted';
  exception when sqlstate '23503' then null;
  end;
  begin
    delete from public.vouchers where id=voucher;
    raise exception 'Issued voucher was deleted';
  exception when sqlstate '23503' then null;
  end;
end;
$$;
rollback;
select 'Supplier and voucher delete guards passed' as result;
